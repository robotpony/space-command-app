import CoreServices
import Foundation
import Testing
@testable import SpaceCommandIndex

/// Real FSEvents on a temporary folder. Slower than the rest; kept few.
@Suite(.serialized) struct WatcherTests {
    /// The stream holds its watcher while running, and lets go at `stop`,
    /// so a stopped watcher is freed, and stopping twice is safe (CR-14).
    @Test func aStoppedWatcherIsFreed() async throws {
        let tree = try TempTree()
        weak var weakWatcher: RootWatcher?
        do {
            let watcher = RootWatcher(path: tree.url.path, since: nil, latency: 0.05)
            weakWatcher = watcher
            #expect(watcher.start())
            watcher.stop()
            watcher.stop()
        }
        let freed = try await eventually(timeout: 2) { weakWatcher == nil }
        #expect(freed)
    }

    /// Collects batches until `want` is true or time runs out.
    func collect(_ watcher: RootWatcher, until want: @escaping @Sendable (RootWatcher.Batch) -> Bool) async -> RootWatcher.Batch? {
        await withTaskGroup(of: RootWatcher.Batch?.self) { group in
            group.addTask {
                var merged = RootWatcher.Batch()
                for await batch in watcher.batches {
                    merged.paths.formUnion(batch.paths)
                    merged.historyDone = merged.historyDone || batch.historyDone
                    merged.needsFullScan = merged.needsFullScan || batch.needsFullScan
                    merged.lastEventID = max(merged.lastEventID, batch.lastEventID)
                    if want(merged) { return merged }
                }
                return nil
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(10))
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            watcher.stop()
            return first
        }
    }

    @Test func fileEventsArrive() async throws {
        let tree = try TempTree()
        let watcher = RootWatcher(path: tree.path, since: nil, latency: 0.05)
        #expect(watcher.start())
        try await Task.sleep(for: .milliseconds(200))
        try tree.write("a.md", "x\n")
        let target = tree.absolute("a.md")
        let batch = await collect(watcher) { $0.paths.contains(target) }
        #expect(batch != nil)
    }

    @Test func replayFromASavedID() async throws {
        let tree = try TempTree()
        let saved = RootWatcher.currentEventID
        // Written while "the app was closed".
        try tree.write("while-closed.md", "x\n")
        try await Task.sleep(for: .milliseconds(300))
        let watcher = RootWatcher(path: tree.path, since: saved, latency: 0.05)
        #expect(watcher.start())
        let target = tree.absolute("while-closed.md")
        let batch = await collect(watcher) { $0.paths.contains(target) && $0.historyDone }
        #expect(batch != nil)
        #expect((batch?.lastEventID ?? 0) > saved)
    }

    @Test func deviceUUIDIsStable() throws {
        let tree = try TempTree()
        let first = RootWatcher.deviceUUID(forPath: tree.path)
        #expect(first != nil)
        #expect(first == RootWatcher.deviceUUID(forPath: tree.path))
    }
}

@Suite struct RootAccessTests {
    @Test func bookmarkFollowsAMovedFolder() throws {
        let tree = try TempTree()
        try tree.write("root/a.md", "x\n")
        let bookmark = try RootAccess.bookmark(for: tree.url.appending(path: "root"))
        try tree.move("root", "renamed")
        let resolved = try RootAccess.resolve(bookmark)
        #expect(resolved.url.realPath.path == tree.url.appending(path: "renamed").path)
        let text = try RootAccess.withAccess(to: resolved.url) {
            try String(contentsOf: resolved.url.appending(path: "a.md"), encoding: .utf8)
        }
        #expect(text == "x\n")
    }

    @Test func aDeletedFolderDoesntResolve() throws {
        let tree = try TempTree()
        try tree.mkdir("gone")
        let bookmark = try RootAccess.bookmark(for: tree.url.appending(path: "gone"))
        try tree.remove("gone")
        #expect(throws: RootAccess.Failure.self) { try RootAccess.resolve(bookmark) }
    }
}
