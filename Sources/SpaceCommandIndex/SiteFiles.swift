import Foundation
import Synchronization
import SpaceCommandCore

/// Reads the files a snapshot looks at for sites (configs, data files,
/// recent posts' front matter) without going to disk each time: a file is
/// read again only when its size or modification time changed. An evicted
/// iCloud file is never read, since that would download it.
enum SiteFiles {
    private struct Entry {
        var mtime: Double
        var size: Int64
        var data: Data
    }

    /// Files this size or smaller are kept; a bigger one is read each time.
    private static let keptSize: Int64 = 256 * 1024
    private static let cache = Mutex<[String: Entry]>([:])

    static func read(_ url: URL) -> Data? {
        let path = url.path(percentEncoded: false)
        guard let stat = FileStat(path: path), stat.kind == .file, !stat.isDataless else { return nil }
        if let kept = cache.withLock({ $0[path] }), kept.mtime == stat.mtime, kept.size == stat.size {
            return kept.data
        }
        guard let data = try? Data(contentsOf: url) else { return nil }
        if stat.size <= keptSize {
            cache.withLock { entries in
                // A rough bound: a few thousand configs and posts at most.
                if entries.count > 4000 { entries.removeAll() }
                entries[path] = Entry(mtime: stat.mtime, size: stat.size, data: data)
            }
        }
        return data
    }
}
