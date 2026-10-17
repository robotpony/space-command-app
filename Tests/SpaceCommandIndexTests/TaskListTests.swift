import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

@Suite(.serialized) struct TaskListTests {
    func snapshot(_ files: [String: String]) async throws -> (IndexSnapshot, RootID, TempTree) {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        for (path, text) in files { try tree.write(path, text) }
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        return (try await index.snapshot(), root, tree)
    }

    func rows(_ list: TaskList) -> [String] {
        list.groups.flatMap { group in group.sections.flatMap { section in section.rows.map { "\(group.title)|\(section.title)|\($0.item.displayText)" } } }
    }

    @Test func groupsByProjectThenSectionLeavingOutSnoozedDoneAndIdeas() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "## Scanner\n- [ ] Persist IDs #p0\n- [x] Old work\n- [ ] Later #snooze\n",
            "app/notes.md": "- Ligatures as a service #idea\n- Ship it #todo\n",
            "vault/.obsidian/app.json": "{}",
            "vault/today.md": "- Water plants #todo\n- Fix the #app icon #todo\n",
        ])
        let list = TaskList.build(snapshot, scope: .all)
        #expect(rows(list) == [
            "app|Scanner|Persist IDs #p0",
            "app|notes.md|Ship it #todo",
            "app|today.md|Fix the #app icon #todo",
            "vault|today.md|Water plants #todo",
        ])
        #expect(list.groups.first?.sections.first?.source == "TODO.md")
        #expect(list.groups.first?.sections.last?.source == "vault/today.md")
        #expect(list.groups.first?.health == .healthy)
    }

    @Test func oneProjectScope() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TODO.md": "- [ ] In the app\n",
            "notes.md": "- Elsewhere #todo\n",
        ])
        let list = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        #expect(rows(list) == ["app|TODO.md|In the app"])
    }

    @Test func focusLeadsAndIsntRepeated() async throws {
        let (snapshot, _, _) = try await snapshot(["app/TODO.md": "- [ ] First\n- [ ] The one #focus\n"])
        let list = TaskList.build(snapshot, scope: .all)
        #expect(list.focus?.item.displayText == "The one #focus")
        #expect(rows(list) == ["app|TODO.md|First"])
    }

    @Test func itemsFinishedWhileOpenStay() async throws {
        let (snapshot, _, _) = try await snapshot(["app/TODO.md": "- [x] Just now\n- [x] Long ago\n"])
        let just = try #require(snapshot.items.first { $0.item.displayText == "Just now" })
        let list = TaskList.build(snapshot, scope: .all, keep: [TaskList.Key(just)])
        #expect(rows(list) == ["app|TODO.md|Just now"])
    }

    @Test func taggedSectionIsALabelOverItsItems() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/notes.md": "### Theme refresh #todo #p1\n- [ ] Swap the font\n- [x] Pick colours\n",
        ])
        let list = TaskList.build(snapshot, scope: .all)
        let section = try #require(list.groups.first?.sections.first)
        #expect(section.title == "Theme refresh #todo #p1")
        #expect(section.heading != nil)
        #expect(section.rows.map(\.item.displayText) == ["Swap the font"])
        #expect(!section.isDone)
    }

    @Test func todayHoldsFocusTopPrioritiesAndRecentFiles() async throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/TODO.md", "- [ ] Urgent #p0\n- [ ] Soon #p1\n- [ ] Someday #p3\n- [ ] The one #focus\n")
        try tree.write("app/notes.md", "- Fresh #todo\n- Fresh but snoozed #todo #snooze\n")
        try tree.write("app/old.md", "- Stale #todo\n")
        try tree.write("app/edge.md", "- Day before yesterday #todo\n")
        let now = Date()
        try tree.touch("app/TODO.md", daysAgo: 10, from: now)
        try tree.touch("app/old.md", daysAgo: 10, from: now)
        let calendar = Calendar.current
        let dayBefore = calendar.date(byAdding: .second, value: -1,
                                      to: calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now))!)!
        try FileManager.default.setAttributes([.modificationDate: dayBefore], ofItemAtPath: tree.absolute("app/edge.md"))
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()

        let list = TaskList.build(snapshot, scope: .today, now: now)
        #expect(list.focus?.item.displayText == "The one #focus")
        #expect(rows(list) == ["app|TODO.md|Urgent #p0", "app|TODO.md|Soon #p1", "app|notes.md|Fresh #todo"])
        #expect(rows(TaskList.build(snapshot, scope: .all, now: now)).count == 6)
    }

    @Test func vaultsGetTheirOwnGroupAndLooseItemsTheRoots() async throws {
        let (snapshot, _, _) = try await snapshot([
            "notes/.obsidian/app.json": "{}",
            "notes/daily/today.md": "- Water plants #todo\n",
            "loose.md": "- Call the bank #todo\n",
        ])
        let list = TaskList.build(snapshot, scope: .all)
        #expect(rows(list) == ["notes|today.md|Water plants #todo", "\(snapshot.roots[0].name)|loose.md|Call the bank #todo"])
        #expect(list.groups.first?.sections.first?.source == "daily/today.md")
        #expect(Set(list.groups.map(\.id)).count == list.groups.count)
    }
}
