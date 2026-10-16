import Foundation

/// Security-scoped bookmarks for granted roots. The direct build isn't
/// sandboxed, but it keeps to the sandbox's rules: a root is read only
/// while its access is started, and the grant is a bookmark, which also
/// follows a root that's been moved or renamed.
public enum RootAccess {
    public enum Failure: Error, Equatable {
        /// The folder is gone, or its volume isn't mounted.
        case unresolvable(String)
        case accessDenied(String)
    }

    /// The bookmark for a folder the user just granted (open panel or drop).
    public static func bookmark(for url: URL) throws -> Data {
        do {
            return try url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
        } catch {
            // Outside the sandbox a security-scoped bookmark needs the app's
            // code signature; a plain one works for tools and tests.
            return try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
        }
    }

    public struct Resolved: Sendable {
        public var url: URL
        /// The bookmark was refreshed (the folder moved, or the bookmark was
        /// stale) and should be saved in place of the old one.
        public var refreshed: Data?
    }

    public static func resolve(_ bookmark: Data) throws -> Resolved {
        var stale = false
        let url: URL
        do {
            url = try URL(resolvingBookmarkData: bookmark, options: [.withSecurityScope], relativeTo: nil,
                          bookmarkDataIsStale: &stale)
        } catch {
            do {
                url = try URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
            } catch {
                throw Failure.unresolvable(error.localizedDescription)
            }
        }
        let refreshed = stale ? try? Self.withAccess(to: url) { try Self.bookmark(for: url) } : nil
        return Resolved(url: url, refreshed: refreshed)
    }

    /// Runs `body` with the root's access started, and stops it after.
    public static func withAccess<T>(to url: URL, _ body: () throws -> T) rethrows -> T {
        let started = url.startAccessingSecurityScopedResource()
        defer { if started { url.stopAccessingSecurityScopedResource() } }
        return try body()
    }
}

/// Access held for as long as a root is watched.
final class HeldAccess: @unchecked Sendable {
    let url: URL
    private var started: Bool

    init(_ url: URL) {
        self.url = url
        started = url.startAccessingSecurityScopedResource()
    }

    func release() {
        if started { url.stopAccessingSecurityScopedResource() }
        started = false
    }

    deinit { release() }
}
