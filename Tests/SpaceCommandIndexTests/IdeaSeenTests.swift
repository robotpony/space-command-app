import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// Today's new ideas count from when the app first saw the line.
@Suite struct IdeaSeenTests {
    func since(_ index: IndexService, _ text: String) async throws -> IndexedItem? {
        try await index.snapshot().items.first { $0.item.displayText.contains(text) }
    }

    @Test func ideasOnFirstReadAreNotNew() async throws {
        let tree = try TempTree()
        try tree.write("a.md", "- Old #idea\n")
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        let old = try #require(try await since(index, "Old"))
        #expect(old.ideaSince == nil)
        await index.stop()
    }

    @Test func anIdeaAddedLaterIsNewAndANeighbourDoesntRenewOne() async throws {
        let tree = try TempTree()
        try tree.write("a.md", "- Old #idea\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        try tree.write("a.md", "- Old #idea\n- Fresh #idea\n- A task #todo\n")
        await index.apply(paths: [tree.absolute("a.md")], root: root)
        #expect(try await since(index, "Old")?.ideaSince == nil)
        #expect(try await since(index, "Fresh")?.ideaSince != nil)
        #expect(try await since(index, "A task")?.ideaSince == nil)
        #expect(try await since(index, "A task")?.openSince != nil)
        #expect(try await since(index, "Old")?.openSince == nil)
        await index.stop()
    }

    @Test func anIdeaThatGoesAndComesBackIsNew() throws {
        let tree = try TempTree()
        try tree.write("a.md", "- Old #idea\n")
        let harness = try Harness(tree)
        try harness.walk()
        try tree.write("a.md", "- Something else #todone\n")
        try harness.apply("a.md")
        #expect(try harness.store.ideasSeen().isEmpty)
        try tree.write("a.md", "- Old #idea\n")
        try harness.apply("a.md")
        #expect(try harness.store.ideasSeen().values.flatMap(\.values).map(\.onFirstRead) == [false])
    }
}
