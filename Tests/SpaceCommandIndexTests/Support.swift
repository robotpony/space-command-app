import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// A folder of files on disk, removed when the test ends.
final class TempTree: @unchecked Sendable {
    let url: URL

    init() throws {
        let base = FileManager.default.temporaryDirectory.realPath
        url = base.appending(path: "sc-index-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    var path: String { url.path }

    func absolute(_ path: String) -> String { url.appending(path: path).path }

    func write(_ path: String, _ text: String) throws {
        let file = url.appending(path: path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
    }

    func mkdir(_ path: String) throws {
        try FileManager.default.createDirectory(at: url.appending(path: path), withIntermediateDirectories: true)
    }

    func remove(_ path: String) throws {
        try FileManager.default.removeItem(at: url.appending(path: path))
    }

    func move(_ from: String, _ to: String) throws {
        try FileManager.default.moveItem(at: url.appending(path: from), to: url.appending(path: to))
    }

    /// Sets a file's modification time, for health checks.
    func touch(_ path: String, daysAgo: Double, from now: Date = Date()) throws {
        try FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-daysAgo * 86_400)],
                                              ofItemAtPath: absolute(path))
    }

    /// A `.git` folder with a branch, an origin and one commit at `committed`.
    func gitRepo(_ path: String, committed: Date, branch: String = "main") throws {
        let prefix = path.isEmpty ? ".git" : path + "/.git"
        try write(prefix + "/HEAD", "ref: refs/heads/\(branch)\n")
        try write(prefix + "/config", "[core]\n\tbare = false\n[remote \"origin\"]\n\turl = git@example.com:me/\(path).git\n")
        let stamp = Int(committed.timeIntervalSince1970)
        try write(prefix + "/logs/HEAD",
                  "0000 1111 Me <me@example.com> \(stamp) -0700\tcommit (initial): Start\n")
    }
}

/// A scanner over an in-memory store, for one root at `tree`.
struct Harness {
    let tree: TempTree
    let store: Store
    var settings = IndexSettings()
    var root: RootContext

    init(_ tree: TempTree, settings: IndexSettings = IndexSettings()) throws {
        self.tree = tree
        self.settings = settings
        store = try Store()
        root = RootContext.load(id: "root", url: tree.url)
    }

    var scanner: RootScanner { RootScanner(store: store, settings: settings) }

    mutating func reload() {
        root = RootContext.load(id: "root", url: tree.url)
    }

    @discardableResult
    func walk(reparse: Bool = false) throws -> ScanReport {
        try scanner.walk(root, reparse: reparse)
    }

    @discardableResult
    func apply(_ paths: String...) throws -> ScanReport {
        try scanner.apply(Set(paths.map(tree.absolute)), root: root)
    }

    func paths() throws -> [String] {
        try store.files(in: root.id).keys.sorted()
    }

    func items(_ path: String) throws -> [Item] {
        try store.itemRecords(in: root.id).filter { $0.path == path }.compactMap { $0.payload.item(path: $0.path) }
    }
}

/// Polls until `condition` holds, for FSEvents' latency.
func eventually(timeout: TimeInterval = 10, _ condition: () async throws -> Bool) async throws -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if try await condition() { return true }
        try await Task.sleep(for: .milliseconds(50))
    }
    return try await condition()
}
