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
        #expect(rows(TaskList.build(snapshot, scope: .all, pick: .undated(stale: before, sample: true))) == ["Parked #todo #snooze"])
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

    // MARK: Snooze dates (docs/design/tasks.md, Snooze dates, round 2)

    @Test func snoozedListsWakingSoonestFirstThenNoDate() async throws {
        let today = SnoozeDay(Date())
        let (soon, later, past) = (today.adding(days: 2), today.adding(days: 20), today.adding(days: -2))
        let tree = try TempTree()
        try tree.write("a.md", """
            - Later #todo #snooze/\(later)
            - Soon #todo #snooze/\(soon)
            - Parked #todo #snooze
            - A thought #idea #snooze
            - Spent #todo #snooze/\(past)
            - Open #todo

            """)
        try tree.touch("a.md", daysAgo: 45)
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        let stale = Date().addingTimeInterval(-30 * 86_400)
        let waking = TaskList.build(snapshot, scope: .all, pick: .waking(before: nil))
        #expect(rows(waking) == ["Soon #todo #snooze/\(soon)", "Later #todo #snooze/\(later)"])
        let soonItem = try #require(snapshot.items.first { $0.item.displayText.hasPrefix("Soon") })
        #expect(waking.stamps[TaskList.Key(soonItem)] == .wakes(soon))
        // Today's sample: the coming week only.
        let week = Calendar.current.date(byAdding: .day, value: 7, to: Calendar.current.startOfDay(for: Date()))
        #expect(rows(TaskList.build(snapshot, scope: .all, pick: .waking(before: week))) == ["Soon #todo #snooze/\(soon)"])
        // No date: tasks and ideas on Tasks; tasks past Stale after on Today.
        #expect(Set(rows(TaskList.build(snapshot, scope: .all, pick: .undated(stale: stale, sample: false))))
                == ["Parked #todo #snooze", "A thought #idea #snooze"])
        #expect(rows(TaskList.build(snapshot, scope: .all, pick: .undated(stale: stale, sample: true))) == ["Parked #todo #snooze"])
        // A spent date is open everywhere, and out of Stale's count no more.
        let all = rows(TaskList.build(snapshot, scope: .all))
        #expect(all.contains("Spent #todo #snooze/\(past)") && all.contains("Open #todo"))
        #expect(!all.contains { $0.hasPrefix("Soon") || $0.hasPrefix("Parked") })
        #expect(Set(rows(TaskList.build(snapshot, scope: .all, pick: .stale(before: stale))))
                == ["Spent #todo #snooze/\(past)", "Open #todo"])
        await index.stop()
    }

    @Test func unsnoozedTodayListsWhatWokeThisMorningOnly() async throws {
        let today = SnoozeDay(Date())
        let tree = try TempTree()
        try tree.write("a.md", "- Woke #todo #snooze/\(today)\n- Older #todo #snooze/\(today.adding(days: -1))\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        // Changed today too: it shows in Unsnoozed today, not again in New.
        try tree.write("a.md", "- Woke #todo #snooze/\(today)\n- Older #todo #snooze/\(today.adding(days: -1))\n- Fresh #todo\n")
        await index.apply(paths: [tree.absolute("a.md")], root: root)
        let snapshot = try await index.snapshot()
        let woke = TaskList.build(snapshot, scope: .all, pick: .unsnoozed)
        #expect(rows(woke) == ["Woke #todo #snooze/\(today)"])
        #expect(woke.stamps.values.allSatisfy { $0 == .unsnoozed })
        let morning = Calendar.current.startOfDay(for: Date())
        #expect(rows(TaskList.build(snapshot, scope: .all, pick: .new(since: morning))) == ["Fresh #todo"])
        await index.stop()
    }

    @Test func blocksKeepEachBlocksGroupsApart() async throws {
        let today = SnoozeDay(Date())
        let tree = try TempTree()
        try tree.write("a.md", "- Soon #todo #snooze/\(today.adding(days: 2))\n- Parked #todo #snooze\n")
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        let stale = Date().addingTimeInterval(-30 * 86_400)
        let merged = try #require(TaskList.blocks([
            (nil, TaskList.build(snapshot, scope: .all, pick: .waking(before: nil))),
            ("no-date", TaskList.build(snapshot, scope: .all, pick: .undated(stale: stale, sample: false))),
        ]))
        #expect(merged.groups.count == 2)
        #expect(Set(merged.groups.map(\.id)).count == 2)
        #expect(merged.block(nil).map(rows) == ["Soon #todo #snooze/\(today.adding(days: 2))"])
        #expect(merged.block("no-date").map(rows) == ["Parked #todo #snooze"])
        #expect(TaskList.blocks([(nil, nil), ("x", TaskList.build(snapshot, scope: .all, pick: .failed))]) == nil)
        await index.stop()
    }

    @Test func snoozeLengthsCountFromToday() {
        let calendar = Calendar(identifier: .gregorian)
        let now = SnoozeDay("2026-01-31")!.start(calendar).addingTimeInterval(3600 * 15)
        #expect(SnoozeLength.oneDay.day(from: now, calendar: calendar) == SnoozeDay("2026-02-01"))
        #expect(SnoozeLength.twoDays.day(from: now, calendar: calendar) == SnoozeDay("2026-02-02"))
        #expect(SnoozeLength.oneWeek.day(from: now, calendar: calendar) == SnoozeDay("2026-02-07"))
        #expect(SnoozeLength.oneMonth.day(from: now, calendar: calendar) == SnoozeDay("2026-02-28"))
        #expect(SnoozeLength.noDate.day(from: now, calendar: calendar) == nil)
    }
}

extension TaskList.Stamp {
    var isStale: Bool {
        if case .stale = self { return true }
        return false
    }
}
