import Foundation

/// Folder listings and small files that views and menus read, kept for two
/// seconds, so a view drawn again and again reads the disk once (CR-29):
/// the project info lists its folder for three rows, Settings › Integrations
/// lists the editors' extension folders, the welcome reads each vault's
/// plugin files, and choosing an editor reads the root's config and lists
/// the folders above a file. Short enough that a change shows on the next
/// look; anything that writes reads the disk itself.
enum DiskPeek {
    static let fresh: TimeInterval = 2

    private static let lock = NSLock()
    nonisolated(unsafe) private static var listings: [String: (at: Date, [String])] = [:]
    nonisolated(unsafe) private static var files: [String: (at: Date, Data?)] = [:]
    nonisolated(unsafe) private static var exists: [String: (at: Date, Bool)] = [:]

    /// The names in a folder; empty when it can't be listed.
    static func names(in path: String) -> [String] {
        kept(&listings, path) { (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? [] }
    }

    /// A small file's bytes, or nil when it can't be read.
    static func data(at path: String) -> Data? {
        kept(&files, path) { FileManager.default.contents(atPath: path) }
    }

    static func text(at path: String) -> String? {
        data(at: path).flatMap { String(data: $0, encoding: .utf8) }
    }

    static func exists(_ path: String) -> Bool {
        kept(&exists, path) { FileManager.default.fileExists(atPath: path) }
    }

    private static func kept<Value>(_ table: inout [String: (at: Date, Value)], _ key: String,
                                    read: () -> Value) -> Value {
        let now = Date()
        lock.lock()
        if let entry = table[key], now.timeIntervalSince(entry.at) < fresh {
            lock.unlock()
            return entry.1
        }
        lock.unlock()
        let value = read()
        lock.lock()
        if table.count > 512 { table = table.filter { now.timeIntervalSince($0.value.at) < fresh } }
        table[key] = (now, value)
        lock.unlock()
        return value
    }
}
