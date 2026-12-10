import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// Roll-off counts from when the app first saw an item done.
@Suite struct DoneSeenTests {
    func seen(_ store: Store, _ text: String) throws -> DoneSeenRecord? {
        let items = try store.itemRecords().compactMap { $0.payload.item(path: $0.path) }
        guard let item = items.first(where: { $0.displayText.contains(text) }) else { return nil }
        return try store.doneSeen()[Store.anchorKey(item.anchor)]
    }

    /// A file of 2,000 done items is saved in one pass over them, not one
    /// per item (CR-6: about 4 million anchor encodes before).
    @Test func aLongFileOfDoneItemsSavesQuickly() throws {
        let tree = try TempTree()
        try tree.write("TODO.md", (1...2_000).map { "- [x] Done thing \($0)\n" }.joined())
        let harness = try Harness(tree)
        let start = ContinuousClock.now
        try harness.walk()
        // 2.7 s in Debug before, 0.17 s after.
        #expect(ContinuousClock.now - start < .seconds(1))
        #expect(try harness.store.doneSeen().count == 2_000)
    }

    @Test func aRootThatCantBeListedKeepsItsHistory() throws {
        // Renamed or ejected: the walk stops rather than forgetting every
        // file, and when each was seen done (review 2026-12-08).
        let tree = try TempTree()
        try tree.write("a.md", "- [x] Old #todo\n")
        try tree.write("deep/b.md", "- [x] Older #todo\n")
        let harness = try Harness(tree)
        try harness.walk()
        let moved = tree.url.deletingLastPathComponent().appending(path: tree.url.lastPathComponent + "-moved")
        try FileManager.default.moveItem(at: tree.url, to: moved)
        defer { try? FileManager.default.moveItem(at: moved, to: tree.url) }
        #expect(throws: RootScanner.Unlistable.self) { try harness.walk() }
        #expect(try harness.paths() == ["a.md", "deep/b.md"])
        #expect(try seen(harness.store, "Old") != nil)
    }

    @Test func aFolderThatCantBeReadKeepsWhatsUnderIt() throws {
        let tree = try TempTree()
        try tree.write("a.md", "- [x] Old #todo\n")
        try tree.write("deep/b.md", "- [x] Older #todo\n")
        let harness = try Harness(tree)
        try harness.walk()
        let deep = tree.absolute("deep")
        chmod(deep, 0o000)
        defer { chmod(deep, 0o755) }
        try harness.walk()
        #expect(try harness.paths() == ["a.md", "deep/b.md"])
        #expect(try seen(harness.store, "Older") != nil)
    }

    @Test func doneOnFirstReadIsMarkedSo() throws {
        let tree = try TempTree()
        try tree.write("a.md", "- [x] Old #todo\n- [ ] Open #todo\n")
        let harness = try Harness(tree)
        try harness.walk()
        #expect(try seen(harness.store, "Old")?.onFirstRead == true)
        #expect(try seen(harness.store, "Open") == nil)
    }

    @Test func finishingLaterStartsTheClockThen() throws {
        let tree = try TempTree()
        try tree.write("a.md", "- [ ] Ship #todo\n")
        let harness = try Harness(tree)
        try harness.walk()
        let before = Date()
        try tree.write("a.md", "- [x] Ship #todone\n")
        try harness.apply("a.md")
        let record = try #require(try seen(harness.store, "Ship"))
        #expect(!record.onFirstRead)
        #expect(record.firstSeen >= before.addingTimeInterval(-1))
    }

    @Test func anEditNearbyKeepsWhenItWasSeenDone() throws {
        let tree = try TempTree()
        try tree.write("a.md", "- [x] Old #todone\n")
        let harness = try Harness(tree)
        try harness.walk()
        let first = try #require(try seen(harness.store, "Old"))
        try tree.write("a.md", "- [ ] New neighbour #todo\n- [x] Old #todone\n- [ ] Another #todo\n")
        try harness.apply("a.md")
        let after = try #require(try seen(harness.store, "Old"))
        #expect(after.firstSeen == first.firstSeen)
        #expect(after.onFirstRead)
    }

    @Test func squashedStaysThroughAnEditNearbyAndGoesOnReopening() throws {
        let tree = try TempTree()
        try tree.write("a.md", "- [x] Ship #todone\n- [x] Other #todone\n")
        let harness = try Harness(tree)
        try harness.walk()
        let ship = try #require(try seen(harness.store, "Ship"))
        try harness.store.setSquashed([ship.anchor], true)
        #expect(try seen(harness.store, "Ship")?.squashed == true)
        #expect(try seen(harness.store, "Other")?.squashed == false)
        try tree.write("a.md", "- [ ] New neighbour #todo\n- [x] Ship #todone\n- [x] Other #todone\n")
        try harness.apply("a.md")
        #expect(try seen(harness.store, "Ship")?.squashed == true)
        // Finished again after reopening, it's a new finish.
        try tree.write("a.md", "- [ ] Ship #todo\n")
        try harness.apply("a.md")
        try tree.write("a.md", "- [x] Ship #todone\n")
        try harness.apply("a.md")
        #expect(try seen(harness.store, "Ship")?.squashed == false)
    }

    @Test func reopeningRestartsTheClock() throws {
        let tree = try TempTree()
        try tree.write("a.md", "- [x] Ship #todone\n")
        let harness = try Harness(tree)
        try harness.walk()
        try tree.write("a.md", "- [ ] Ship #todo\n")
        try harness.apply("a.md")
        #expect(try harness.store.doneSeen().isEmpty)
        try tree.write("a.md", "- [x] Ship #todone\n")
        try harness.apply("a.md")
        #expect(try seen(harness.store, "Ship")?.onFirstRead == false)
    }

    @Test func deletedFilesDropTheirNotes() throws {
        let tree = try TempTree()
        try tree.write("a.md", "- [x] Ship #todone\n")
        let harness = try Harness(tree)
        try harness.walk()
        try tree.remove("a.md")
        try harness.apply("a.md")
        #expect(try harness.store.doneSeen().isEmpty)
    }

    @Test func rebuildKeepsWhenItWasSeen() async throws {
        let tree = try TempTree()
        try tree.write("a.md", "- [ ] Ship #todo\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        try tree.write("a.md", "- [x] Ship #todone\n")
        await index.apply(paths: [tree.absolute("a.md")], root: root)
        let first = try #require(try await index.snapshot().items.first)
        #expect(first.doneSince != nil)
        #expect(!first.doneBeforeFirstRead)

        try await index.rebuild()
        let after = try #require(try await index.snapshot().items.first)
        #expect(after.doneSince == first.doneSince)
        #expect(!after.doneBeforeFirstRead)
        await index.stop()
    }
}
