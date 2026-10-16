import CryptoKit
import Darwin
import Foundation

/// What `lstat` says about a path: enough for the staged check, which
/// compares these with the index before reading anything.
struct FileStat: Equatable, Sendable {
    enum Kind: Sendable { case file, directory, symlink, other }

    var kind: Kind
    var inode: UInt64
    var device: Int32
    /// Seconds since 1970, with nanoseconds.
    var mtime: Double
    var size: Int64
    /// A cloud placeholder (iCloud, Dropbox, any File Provider) whose
    /// contents have been evicted. Reading it would download it, so it's
    /// never read.
    var isDataless: Bool

    /// `SF_DATALESS`, from `<sys/stat.h>`.
    private static let datalessFlag: UInt32 = 0x4000_0000

    init(kind: Kind, inode: UInt64, device: Int32, mtime: Double, size: Int64, isDataless: Bool) {
        self.kind = kind
        self.inode = inode
        self.device = device
        self.mtime = mtime
        self.size = size
        self.isDataless = isDataless
    }

    init?(path: String) {
        var info = stat()
        guard lstat(path, &info) == 0 else { return nil }
        switch info.st_mode & S_IFMT {
        case S_IFREG: kind = .file
        case S_IFDIR: kind = .directory
        case S_IFLNK: kind = .symlink // not followed, so links can't loop or leave the grant
        default: kind = .other
        }
        inode = info.st_ino
        device = info.st_dev
        mtime = Double(info.st_mtimespec.tv_sec) + Double(info.st_mtimespec.tv_nsec) / 1_000_000_000
        size = info.st_size
        isDataless = info.st_flags & Self.datalessFlag != 0
    }

    var date: Date { Date(timeIntervalSince1970: mtime) }

    /// True for a symlink whose target is a folder.
    static func linksToFolder(_ path: String) -> Bool {
        var info = stat()
        return stat(path, &info) == 0 && info.st_mode & S_IFMT == S_IFDIR
    }
}

enum FileText {
    static func sha256(_ data: Data) -> Data {
        Data(SHA256.hash(data: data))
    }

    /// The file's text, or nil when it isn't text we can read: UTF-8 (with
    /// or without a BOM) or UTF-16 with a BOM. A NUL byte means binary.
    static func decode(_ data: Data) -> String? {
        let bytes = [UInt8](data.prefix(2))
        if bytes == [0xFF, 0xFE] || bytes == [0xFE, 0xFF] {
            return String(data: data, encoding: .utf16)
        }
        if data.contains(0) { return nil }
        return String(validating: data, as: UTF8.self)
    }
}

extension URL {
    /// The path as FSEvents reports it: symlinks resolved by `realpath`.
    /// `resolvingSymlinksInPath()` maps `/private/var` back to `/var`,
    /// which FSEvents never reports.
    var realPath: URL {
        guard let resolved = Darwin.realpath(path, nil) else { return standardizedFileURL }
        defer { free(resolved) }
        return URL(filePath: String(cString: resolved), directoryHint: .isDirectory)
    }
}
