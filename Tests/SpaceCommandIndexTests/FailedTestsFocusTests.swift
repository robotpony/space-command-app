import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// Focus the failed tests, and the offer a block focus makes when its rows
/// end it (docs/design/focus.md, Focus the failed tests, questions 18–22).
@Suite(.serialized) struct FailedTestsFocusTests {
    func snapshot(_ files: [String: String]) async throws -> (IndexSnapshot, RootID, TempTree) {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        for (path, text) in files { try tree.write(path, text) }
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        return (try await index.snapshot(), root, tree)
    }

    func item(_ text: String, in snapshot: IndexSnapshot) throws -> IndexedItem {
        try #require(snapshot.items.first { $0.item.displayText.hasPrefix(text) })
    }

    @Test func failedTestsAreReadByLabel() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TESTING.md": "# Tests\n- [x] T1. One\n- [ ] T2. Two #fail\n- [!] Unnumbered. Three\n- [ ] T4. Four\n",
        ])
        #expect(TaskList.failedTests(in: RootPath(root: root, path: "app/TESTING.md"), of: snapshot) == ["T2", "Unnumbered"])
    }

    @Test func theCardNamesTheTestsNotYetPassed() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TESTING.md": "# Tests\n- [x] T1. One\n- [ ] T2. Two\n- [ ] T3. Three #fail\n- [ ] T4. Four\n",
        ])
        let file = RootPath(root: root, path: "app/TESTING.md")
        // T1 passed and T9 is gone: T2 (not run yet) and T3 (failed again) keep it open.
        let kept = KeptFocus(tests: [FailedTests(file: file, tests: ["T1", "T2", "T3", "T9"])])
        let focus = try #require(TaskList.build(snapshot, scope: .all, kept: kept).focus)
        #expect(TaskList.Key(focus) == TaskList.testsKey(file))
        #expect(focus.fileFocus?.title == "3 failed tests")
        #expect(focus.fileFocus?.tests == ["T2", "T3"])
        #expect(focus.fileFocus?.next == "T2. Two")
        #expect(focus.fileFocus?.source == "TESTING.md")
    }

    @Test func itEndsOnceEachHasPassed() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TESTING.md": "# Tests\n- [x] T1. One\n- [ ] T2. Two #fail\n",
        ])
        let file = RootPath(root: root, path: "app/TESTING.md")
        let kept = KeptFocus(tests: [FailedTests(file: file, tests: ["T1", "T2"])])
        let two = try item("T2", in: snapshot)
        #expect(TaskList.ending(two, test: .notRun, kept: kept, in: snapshot) == nil)
        let ended = try #require(TaskList.ending(two, test: .pass, kept: kept, in: snapshot))
        #expect(ended.key == TaskList.testsKey(file))
        #expect(ended.failed.isEmpty)
        let done = KeptFocus(tests: [FailedTests(file: file, tests: ["T1"])])
        #expect(TaskList.build(snapshot, scope: .all, kept: done).focus == nil)
    }

    @Test func aSectionOfTestsEndsWithItsFailuresOffered() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TESTING.md": "# Tests\n\n## Round #focus\n\n- [x] T1. One\n- [ ] T2. Two #fail\n- [ ] T3. Three\n\n## Later\n\n- [ ] Write the plan\n",
            "app/TODO.md": "- [ ] Next thing\n",
        ])
        let file = RootPath(root: root, path: "app/TESTING.md")
        let three = try item("T3", in: snapshot)
        let ended = try #require(TaskList.ending(three, test: .fail, kept: KeptFocus(), in: snapshot))
        #expect(ended.key == TaskList.sectionKey(file, heading: "Round"))
        #expect(ended.failed == ["T2", "T3"])
        // As the index reads it once the tick's written: the heading's tag
        // is off, so the block isn't a candidate any more.
        let (after, root2, _) = try await self.snapshot([
            "app/TESTING.md": "# Tests\n\n## Round\n\n- [x] T1. One\n- [ ] T2. Two #fail\n- [ ] T3. Three #fail\n\n## Later\n\n- [ ] Write the plan\n",
            "app/TODO.md": "- [ ] Next thing\n",
        ])
        // The same block, in the second tree.
        var moved = ended
        moved.file = RootPath(root: root2, path: "app/TESTING.md")
        moved.key = TaskList.sectionKey(moved.file, heading: "Round")
        moved.group = TaskList.id(RootPath(root: root2, path: "app"))
        let offer = try #require(TaskList.build(after, scope: .all, ended: moved).offer)
        #expect(offer.failed?.tests == ["T2", "T3"])
        // The next open item after the block, down its file.
        #expect(offer.candidate?.item.displayText == "Write the plan")
        // Once they're the focus, they're not offered again.
        let taken = KeptFocus(tests: [FailedTests(file: moved.file, tests: ["T2", "T3"])])
        #expect(TaskList.build(after, scope: .all, ended: moved, kept: taken).offer?.failed == nil)
    }

    @Test func aTaskSectionThatEndsOffersTheNext() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TODO.md": "## Now #focus\n\n- [x] Done one\n- [ ] Last one\n\n## Later\n\n- [ ] Then this\n",
        ])
        let last = try item("Last one", in: snapshot)
        let ended = try #require(TaskList.ending(last, test: nil, kept: KeptFocus(), in: snapshot))
        #expect(ended.key == TaskList.sectionKey(RootPath(root: root, path: "app/TODO.md"), heading: "Now"))
        #expect(ended.failed.isEmpty)
        // A task that isn't the section's last ends nothing.
        let (more, _, _) = try await self.snapshot([
            "app/TODO.md": "## Now #focus\n\n- [ ] One\n- [ ] Two\n",
        ])
        #expect(TaskList.ending(try item("One", in: more), test: nil, kept: KeptFocus(), in: more) == nil)
    }

    /// Question 183: a file's focus ends with no what's-next offer. The card
    /// moves to the next focus, or, with none, has nothing (the ask).
    @Test func aFileFocusThatEndsMovesOnWithoutAnOffer() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/notes.md": "#focus\n\n- [ ] Only task #todo\n",
            "app/TODO.md": "- [ ] Next thing\n",
        ])
        let ended = try #require(TaskList.ending(try item("Only task", in: snapshot), test: nil, kept: KeptFocus(), in: snapshot))
        #expect(ended.key == TaskList.fileKey(RootPath(root: root, path: "app/notes.md")))
        // Once written: the task ticked and the `#focus` line out.
        func moved(_ root2: RootID) -> TaskList.EndedBlock {
            var moved = ended
            moved.file = RootPath(root: root2, path: "app/notes.md")
            moved.key = TaskList.fileKey(moved.file)
            moved.group = TaskList.id(RootPath(root: root2, path: "app"))
            return moved
        }
        let (alone, aloneRoot, _) = try await self.snapshot([
            "app/notes.md": "- [x] Only task #todone\n",
            "app/TODO.md": "- [ ] Next thing\n",
        ])
        for scope in [TaskList.Scope.today, .all, .project(RootPath(root: aloneRoot, path: "app"))] {
            let list = TaskList.build(alone, scope: scope, ended: moved(aloneRoot))
            #expect(list.offer == nil)
            #expect(list.focus == nil)
        }
        let (another, anotherRoot, _) = try await self.snapshot([
            "app/notes.md": "- [x] Only task #todone\n",
            "app/TODO.md": "- [ ] Next thing #focus\n",
        ])
        let list = TaskList.build(another, scope: .all, ended: moved(anotherRoot))
        #expect(list.offer == nil)
        #expect(list.focus?.item.displayText.hasPrefix("Next thing") == true)
    }

    /// A focused test file whose run ends with failures still offers them,
    /// with no next item.
    @Test func aTestFileFocusThatEndsOffersOnlyItsFailures() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TESTING.md": "#focus\n\n# Tests\n\n- [x] T1. One\n- [ ] T2. Two\n",
            "app/TODO.md": "- [ ] Next thing\n",
        ])
        let file = RootPath(root: root, path: "app/TESTING.md")
        let ended = try #require(TaskList.ending(try item("T2", in: snapshot), test: .fail, kept: KeptFocus(), in: snapshot))
        #expect(ended.key == TaskList.fileKey(file))
        #expect(ended.failed == ["T2"])
        let (after, root2, _) = try await self.snapshot([
            "app/TESTING.md": "# Tests\n\n- [x] T1. One\n- [ ] T2. Two #fail\n",
            "app/TODO.md": "- [ ] Next thing\n",
        ])
        var moved = ended
        moved.file = RootPath(root: root2, path: "app/TESTING.md")
        moved.key = TaskList.fileKey(moved.file)
        moved.group = TaskList.id(RootPath(root: root2, path: "app"))
        let offer = try #require(TaskList.build(after, scope: .all, ended: moved).offer)
        #expect(offer.failed?.tests == ["T2"])
        #expect(offer.candidate == nil)
    }

    @Test func aKeptFileEndsToo() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/notes.md": "- [ ] Only task #todo\n",
            "app/TODO.md": "- [ ] Elsewhere\n",
        ])
        let file = RootPath(root: root, path: "app/notes.md")
        let ended = try #require(TaskList.ending(try item("Only task", in: snapshot), test: nil,
                                                 kept: KeptFocus(files: [file]), in: snapshot))
        #expect(ended.key == TaskList.fileKey(file))
    }

    @Test func oldKeptFocusStillReads() throws {
        let data = Data(#"{"projects":[],"files":[]}"#.utf8)
        #expect(try JSONDecoder().decode(KeptFocus.self, from: data).tests.isEmpty)
    }
}
