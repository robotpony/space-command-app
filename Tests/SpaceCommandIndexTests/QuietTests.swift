import Foundation
import Testing
@testable import SpaceCommandIndex

@Suite struct QuietTests {
    /// Three repos: one active, one quiet, and one quiet but holding a
    /// `#p0`, which keeps it out in the open.
    func world() async throws -> (IndexSnapshot, RootID, TempTree) {
        let tree = try TempTree()
        let now = Date()
        let old = now.addingTimeInterval(-60 * 86_400)
        try tree.gitRepo("busy", committed: now)
        try tree.gitRepo("sleepy", committed: old)
        try tree.gitRepo("urgent", committed: old)
        try tree.write("busy/TODO.md", "- [ ] Today's work\n")
        try tree.write("sleepy/TODO.md", "- [ ] Someday\n")
        try tree.write("urgent/TODO.md", "- [ ] On fire #p0\n")
        for path in ["sleepy/TODO.md", "urgent/TODO.md"] { try tree.touch(path, daysAgo: 60, from: now) }
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        return (try await index.snapshot(), root, tree)
    }

    @Test func quietIsPastTheStaleThresholdWithoutFocusOrP0() async throws {
        let (snapshot, root, _) = try await world()
        #expect(snapshot.quietProjects(staleDays: 30) == [RootPath(root: root, path: "sleepy")])
        // A longer threshold leaves it out in the open.
        #expect(snapshot.quietProjects(staleDays: 90).isEmpty)
    }
}
