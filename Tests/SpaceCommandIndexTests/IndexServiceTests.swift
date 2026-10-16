import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// End to end: grants, the first walk, FSEvents, replay after a restart,
/// rebuild, and the user's overrides.
@Suite(.serialized) struct IndexServiceTests {
    func makeTree() throws -> TempTree {
        let tree = try TempTree()
        try tree.gitRepo("space-command", committed: Date())
        try tree.write("space-command/README.md", "# Space Command\n")
        try tree.write("space-command/PLAN.md", "## Phase 1\n\n- [x] Design\n- [ ] Build\n")
        try tree.write("vault/.obsidian/app.json", "{}")
        try tree.write("vault/today.md", "- Write the post #todo #space-command\n- Water plants #todo #garden\n")
        try tree.write("novel/01 Start.md", "x\n")
        try tree.write("novel/02 Middle.md", "x\n")
        try tree.write("novel/03 End.md", "x\n")
        return tree
    }

    @Test func grantingARootIndexesIt() async throws {
        let tree = try makeTree()
        let index = IndexService(store: try Store(), latency: 0.05)
        let root = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        #expect(snapshot.roots.map(\.id) == [root])
        #expect(snapshot.projects.map(\.ref.path) == ["space-command"])
        #expect(snapshot.projects.first?.branch == "main")
        #expect(snapshot.vaults == [RootPath(root: root, path: "vault")])
        #expect(snapshot.plans[RootPath(root: root, path: "space-command/PLAN.md")]?.done == 1)

        let project = RootPath(root: root, path: "space-command")
        #expect(snapshot.tagLinks["space-command"] == .matched(project))
        #expect(snapshot.tagLinks["garden"] == .unmatched)
        let (located, tagged) = snapshot.items(in: project)
        #expect(located.map(\.item.displayText) == ["Design", "Build"])
        #expect(tagged.map(\.item.displayText) == ["Write the post #todo #space-command"])
        #expect(snapshot.suggestions.map(\.folder.path) == ["novel"])
        #expect(snapshot.roots.first?.skippedSymlinks == 0)
        #expect(snapshot.health[project]?.signals.contains(.missingSetup(files: ["LICENSE", "CHANGELOG", "CLAUDE"])) == true)
        await index.stop()
    }

    @Test func changesArriveThroughFSEvents() async throws {
        let tree = try makeTree()
        let index = IndexService(store: try Store(), latency: 0.05)
        try await index.addRoot(tree.url)
        try await Task.sleep(for: .milliseconds(200))
        try tree.write("vault/new.md", "- Fresh #todo\n")
        let arrived = try await eventually {
            try await index.snapshot().items.contains { $0.item.displayText == "Fresh #todo" }
        }
        #expect(arrived)
        await index.stop()
    }

    @Test func restartReplaysWhatChangedWhileClosed() async throws {
        let tree = try makeTree()
        let store = try Store()
        let first = IndexService(store: store, latency: 0.05)
        try await first.addRoot(tree.url)
        await first.stop()

        try tree.write("vault/today.md", "- Replayed #todo\n")
        try await Task.sleep(for: .milliseconds(300))

        let second = IndexService(store: store, latency: 0.05)
        try await second.start()
        let replayed = try await eventually {
            try await second.snapshot().items.contains { $0.item.displayText == "Replayed #todo" }
        }
        #expect(replayed)
        await second.stop()
    }

    @Test func rebuildKeepsGrantsAndOverrides() async throws {
        let tree = try makeTree()
        let index = IndexService(store: try Store(), latency: 0.05)
        let root = try await index.addRoot(tree.url)
        let novel = RootPath(root: root, path: "novel")
        try await index.setPromoted(novel, true)
        try await index.setTagLink("garden", to: novel)
        let before = try await index.snapshot()
        #expect(before.project(novel)?.project.isPromoted == true)
        #expect(before.suggestions.isEmpty)
        #expect(before.tagLinks["garden"] == .redirected(novel))

        try await index.rebuild()
        let after = try await index.snapshot()
        #expect(after.roots.map(\.id) == [root])
        #expect(after.items.count == before.items.count)
        #expect(after.project(novel)?.project.isPromoted == true)
        #expect(after.tagLinks["garden"] == .redirected(novel))
        await index.stop()
    }

    @Test func dismissedSuggestionsStayDismissed() async throws {
        let tree = try makeTree()
        let index = IndexService(store: try Store(), latency: 0.05)
        let root = try await index.addRoot(tree.url)
        try await index.setSuggestionDismissed(RootPath(root: root, path: "novel"), true)
        #expect(try await index.snapshot().suggestions.isEmpty)
        await index.stop()
    }

    @Test func aTagClashAsksInsteadOfLinking() async throws {
        let a = try TempTree()
        let b = try TempTree()
        try a.gitRepo("notes", committed: Date())
        try b.gitRepo("notes", committed: Date())
        try a.write("todo.md", "- Tidy #todo #notes\n")
        let index = IndexService(store: try Store(), latency: 0.05)
        try await index.addRoot(a.url)
        try await index.addRoot(b.url)
        var snapshot = try await index.snapshot()
        guard case .ambiguous(let choices) = snapshot.tagLinks["notes"] else {
            Issue.record("expected an ambiguous link")
            return
        }
        #expect(choices.count == 2)
        #expect(snapshot.tagChoices == ["notes"])
        try await index.setTagChoiceDismissed("notes", true)
        snapshot = try await index.snapshot()
        #expect(snapshot.tagChoices.isEmpty)
        await index.stop()
    }

    @Test func removingARootForgetsIt() async throws {
        let tree = try makeTree()
        let index = IndexService(store: try Store(), latency: 0.05)
        let root = try await index.addRoot(tree.url)
        try await index.removeRoot(root)
        let snapshot = try await index.snapshot()
        #expect(snapshot.roots.isEmpty && snapshot.items.isEmpty && snapshot.projects.isEmpty)
    }
}
