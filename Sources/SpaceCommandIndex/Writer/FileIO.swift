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

    /// Overwrites the file's bytes in place: write, truncate to length, sync.
    /// `stopHalfway` writes half and throws, as a crash would leave it.
    static func overwrite(_ path: String, with data: Data, stopHalfway: Bool = false, failHalfway: Bool = false) throws {
        let fd = open(path, O_WRONLY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw Failure(path: path, code: errno) }
        defer { close(fd) }
        if stopHalfway || failHalfway {
            try writeAll(fd, data.prefix(data.count / 2), path: path)
            if failHalfway { throw Failure(path: path, code: EIO) }
            throw SimulatedCrash()
        }
        try writeAll(fd, data, path: path)
        guard ftruncate(fd, off_t(data.count)) == 0, fsync(fd) == 0 else { throw Failure(path: path, code: errno) }
    }

    /// Creates a new file; fails if anything is already there.
    /// A new file. One that fails part way is removed: it's this call's own
    /// (`O_EXCL`), so nothing half written is left.
    static func create(_ path: String, with data: Data, failHalfway: Bool = false) throws {
        let fd = open(path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o644)
        guard fd >= 0 else { throw Failure(path: path, code: errno) }
        defer { close(fd) }
        do {
            if failHalfway {
                try writeAll(fd, data.prefix(data.count / 2), path: path)
                throw Failure(path: path, code: EIO)
            }
            try writeAll(fd, data, path: path)
            guard fsync(fd) == 0 else { throw Failure(path: path, code: errno) }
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
