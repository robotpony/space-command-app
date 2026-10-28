import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// Today's filter bar: Top, New and Stale (docs/design/tasks.md, Today's
/// filters, questions 23–36).
@Suite(.serialized) struct TodayChoicesTests {
    func rows(_ list: TaskList) -> [String] {
        list.groups.flatMap { $0.sections.flatMap { $0.rows.map(\.item.displayText) } }
    }

    @Test func topListsP0AndP1AtAnyAgeWithOldOnesAged() async throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/TODO.md", "- [ ] Urgent #p0\n- [ ] Soon #p1\n- [ ] Later #p2\n- [ ] Plain\n- [x] Done #p1\n")
        try tree.touch("app/TODO.md", daysAgo: 10)
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        let list = TaskList.build(snapshot, scope: .all, pick: .top)
        #expect(rows(list) == ["Urgent #p0", "Soon #p1"])
        let urgent = try #require(snapshot.items.first { $0.item.displayText == "Urgent #p0" })
        guard case .age = list.stamps[TaskList.Key(urgent)] else { Issue.record("no age"); return }
        await index.stop()
    }

    @Test func newListsLinesFirstSeenSinceTheStartOfTheDay() async throws {
        let tree = try TempTree()
        try tree.write("a.md", "- Old #todo\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        try tree.write("a.md", "- Old #todo\n- Fresh #todo\n- A thought #idea\n")
        await index.apply(paths: [tree.absolute("a.md")], root: root)
        let snapshot = try await index.snapshot()
        let morning = Calendar.current.startOfDay(for: Date())
        let list = TaskList.build(snapshot, scope: .all, pick: .new(since: morning))
        #expect(Set(rows(list)) == ["Fresh #todo", "A thought #idea"])
        #expect(list.stamps.values.allSatisfy { if case .time = $0 { true } else { false } })
        await index.stop()
    }

    @Test func staleListsOldUnchangedTasksAndSnoozedLongItsOwn() async throws {
        let tree = try TempTree()
        try tree.write("a.md", "- Old task #todo\n- Parked #todo #snooze\n- Urgent #todo #p0\n")
        try tree.touch("a.md", daysAgo: 45)
        try tree.write("b.md", "- Fresh task #todo\n")
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        var snapshot = try await index.snapshot()
        let before = Date().addingTimeInterval(-30 * 86_400)
        let stale = TaskList.build(snapshot, scope: .all, pick: .stale(before: before))
        #expect(rows(stale) == ["Old task #todo", "Urgent #todo #p0"])
        if let old = snapshot.items.first(where: { $0.item.displayText == "Old task #todo" }) {
            #expect(stale.stamps[TaskList.Key(old)]?.isStale == true)
        }
        #expect(rows(TaskList.build(snapshot, scope: .all, pick: .snoozedLong(before: before))) == ["Parked #todo #snooze"])
        // Squash Stale: out of Stale and Today until the line changes.
        let old = try #require(snapshot.items.first { $0.item.displayText == "Old task #todo" })
        try await index.setStaleSquashed([old], true)
        snapshot = try await index.snapshot()
        #expect(rows(TaskList.build(snapshot, scope: .all, pick: .stale(before: before))) == ["Urgent #todo #p0"])
        #expect(!rows(TaskList.build(snapshot, scope: .today)).contains("Old task #todo"))
        try await index.setStaleSquashed([old], false)
        snapshot = try await index.snapshot()
        #expect(rows(TaskList.build(snapshot, scope: .all, pick: .stale(before: before))).contains("Old task #todo"))
        await index.stop()
    }

    @Test func aChangedLineIsNoLongerStale() async throws {
        let tree = try TempTree()
        try tree.write("a.md", "- Old task #todo\n")
        try tree.touch("a.md", daysAgo: 45)
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        try tree.write("a.md", "- Old task, reworded #todo\n")
        await index.apply(paths: [tree.absolute("a.md")], root: root)
        let snapshot = try await index.snapshot()
        let before = Date().addingTimeInterval(-30 * 86_400)
        #expect(rows(TaskList.build(snapshot, scope: .all, pick: .stale(before: before))).isEmpty)
        await index.stop()
    }

    @Test func failedPicksFailedTests() async throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/TESTING.md", "- [x] T1. One\n- [ ] T2. Two #fail\n- [ ] T3. Three\n")
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        #expect(rows(TaskList.build(snapshot, scope: .all, pick: .failed)) == ["T2. Two #fail"])
        await index.stop()
    }
}

extension TaskList.Stamp {
    var isStale: Bool {
        if case .stale = self { return true }
        return false
    }
}
