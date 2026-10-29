import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// Focus the #p0s: every open `#p0` as one focus across projects, live,
/// ending with the last one ticked (docs/design/focus.md, Focus the #p0s).
@Suite(.serialized) struct P0sFocusTests {
    func snapshot(_ files: [String: String]) async throws -> (IndexSnapshot, RootID, TempTree) {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.gitRepo("site", committed: Date())
        for (path, text) in files { try tree.write(path, text) }
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        return (try await index.snapshot(), root, tree)
    }

    func item(_ text: String, in snapshot: IndexSnapshot) throws -> IndexedItem {
        try #require(snapshot.items.first { $0.item.displayText.hasPrefix(text) })
    }

    let files = [
        "app/TODO.md": "- [ ] Fix the crash #p0\n- [ ] Tidy up\n- [ ] Someday #p0 #snooze\n- [ ] A thought #idea #p0\n",
        "site/TODO.md": "- [ ] Renew the domain #p0\n",
    ]

    @Test func theCardCountsTheOpenP0sAcrossProjects() async throws {
        let (snapshot, _, _) = try await snapshot(files)
        let kept = KeptFocus(p0s: true)
        let focus = try #require(TaskList.build(snapshot, scope: .today, kept: kept).focus)
        #expect(TaskList.Key(focus) == TaskList.p0Key)
        // Snoozed ones and ideas aren't in it.
        #expect(focus.fileFocus?.title == "2 #p0 tasks")
        #expect(focus.fileFocus?.next == "Fix the crash #p0")
        #expect(focus.fileFocus?.p0s == true)
        #expect(TaskList.build(snapshot, scope: .all, kept: kept).focus.map(TaskList.Key.init) == TaskList.p0Key)
        #expect(TaskList.blockTasks(focus, in: snapshot).map(\.item.displayText) == ["Fix the crash #p0", "Renew the domain #p0"])
    }

    @Test func itsOnlyOnTodayAndAllTasks() async throws {
        let (snapshot, root, _) = try await snapshot(files)
        let list = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")), kept: KeptFocus(p0s: true))
        #expect(list.focus == nil)
        #expect(TaskList.build(snapshot, scope: .today).focus == nil)
    }

    @Test func itsLive() async throws {
        let (before, _, _) = try await snapshot(files)
        #expect(TaskList.p0sFocus(in: before)?.fileFocus?.open == 2)
        let (after, _, _) = try await snapshot([
            "app/TODO.md": "- [ ] Fix the crash #p1\n- [ ] Tidy up #p0\n",
            "site/TODO.md": "- [ ] Renew the domain #p0\n- [ ] Pay the host #p0\n",
        ])
        let focus = try #require(TaskList.p0sFocus(in: after))
        #expect(focus.fileFocus?.title == "3 #p0 tasks")
        #expect(focus.fileFocus?.next == "Tidy up #p0")
        let (none, _, _) = try await snapshot(["app/TODO.md": "- [ ] Fix the crash #p1\n"])
        #expect(TaskList.p0sFocus(in: none) == nil)
        #expect(TaskList.build(none, scope: .today, kept: KeptFocus(p0s: true)).focus == nil)
    }

    @Test func itEndsWithTheLastTicked() async throws {
        let (snapshot, root, _) = try await snapshot(["app/TODO.md": "- [ ] Fix the crash #p0\n- [ ] Tidy up\n"])
        let crash = try item("Fix the crash", in: snapshot)
        let kept = KeptFocus(p0s: true)
        let ended = try #require(TaskList.ending(crash, test: nil, kept: kept, in: snapshot))
        #expect(ended.key == TaskList.p0Key)
        #expect(ended.group == TaskList.id(RootPath(root: root, path: "app")))
        #expect(TaskList.ending(crash, test: nil, kept: KeptFocus(), in: snapshot) == nil)
        // With another open, it doesn't end.
        let (two, _, _) = try await self.snapshot(files)
        #expect(TaskList.ending(try item("Fix the crash", in: two), test: nil, kept: kept, in: two)?.key != TaskList.p0Key)
    }

    @Test func testLinesArentInIt() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "- [ ] Fix the crash #p0\n",
            "app/TESTING.md": "# Tests\n\n- [ ] T1. The crash is gone #p0\n",
        ])
        #expect(TaskList.p0sFocus(in: snapshot)?.fileFocus?.title == "1 #p0 task")
        let test = try item("T1. The crash", in: snapshot)
        #expect(TaskList.ending(test, test: nil, kept: KeptFocus(p0s: true), in: snapshot)?.key != TaskList.p0Key)
        // The last real one ends it, with the test line still open.
        #expect(TaskList.endingP0s(try item("Fix the crash", in: snapshot), kept: KeptFocus(p0s: true), in: snapshot) != nil)
    }

    @Test func endingOffersWhatsNext() async throws {
        let (after, root, _) = try await snapshot(["app/TODO.md": "- [x] Fix the crash #p0\n- [ ] Tidy up\n"])
        let ended = TaskList.EndedBlock(key: TaskList.p0Key, group: TaskList.id(RootPath(root: root, path: "app")),
                                        file: RootPath(root: root, path: "app/TODO.md"), line: 0, failed: [])
        let list = TaskList.build(after, scope: .today, ended: ended, kept: KeptFocus(p0s: true))
        #expect(list.offer?.candidate?.item.displayText == "Tidy up")
    }

    @Test func itJoinsTheQueueBehindTheFocus() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "- [ ] Ship it #focus\n- [ ] Write the notes #focus\n- [ ] Fix the crash #p0\n",
        ])
        let ship = try item("Ship it", in: snapshot)
        let kept = KeptFocus(p0s: true)
        var prompts = FocusPrompts()
        prompts.place(TaskList.p0Key, behind: TaskList.Key(ship), on: "2026-10-29")
        let next = TaskList.build(snapshot, scope: .today, setToday: [TaskList.Key(ship)], queue: prompts.queue, kept: kept)
        #expect(next.focus.map(TaskList.Key.init) == TaskList.Key(ship))
        #expect(next.queue.map(TaskList.Key.init).prefix(2) == [TaskList.Key(ship), TaskList.p0Key])
        #expect(next.queued == 3)
        prompts.place(TaskList.p0Key, behind: nil, on: "2026-10-29")
        let now = TaskList.build(snapshot, scope: .today, queue: prompts.queue, kept: kept)
        #expect(now.focus.map(TaskList.Key.init) == TaskList.p0Key)
        // Skipped, it goes to the back.
        let skipped = TaskList.build(snapshot, scope: .today, queue: prompts.queue, skipped: [TaskList.p0Key], kept: kept)
        #expect(skipped.queue.last.map(TaskList.Key.init) == TaskList.p0Key)
        #expect(skipped.focus.map(TaskList.Key.init) != TaskList.p0Key)
    }

    @Test func keptFocusReadsWithoutIt() throws {
        let old = #"{"projects":[],"files":[],"tests":[]}"#
        let kept = try JSONDecoder().decode(KeptFocus.self, from: Data(old.utf8))
        #expect(!kept.p0s)
        #expect(KeptFocus(p0s: true).keys.contains(TaskList.p0Key))
        #expect(KeptFocus(p0s: true).within([]).p0s)
    }
}
