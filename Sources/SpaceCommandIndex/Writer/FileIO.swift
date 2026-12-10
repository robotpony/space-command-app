import Darwin
import Foundation

/// The system calls under the Writer. Existing files are written in place,
/// never replaced, so the inode, hardlinks, xattrs and an editor's hold on
/// the file survive.
enum FileIO {
    struct Failure: Error, CustomStringConvertible {
        var path: String
        var code: Int32

        var description: String { "\((path as NSString).lastPathComponent): \(String(cString: strerror(code)))" }
    }

    /// A test's stand-in for the app dying part way through a write.
    struct SimulatedCrash: Error {}

    /// The file wasn't what the write expected: its bytes changed, or
    /// another app's save put a new file in its place while it was written.
    struct Changed: Error {}

    /// Overwrites the file's bytes in place: write, truncate to length, sync.
    /// With `expecting`, the bytes are read through the same descriptor that
    /// writes them and must match, and the path must still name that file
    /// afterwards; otherwise it throws `Changed` (CR-11). `stopHalfway`
    /// writes half and throws, as a crash would leave it.
    static func overwrite(_ path: String, with data: Data, expecting: Data? = nil,
                          afterCheck: (String) throws -> Void = { _ in }, stopHalfway: Bool = false,
                          failHalfway: Bool = false) throws {
        let fd = open(path, (expecting == nil ? O_WRONLY : O_RDWR) | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw Failure(path: path, code: errno) }
        defer { close(fd) }
        if let expecting {
            guard try readAll(fd, path: path) == expecting else { throw Changed() }
            guard lseek(fd, 0, SEEK_SET) == 0 else { throw Failure(path: path, code: errno) }
            try afterCheck(path)
        }
        if stopHalfway || failHalfway {
            try writeAll(fd, data.prefix(data.count / 2), path: path)
            if failHalfway { throw Failure(path: path, code: EIO) }
            throw SimulatedCrash()
        }
        try writeAll(fd, data, path: path)
        guard ftruncate(fd, off_t(data.count)) == 0 else { throw Failure(path: path, code: errno) }
        try sync(fd, path: path)
        if expecting != nil, !sameFile(fd, path) { throw Changed() }
    }

    /// To the drive itself, not only its cache (F_FULLFSYNC), falling back to
    /// fsync where a file system doesn't take it (CR-13).
    static func sync(_ fd: Int32, path: String) throws {
        if fcntl(fd, F_FULLFSYNC) == 0 { return }
        guard fsync(fd) == 0 else { throw Failure(path: path, code: errno) }
    }

    /// Whether `path` still names the file `fd` has open.
    private static func sameFile(_ fd: Int32, _ path: String) -> Bool {
        var open = stat(), named = stat()
        guard fstat(fd, &open) == 0, lstat(path, &named) == 0 else { return false }
        return open.st_dev == named.st_dev && open.st_ino == named.st_ino
    }

    private static func readAll(_ fd: Int32, path: String) throws -> Data {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            let count = Darwin.read(fd, &buffer, buffer.count)
            if count < 0 {
                if errno == EINTR { continue }
                throw Failure(path: path, code: errno)
            }
            if count == 0 { return data }
            data.append(buffer, count: count)
        }
    }

    /// What a removed file had beyond its bytes, so Undo brings it back the
    /// same: its permissions, creation date and extended attributes (Finder
    /// tags among them) (CR-13).
    struct Attributes: Codable, Equatable, Sendable {
        var mode: UInt16
        var created: Date?
        var xattrs: [String: Data]

        /// The file's, or nil when it can't be read.
        static func of(_ path: String) -> Attributes? {
            var info = stat()
            guard lstat(path, &info) == 0 else { return nil }
            let created = (try? FileManager.default.attributesOfItem(atPath: path))?[.creationDate] as? Date
            return Attributes(mode: UInt16(info.st_mode & 0o7777), created: created, xattrs: extendedAttributes(path))
        }

        /// Puts them on a file just made: each one that can't be set is
        /// skipped, since the bytes are what matter.
        func apply(to fd: Int32, path: String) {
            _ = fchmod(fd, mode_t(mode))
            for (name, value) in xattrs {
                _ = value.withUnsafeBytes { fsetxattr(fd, name, $0.baseAddress, value.count, 0, 0) }
            }
            if let created { try? FileManager.default.setAttributes([.creationDate: created], ofItemAtPath: path) }
        }

        private static func extendedAttributes(_ path: String) -> [String: Data] {
            let size = listxattr(path, nil, 0, XATTR_NOFOLLOW)
            guard size > 0 else { return [:] }
            var names = [CChar](repeating: 0, count: size)
            guard listxattr(path, &names, size, XATTR_NOFOLLOW) == size else { return [:] }
            var found: [String: Data] = [:]
            for raw in names.split(separator: 0) {
                let name = String(decoding: raw.map { UInt8(bitPattern: $0) }, as: UTF8.self)
                let length = getxattr(path, name, nil, 0, 0, XATTR_NOFOLLOW)
                guard length >= 0 else { continue }
                var value = Data(count: length)
                let read = value.withUnsafeMutableBytes { getxattr(path, name, $0.baseAddress, length, 0, XATTR_NOFOLLOW) }
                if read == length { found[name] = value }
            }
            return found
        }
    }

    /// Creates a new file; fails if anything is already there.
    /// A new file. One that fails part way is removed: it's this call's own
    /// (`O_EXCL`), so nothing half written is left.
    /// With `attributes`, a removed file comes back with its own.
    static func create(_ path: String, with data: Data, attributes: Attributes? = nil, failHalfway: Bool = false) throws {
        let fd = open(path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o644)
        guard fd >= 0 else { throw Failure(path: path, code: errno) }
        defer { close(fd) }
        do {
            if failHalfway {
                try writeAll(fd, data.prefix(data.count / 2), path: path)
                throw Failure(path: path, code: EIO)
            }
            try writeAll(fd, data, path: path)
            attributes?.apply(to: fd, path: path)
            try sync(fd, path: path)
        } catch {
            unlink(path)
            throw error
        }
    }

    static func remove(_ path: String) throws {
        guard unlink(path) == 0 else { throw Failure(path: path, code: errno) }
    }

    /// Removes folders the Writer made, deepest first, if they're empty.
    static func removeEmptyFolders(_ paths: [String]) {
        for path in paths.sorted(by: { $0.count > $1.count }) {
            _ = rmdir(path)
        }
    }

    static func read(_ path: String) -> Data? {
        FileManager.default.contents(atPath: path)
    }

    private static func writeAll(_ fd: Int32, _ data: Data, path: String) throws {
        try data.withUnsafeBytes { (buffer: UnsafeRawBufferPointer) in
            var offset = 0
            while offset < buffer.count {
                let written = write(fd, buffer.baseAddress! + offset, buffer.count - offset)
                if written < 0 {
                    if errno == EINTR { continue }
                    throw Failure(path: path, code: errno)
                }
                offset += written
            }
        }
    }
}
