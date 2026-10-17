import AppKit
import SpaceCommandCore
import SpaceCommandIndex

/// The app's side of the index: it opens the store, starts the index at
/// launch and stops it at quit, and keeps what Settings shows about each
/// granted folder current as scans finish.
@MainActor @Observable
final class Library {
    struct Root: Identifiable, Equatable {
        var info: RootInfo
        var projects: Int
        /// The folder itself is an Obsidian vault.
        var isVault: Bool
        var id: RootID { info.id }
    }

    private(set) var roots: [Root] = []
    /// Folders being granted and scanned for the first time.
    private(set) var adding: [URL] = []
    private(set) var rebuilding = false
    /// The last thing that went wrong, shown in Folders until the next success.
    private(set) var problem: String?

    private var index: IndexService?
    private var watch: Task<Void, Never>?

    /// The database, in Application Support (the container, for the store build).
    /// Debug builds take `--store <path>`, so a test run leaves the real one alone.
    static var storeURL: URL {
        #if DEBUG
        let args = CommandLine.arguments
        if let flag = args.firstIndex(of: "--store"), flag + 1 < args.count {
            return URL(filePath: args[flag + 1])
        }
        #endif
        return URL.applicationSupportDirectory.appending(path: "Space Command/index.sqlite")
    }

    func start(settings: IndexSettings) {
        do {
            let index = IndexService(store: try Store(url: Self.storeURL), settings: settings)
            self.index = index
            watch = Task { [weak self] in
                do {
                    try await index.start()
                } catch {
                    self?.problem = "Couldn't open the index: \(error.localizedDescription)"
                }
                await self?.refresh()
                for await _ in index.changes {
                    await self?.refresh()
                }
            }
        } catch {
            problem = "Couldn't open the index: \(error.localizedDescription)"
        }
    }

    /// Where a granted folder is now.
    func url(of root: RootID) -> URL? {
        roots.first { $0.id == root }?.info.url
    }

    func stop() async {
        watch?.cancel()
        await index?.stop()
    }

    /// Grants folders the user chose. A folder that's already granted is skipped.
    func add(_ urls: [URL]) {
        guard let index else { return }
        let granted = Set(roots.map { $0.info.url.standardizedFileURL.path })
        let new = urls.filter { !granted.contains($0.standardizedFileURL.path) && !adding.contains($0) }
        adding += new
        Task {
            for url in new {
                do {
                    try await index.addRoot(url)
                    problem = nil
                } catch {
                    problem = "Couldn't add \(url.lastPathComponent): \(error.localizedDescription)"
                }
                adding.removeAll { $0 == url }
                await refresh()
            }
        }
    }

    /// Tries unavailable folders again: a volume was mounted, or Settings
    /// opened. Each one that's back is scanned and watched.
    func retryUnavailable() {
        guard let index, roots.contains(where: { $0.info.unavailable != nil }) else { return }
        Task {
            if (try? await index.retryUnavailable()) == true { await refresh() }
        }
    }

    /// Stops watching a folder and forgets it. Nothing in the folder changes.
    func remove(_ id: RootID) {
        guard let index else { return }
        Task {
            do {
                try await index.removeRoot(id)
            } catch {
                problem = "Couldn't remove the folder: \(error.localizedDescription)"
            }
            await refresh()
        }
    }

    func rebuild() {
        guard let index, !rebuilding else { return }
        rebuilding = true
        Task {
            do {
                try await index.rebuild()
                problem = nil
            } catch {
                problem = "Couldn't rebuild the index: \(error.localizedDescription)"
            }
            rebuilding = false
            await refresh()
        }
    }

    func update(_ settings: IndexSettings) {
        guard let index else { return }
        Task {
            do {
                try await index.update(settings: settings)
            } catch {
                problem = "Couldn't apply the new settings: \(error.localizedDescription)"
            }
        }
    }

    private func refresh() async {
        guard let index, let snapshot = try? await index.snapshot() else { return }
        roots = snapshot.roots.map { info in
            Root(info: info,
                 projects: snapshot.projects.count { $0.ref.root == info.id },
                 isVault: snapshot.vaults.contains(RootPath(root: info.id, path: "")))
        }
    }
}
