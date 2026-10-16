import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// The cache, as comparable values. Row IDs differ between runs, so items
/// are compared by content.
struct CacheDump: Equatable {
    var files: [String]
    var items: [String]
    var folders: [String]

    init(_ store: Store) throws {
        files = try store.allFiles().map { "\($0.path) \($0.hash?.base64EncodedString() ?? "-") \($0.shape ?? "-") \($0.inode) \($0.mtime)" }.sorted()
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        items = try store.itemRecords().map { "\($0.path) " + String(decoding: try encoder.encode($0.payload), as: UTF8.self) }.sorted()
        folders = try store.allFolders().map { "\($0.path) \($0.markers) \($0.chapterFiles)" }.sorted()
    }
}

@Suite struct RebuildTests {
    @Test func incrementalMatchesAFreshWalk() throws {
        let tree = try TempTree()
        try tree.write("vault/.obsidian/app.json", "{}")
        try tree.write("vault/daily/2026-10-15.md", "- Call the printer #todo #p1\n")
        try tree.write("vault/ideas.md", "- Dark mode #idea\n")
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/PLAN.md", "## Phase 1\n\n- [x] One\n- [ ] Two\n")
        try tree.write("app/BUGS.md", "## Open\n\n### Crash\n\n## Fixed\n\n_None._\n")
        try tree.write("app/docs/old/a.md", "- Old #todo\n")
        let harness = try Harness(tree)
        try harness.walk()

        // Edits of every kind, applied as the watcher would report them.
        try tree.write("vault/daily/2026-10-16.md", "- New day #todo\n")
        try tree.write("vault/ideas.md", "- Dark mode #idea\n- Light mode #idea #p2\n")
        try tree.remove("app/BUGS.md")
        try tree.move("app/docs/old", "app/docs/new")
        try tree.write("app/PLAN.md", "## Phase 1\n\n- [x] One\n- [x] Two\n\n## Phase 2\n\n- [ ] Three\n")
        try tree.write("app/.gitignore", "scratch\n")
        try tree.write("app/scratch/tmp.md", "- Scratch #todo\n")
        try tree.mkdir("book")
        try tree.write("book/01 One.md", "x\n")
        var report = try harness.apply("vault/daily/2026-10-16.md", "vault/ideas.md", "app/BUGS.md",
                                       "app/docs/old", "app/docs/new", "app/PLAN.md", "book", "book/01 One.md")
        #expect(report.needsFullWalk == nil)
        report = try harness.apply("app/.gitignore", "app/scratch/tmp.md")
        if let walk = report.needsFullWalk { try harness.walk(reparse: walk.reparse) }

        let fresh = try Harness(tree)
        try fresh.walk()
        #expect(try CacheDump(harness.store) == CacheDump(fresh.store))
        #expect(try !harness.paths().contains("app/scratch/tmp.md"))
    }
}
