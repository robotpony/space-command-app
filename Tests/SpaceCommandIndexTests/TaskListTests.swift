import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

@Suite(.serialized) struct TaskListTests {
    func snapshot(_ files: [String: String]) async throws -> (IndexSnapshot, RootID, TempTree) {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        // Two days old, so no file counts as being edited (T170) unless a
        // test says so, and the order never hangs on write times.
        for (path, text) in files { try tree.write(path, text); try tree.touch(path, daysAgo: 2) }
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
            // The vault is a project too: the line tagged for app shows
            // where it lives as well, read-only there.
            "vault|today.md|Water plants #todo",
            "vault|today.md|Fix the #app icon #todo",
        ])
        #expect(list.groups.first?.sections.first?.source == "TODO.md")
        #expect(list.groups.first?.sections.last?.source == "vault/today.md")
        #expect(list.groups.first?.health == .healthy)
    }

    @Test func aFileWithABareFocusLineIsTheFocus() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/PLAN.md": "# Plan\n\n#focus\n\n## Build\n\n- [x] Sketch\n- [ ] Wire the index\n- [ ] Ship\n",
            "app/notes.md": "- Other work #todo\n",
        ])
        let file = RootPath(root: root, path: "app/PLAN.md")
        #expect(snapshot.focusFiles[file] == 2)
        let list = TaskList.build(snapshot, scope: .all)
        var facts = FileFocusFacts(title: "PLAN.md", place: "app", open: 2, next: "Wire the index", nextLine: 8)
        facts.source = "PLAN.md"
        #expect(list.focus?.fileFocus == facts)
        #expect(list.focus?.file == file)
        // The file's own rows stay; the card isn't one of them.
        #expect(rows(list).contains("app|Build|Wire the index"))
        #expect(!rows(list).contains { $0.hasSuffix("#focus") })
    }

    @Test func aPostWithFocusInItsTitleIsTheFocus() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/hugo.toml": "title = \"App\"\n",
            "app/content/posts/sidebars.md": "---\ntitle: \"Sidebars, revisited #focus\"\ndraft: true\n---\n\nOpening (#todo find link).\n",
        ])
        let file = RootPath(root: root, path: "app/content/posts/sidebars.md")
        #expect(snapshot.focusFiles[file] == 1)
        #expect(snapshot.sites.flatMap(\.posts).first { $0.file == file }?.title == "Sidebars, revisited")
        #expect(snapshot.sites.flatMap(\.posts).first { $0.file == file }?.titleFocus == true)
        let focus = TaskList.build(snapshot, scope: .all).focus?.fileFocus
        #expect(focus?.title == "Sidebars, revisited")
        #expect(focus?.next == "Opening (#todo find link).")
    }

    @Test func aDraftPostStaysTheFocusWithNothingOpen() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/hugo.toml": "title = \"App\"\n",
            "app/content/posts/sidebars.md": "---\ntitle: \"Sidebars, revisited #focus\"\ndraft: true\n---\n\n- [x] Find the link\n",
            "app/content/posts/notes.md": "---\ntitle: \"Notes\"\ndraft: true\n---\n\n#focus\n\nNothing to do.\n",
        ])
        let focus = TaskList.build(snapshot, scope: .all).focus
        #expect(focus?.fileFocus?.open == 0)
        #expect(focus?.fileFocus?.next == nil)
        #expect([RootPath(root: root, path: "app/content/posts/sidebars.md"), RootPath(root: root, path: "app/content/posts/notes.md")]
            .contains(try #require(focus?.file)))
    }

    /// A focused draft with nothing open leads wherever its site is: in a
    /// repo, the root itself, in a vault, or in a plain folder, which its
    /// Hugo config makes a project. A post is never outside every project,
    /// so it always has a group (BUGS.md, question 100).
    @Test(arguments: ["app/site/", "", "vault/site/", "loose/site/"])
    func aDraftIsTheFocusWhereverItsSiteIs(_ at: String) async throws {
        let (snapshot, root, _) = try await snapshot([
            "\(at)hugo.toml": "title = \"Blog\"\n",
            "\(at)content/posts/sidebars.md": "---\ntitle: \"Sidebars, revisited #focus\"\ndraft: true\n---\n\nNothing to do.\n",
            "vault/.obsidian/app.json": "{}",
        ])
        let file = RootPath(root: root, path: "\(at)content/posts/sidebars.md")
        #expect(snapshot.project(containing: file) != nil)
        for scope in [TaskList.Scope.all, .today] {
            let focus = TaskList.build(snapshot, scope: scope).focus
            #expect(focus?.file == file)
            #expect(focus?.fileFocus?.title == "Sidebars, revisited")
            #expect(focus?.fileFocus?.open == 0)
        }
    }

    /// Focus Project, kept by the app (docs/design/focus.md, Focus a group,
    /// questions 76–78): the project's name, its open tasks and their
    /// files, and Next by priority, then the newest file, then file order.
    @Test func aKeptProjectIsTheFocus() async throws {
        let (snapshot, root, tree) = try await snapshot([
            "app/TODO.md": "- [ ] Older #todo\n- [ ] Urgent #todo #p1\n- [x] Done #todo\n",
            "app/notes.md": "- [ ] Plain #todo\n- Later #todo #snooze\n",
            "other/TODO.md": "- [ ] Elsewhere #todo\n",
        ])
        _ = tree
        let app = RootPath(root: root, path: "app")
        #expect(TaskList.build(snapshot, scope: .all).focus == nil)
        let kept = KeptFocus(projects: [app])
        let focus = try #require(TaskList.build(snapshot, scope: .all, kept: kept).focus)
        #expect(TaskList.Key(focus) == TaskList.projectKey(app))
        #expect(focus.fileFocus?.title == "app")
        #expect(focus.fileFocus?.isProject == true)
        #expect(focus.fileFocus?.open == 3)
        #expect(focus.fileFocus?.files == 2)
        #expect(focus.fileFocus?.next == "Urgent #todo #p1")
        #expect(focus.fileFocus?.nextLine == 2)
        #expect(focus.fileFocus?.nextFile == RootPath(root: root, path: "app/TODO.md"))
        #expect(TaskList.build(snapshot, scope: .today, kept: kept).focus.map(TaskList.Key.init) == TaskList.projectKey(app))
        #expect(TaskList.build(snapshot, scope: .project(app), kept: kept).focus.map(TaskList.Key.init) == TaskList.projectKey(app))
        // Another project's scope never shows it.
        #expect(TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "other")), kept: kept).focus == nil)
    }

    /// A focused project's open count is its page's (T252): a test file's
    /// lines, here TESTING.md's headings read as tests not run, are tests,
    /// not tasks, so the card, the box and Next all leave them out.
    @Test func aKeptProjectCountsItsTasksAsItsPageDoes() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/PLAN.md": "## Phase 1 · Start\n- [ ] One\n- [ ] Two\n",
            "app/TESTING.md": "# Testing\n\n## Unit tests\n\nRun them.\n\n## Transcripts\n\nRead them.\n",
        ])
        let app = RootPath(root: root, path: "app")
        let focus = try #require(TaskList.build(snapshot, scope: .all, kept: KeptFocus(projects: [app])).focus)
        let page = TaskList.build(snapshot, scope: .project(app)).nextTasks().open
        #expect(page == 2)
        #expect(focus.fileFocus?.open == page)
        #expect(focus.fileFocus?.files == 1)
        #expect(TaskList.blockTasks(focus, in: snapshot).map(\.item.path) == ["app/PLAN.md", "app/PLAN.md"])
    }

    /// A project that's the focus leads Today over another project's
    /// focus, even a `#p0`, until one is set today.
    @Test func aKeptProjectLeadsToday() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TODO.md": "- [ ] Plain #todo\n",
            "other/TODO.md": "- [ ] Typed #todo #focus #p0\n",
        ])
        let app = RootPath(root: root, path: "app")
        let kept = KeptFocus(projects: [app])
        #expect(TaskList.build(snapshot, scope: .today, kept: kept).focus.map(TaskList.Key.init) == TaskList.projectKey(app))
        let typed = try #require(snapshot.items.first { $0.item.isFocus })
        let setToday: Set<TaskList.Key> = [TaskList.Key(typed)]
        #expect(TaskList.build(snapshot, scope: .today, setToday: setToday, kept: kept).focus.map(TaskList.Key.init) == TaskList.Key(typed))
    }

    /// A project that's the focus leads its `#focus` task, which is its
    /// Next (question 105, as recommended).
    @Test func aKeptProjectLeadsItsFocusedTask() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TODO.md": "- [ ] Urgent #todo #p0\n- [ ] The one #todo #focus\n",
        ])
        let app = RootPath(root: root, path: "app")
        let list = TaskList.build(snapshot, scope: .all, kept: KeptFocus(projects: [app]))
        #expect(list.focus.map(TaskList.Key.init) == TaskList.projectKey(app))
        #expect(list.focus?.fileFocus?.next == "The one #todo #focus")
        #expect(list.queued == 2)
    }

    /// Focus File, kept by the app with nothing written (question 85): a
    /// file with open tasks, or a draft with none; not a file with nothing
    /// open, nor a published post.
    @Test func aKeptFileIsTheFocus() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/notes.md": "- [ ] First #todo\n- [ ] Second #todo\n",
            "app/empty.md": "- [x] Done #todo\n",
            "app/hugo.toml": "title = \"App\"\n",
            "app/content/posts/draft.md": "---\ntitle: \"Draft\"\ndraft: true\n---\n\nNothing.\n",
            "app/content/posts/live.md": "---\ntitle: \"Live\"\ndraft: false\n---\n\nNothing.\n",
        ])
        func focus(_ path: String) -> IndexedItem? {
            TaskList.build(snapshot, scope: .all, kept: KeptFocus(files: [RootPath(root: root, path: path)])).focus
        }
        #expect(snapshot.focusFiles.isEmpty)
        #expect(focus("app/notes.md")?.fileFocus?.open == 2)
        #expect(focus("app/notes.md").map(TaskList.Key.init) == TaskList.fileKey(RootPath(root: root, path: "app/notes.md")))
        #expect(focus("app/empty.md") == nil)
        #expect(focus("app/content/posts/draft.md")?.fileFocus?.title == "Draft")
        #expect(focus("app/content/posts/live.md") == nil)
    }

    /// A folder's loose file can be the focus at file level, kept by the
    /// app, as a project's file can (question 106).
    @Test func aKeptLooseFileIsTheFocus() async throws {
        let (snapshot, root, _) = try await snapshot([
            "loose.md": "- Call the bank #todo\n- Book the car #todo\n",
            "app/.git/HEAD": "ref: refs/heads/main\n",
            "app/TODO.md": "- [ ] Ship\n",
        ])
        let file = RootPath(root: root, path: "loose.md")
        let list = TaskList.build(snapshot, scope: .today, kept: KeptFocus(files: [file]))
        #expect(list.focus?.fileFocus?.open == 2)
        #expect(list.focus?.fileFocus?.isProject == false)
        #expect(list.groups.first?.project == nil)
    }

    /// Focus Phase writes `#focus` on the phase's heading: the name leaves
    /// the tag out, the card shows the block, and the phase opens beside
    /// the current one (questions 79 and 80).
    @Test func aFocusedPhaseOpensBesideTheCurrentOne() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/PLAN.md": "# Plan\n\n## Phase 1 · Setup\n\n- [x] Done\n\n## Phase 2 · Build\n\n- [x] A\n- [ ] B\n\n## Phase 3 · Beta #focus\n\n- [ ] Notarize\n- [ ] Appcast\n",
        ])
        let focus = TaskList.build(snapshot, scope: .all).focus?.fileFocus
        #expect(focus?.title == "Phase 3 · Beta")
        #expect(focus?.open == 2)
        #expect(focus?.next == "Notarize")
        let plan = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app"))).groups.first?.sections.first
        #expect(plan?.phases?.map(\.name) == ["Phase 1 · Setup", "Phase 2 · Build", "Phase 3 · Beta"])
        #expect(plan?.currentPhase == 1)
        #expect(plan?.focusedPhases == [2])
        #expect(plan?.openPhases == [1, 2])
        // Folded by hand, it stays folded.
        let folded = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")),
                                    phaseStates: [RootPath(root: root, path: "app/PLAN.md"): ["Phase 3 · Beta": false]])
        #expect(folded.groups.first?.sections.first?.openPhases == [1])
    }

    /// A heading's or a file's `#snooze` keeps its tasks out, and the
    /// project's scope says so (question 92); a line's own doesn't.
    @Test func aSnoozedBlockSaysWhy() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TODO.md": "# TODO\n\n## Now\n\n- [ ] Ship\n\n## Someday #snooze\n\n- [ ] Tray popover\n- [ ] Widgets\n- [ ] Own #snooze\n",
            "app/ideas.md": "# Ideas #snooze\n\n- Later #todo\n",
        ])
        let app = RootPath(root: root, path: "app")
        let group = TaskList.build(snapshot, scope: .project(app)).groups.first
        #expect(rows(TaskList.build(snapshot, scope: .project(app))) == ["app|Now|Ship"])
        #expect(group?.snoozed.map(\.title) == ["Someday", "ideas.md"])
        #expect(group?.snoozed.map(\.count) == [2, 1])
        #expect(group?.snoozed.map(\.isFile) == [false, true])
        #expect(TaskList.build(snapshot, scope: .all).groups.first?.snoozed == [])
    }

    @Test func aPublishedPostIsNeverTheFocus() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/hugo.toml": "title = \"App\"\n",
            "app/content/posts/sidebars.md": "---\ntitle: \"Sidebars, revisited #focus\"\ndraft: false\n---\n\nOpening (#todo find link).\n",
        ])
        #expect(TaskList.build(snapshot, scope: .all).focus?.fileFocus == nil)
    }

    @Test func aFileWithNothingOpenIsntTheFocus() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/PLAN.md": "# Plan\n\n#focus\n\n## Build\n\n- [x] Sketch\n",
            "app/notes.md": "- Other work #todo\n",
        ])
        #expect(TaskList.build(snapshot, scope: .all).focus == nil)
    }

    /// A `#focus` heading, typed by hand, shows on the card as its block
    /// (docs/design/focus.md, Focus a block, question 51).
    @Test func aHeadingsFocusIsItsBlock() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/notes.md": "## Goals #todo #focus\n\n- [ ] Ship the heading test\n- [ ] And another\n",
        ])
        #expect(snapshot.focusFiles.isEmpty)
        let focus = TaskList.build(snapshot, scope: .all).focus
        #expect(focus.map(TaskList.Key.init) == TaskList.sectionKey(RootPath(root: root, path: "app/notes.md"), heading: "Goals"))
        #expect(focus?.fileFocus?.title == "Goals")
        #expect(focus?.fileFocus?.source == "notes.md")
        #expect(focus?.fileFocus?.open == 2)
        #expect(focus?.fileFocus?.next == "Ship the heading test")
        #expect(focus?.fileFocus?.nextLine == 3)
    }

    /// Any `##` or deeper heading, in a task file too, its subsections
    /// included; a test file's block waits only on tests not yet run.
    @Test func aSectionInATaskFileIsTheFocus() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TESTING.md": "# Testing\n\n## Round 2 #focus\n\n- [x] T1. Passed\n- [ ] T2. Failed #fail\n\n### More\n\n- [ ] T3. To run\n\n## Round 1\n\n- [ ] T0. Old\n",
        ])
        let list = TaskList.build(snapshot, scope: .all)
        #expect(list.focus?.fileFocus?.title == "Round 2")
        #expect(list.focus?.fileFocus?.open == 1)
        #expect(list.focus?.fileFocus?.next == "T3. To run")
        let tests = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")), files: .tests)
        let sections = tests.groups.flatMap(\.sections)
        #expect(sections.first { $0.title == "Round 2" }?.block?.focus == true)
        #expect(sections.first { $0.title == "More" }?.block?.focus == false)
        #expect(sections.first { $0.title == "Round 1" }?.block?.level == 2)
    }

    @Test func aSectionWithNothingOpenIsntTheFocus() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "## Done #focus\n\n- [x] Finished\n\n## Later\n\n- [ ] Open\n",
        ])
        #expect(TaskList.build(snapshot, scope: .all).focus == nil)
    }

    @Test func theIdeasFilterAddsIdeasToTheirGroups() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/notes.md": "- Ship it #todo\n- Ligatures as a service #idea\n- Old thought #idea #snooze\n",
        ])
        #expect(rows(TaskList.build(snapshot, scope: .all, ideas: true)) == [
            "app|notes.md|Ship it #todo", "app|notes.md|Ligatures as a service #idea",
        ])
        #expect(rows(TaskList.build(snapshot, scope: .all, tasks: false, ideas: true)) == [
            "app|notes.md|Ligatures as a service #idea",
        ])
    }

    @Test func tasksComeBeforeIdeasEachByPriority() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/notes.md": "- An idea #idea\n- Plain task #todo\n- Urgent idea #idea #p0\n- Urgent task #todo #p1\n",
        ])
        #expect(rows(TaskList.build(snapshot, scope: .all, ideas: true)) == [
            "app|notes.md|Urgent task #todo #p1", "app|notes.md|Plain task #todo",
            "app|notes.md|Urgent idea #idea #p0", "app|notes.md|An idea #idea",
        ])
        let sections = TaskList.build(snapshot, scope: .all, ideas: true).groups.first?.sections ?? []
        #expect(sections.map(\.title) == ["notes.md"])
    }

    @Test func aBugsFilesOpenSectionTakesTheFilesName() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/BUGS.md": "# Bugs\n\n## Open\n\n- [ ] **Panel flickers**\n\n## Fixed\n\n- [x] Old\n",
            "app/ISSUES.md": "# Issues\n\n## Open\n\n### Panel\n\n- [ ] **Too wide**\n",
            "app/notes.md": "## Open\n\n- Keep it #todo\n",
        ])
        let titles = TaskList.build(snapshot, scope: .all).groups.flatMap(\.sections).map(\.title)
        #expect(titles.contains("BUGS.md"))
        #expect(titles.contains("Panel"))
        #expect(titles.contains("Open"))
        #expect(!titles.contains("ISSUES.md"))
        // Search still finds it by its heading.
        #expect(rows(TaskList.build(snapshot, scope: .all, search: SearchQuery("open"))).contains("app|BUGS.md|**Panel flickers**"))
    }

    @Test func aTagNoProjectClaimsIsItsOwnGroup() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "- [ ] In the app\n",
            "notes.md": "- Buy seeds #garden #todo\n- Raised beds #garden #idea\n- Loose #todo\n",
        ])
        #expect(rows(TaskList.build(snapshot, scope: .all, ideas: true)).filter { !$0.hasPrefix("app|") } == [
            "#garden|notes.md|Buy seeds #garden #todo", "#garden|notes.md|Raised beds #garden #idea",
            "\(snapshot.roots[0].name)|notes.md|Loose #todo",
        ])
    }

    @Test func todaysIdeasArePrioritisedOrNewByTheLine() async throws {
        var (snapshot, _, _) = try await snapshot([
            "app/notes.md": "- Old thought #idea\n- Big one #idea #p1\n- Fresh #idea\n- A focus #idea #focus\n",
        ])
        let fresh = try #require(snapshot.items.firstIndex { $0.item.displayText == "Fresh #idea" })
        snapshot.items[fresh].ideaSince = Date()
        snapshot.items[fresh].openSince = Date()
        let list = TaskList.build(snapshot, scope: .today, tasks: false, ideas: true)
        // The file changed today, but that doesn't make its old ideas new.
        #expect(rows(list) == ["app|notes.md|Big one #idea #p1", "app|notes.md|Fresh #idea"])
        // An idea is never the focus card.
        #expect(list.focus == nil)
    }

    @Test func aProjectsRowsKeepTheirFileOrderWithinAPriority() async throws {
        var (snapshot, root, _) = try await snapshot([
            "app/TODO.md": "- [ ] T19\n- [ ] T20\n- [ ] Urgent #p1\n- [ ] T21\n",
        ])
        // T21 then T19 are new, which no longer moves them in a project.
        for (text, ago) in [("T21", 0.0), ("T19", 60.0)] {
            let at = try #require(snapshot.items.firstIndex { $0.item.displayText == text })
            snapshot.items[at].openSince = Date().addingTimeInterval(-ago)
        }
        let app = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        #expect(rows(app) == ["app|TODO.md|Urgent #p1", "app|TODO.md|T19", "app|TODO.md|T20", "app|TODO.md|T21"])
        #expect(rows(TaskList.build(snapshot, scope: .all)) == rows(app))
        // Newness picks Today's rows (T20 isn't new), not their order.
        #expect(rows(TaskList.build(snapshot, scope: .today)) == ["app|TODO.md|Urgent #p1", "app|TODO.md|T19",
                                                                  "app|TODO.md|T21"])
    }

    @Test func testFilesShowUnderAllAndTestsOnly() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TESTING.md": "- [ ] T1. A hand test\n",
            "app/TODO.md": "- [ ] Real work\n- A thought #idea\n",
            "app/BUGS.md": "- [ ] A bug\n",
        ])
        let app = TaskList.Scope.project(RootPath(root: root, path: "app"))
        func listed(tasks: Bool = true, ideas: Bool = false, files: ShowFile? = nil) -> [String] {
            rows(TaskList.build(snapshot, scope: app, tasks: tasks, ideas: ideas, files: files)).sorted()
        }
        // Tasks and Ideas leave tests out; Bugs stay work.
        #expect(listed() == ["app|BUGS.md|A bug", "app|TODO.md|Real work"])
        #expect(listed(tasks: false, ideas: true) == ["app|TODO.md|A thought #idea"])
        // All and Tests show them.
        #expect(listed(ideas: true).contains("app|TESTING.md|T1. A hand test"))
        #expect(listed(ideas: true, files: .tests) == ["app|TESTING.md|T1. A hand test"])
    }

    @Test func aTestFilesSectionTalliesEveryTest() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TESTING.md": "# Hand tests\n- [x] T1. One\n- [ ] T2. Two #fail\n- [!] T3. Three\n- [ ] T4. Four\n",
            "app/TODO.md": "- [ ] Real work\n",
        ])
        let list = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")), ideas: true)
        let sections = list.groups.flatMap(\.sections)
        let tests = try #require(sections.first { $0.file.path.hasSuffix("TESTING.md") })
        #expect(tests.tally == TestTally(passed: 1, failed: 2, notRun: 1))
        #expect(sections.first { $0.file.path.hasSuffix("TODO.md") }?.tally == nil)
    }

    @Test func oneProjectScope() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TODO.md": "- [ ] In the app\n",
            "notes.md": "- Elsewhere #todo\n",
        ])
        let list = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        #expect(rows(list) == ["app|TODO.md|In the app"])
    }

    @Test func focusLeadsAndStaysARowInItsSection() async throws {
        let (snapshot, _, _) = try await snapshot(["app/TODO.md": "- [ ] First\n- [ ] The one #focus\n"])
        let list = TaskList.build(snapshot, scope: .all)
        #expect(list.focus?.item.displayText == "The one #focus")
        #expect(rows(list) == ["app|TODO.md|First", "app|TODO.md|The one #focus"])
    }

    @Test func itemsFinishedWhileOpenStay() async throws {
        let (snapshot, _, _) = try await snapshot(["app/TODO.md": "- [x] Just now\n- [x] Long ago\n"])
        let just = try #require(snapshot.items.first { $0.item.displayText == "Just now" })
        let list = TaskList.build(snapshot, scope: .all, keep: [TaskList.Key(just)])
        #expect(rows(list) == ["app|TODO.md|Just now"])
    }

    @Test func finishedItemsRollOffAfterYesterday() async throws {
        var (snapshot, root, _) = try await snapshot([
            "app/TODO.md": "- [x] This morning\n- [x] Last night\n- [x] Two days ago\n- [x] Before the app\n- [ ] Open\n",
        ])
        let calendar = Calendar.current
        let now = try #require(calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date()))
        func finished(_ text: String, daysAgo: Int, hour: Int, beforeFirstRead: Bool = false) throws {
            let at = try #require(snapshot.items.firstIndex { $0.item.displayText == text })
            let day = try #require(calendar.date(byAdding: .day, value: -daysAgo, to: now))
            snapshot.items[at].doneSince = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)
            snapshot.items[at].doneBeforeFirstRead = beforeFirstRead
        }
        try finished("This morning", daysAgo: 0, hour: 9)
        try finished("Last night", daysAgo: 1, hour: 1)
        try finished("Two days ago", daysAgo: 2, hour: 23)
        try finished("Before the app", daysAgo: 0, hour: 8, beforeFirstRead: true)
        // Open and new today, so Today lists it too.
        let open = try #require(snapshot.items.firstIndex { $0.item.displayText == "Open" })
        snapshot.items[open].openSince = now
        // The same rule in every list, Today included: rows keep the file's order.
        let expected = ["app|TODO.md|This morning", "app|TODO.md|Last night", "app|TODO.md|Open"]
        for scope in [TaskList.Scope.all, .project(RootPath(root: root, path: "app")), .today] {
            #expect(rows(TaskList.build(snapshot, scope: scope, now: now)) == expected)
        }
    }

    @Test func clearFinishedSetsTheDelay() async throws {
        var (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "- [x] A minute ago\n- [x] Five minutes ago\n- [x] This morning\n- [x] Yesterday\n- [x] Unseen\n",
        ])
        let calendar = Calendar.current
        let now = try #require(calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date()))
        func finished(_ text: String, _ at: Date?) throws {
            let index = try #require(snapshot.items.firstIndex { $0.item.displayText == text })
            snapshot.items[index].doneSince = at
            snapshot.items[index].doneBeforeFirstRead = false
        }
        try finished("A minute ago", now.addingTimeInterval(-50))
        try finished("Five minutes ago", now.addingTimeInterval(-300))
        try finished("This morning", now.addingTimeInterval(-3 * 3600))
        try finished("Yesterday", calendar.date(byAdding: .day, value: -1, to: now))
        // Just ticked in this view, before the app has read it back.
        try finished("Unseen", nil)
        let unseen = try #require(snapshot.items.first { $0.item.displayText == "Unseen" })
        func shown(_ clear: ClearFinished, keep: Bool = true) -> [String] {
            rows(TaskList.build(snapshot, scope: .all, keep: keep ? [TaskList.Key(unseen)] : [], clearFinished: clear, now: now))
                .map { $0.replacingOccurrences(of: "app|TODO.md|", with: "") }
        }
        #expect(shown(.fiveMinutes) == ["A minute ago", "Unseen"])
        #expect(shown(.fifteenMinutes) == ["A minute ago", "Five minutes ago", "Unseen"])
        #expect(shown(.nextDay) == ["A minute ago", "Five minutes ago", "This morning", "Yesterday", "Unseen"])
        #expect(shown(.fiveMinutes, keep: false) == ["A minute ago"])
        // The view knows when to look again: the minute-old one, 250 s on.
        let list = TaskList.build(snapshot, scope: .all, clearFinished: .fiveMinutes, now: now)
        #expect(list.nextClear == now.addingTimeInterval(250))
    }

    /// A saved choice that's gone reads as the nearest one left.
    @Test func retiredClearChoicesMoveToTheNearest() {
        #expect(ClearFinished(saved: "oneMinute") == .fiveMinutes)
        #expect(ClearFinished(saved: "threeMinutes") == .fiveMinutes)
        #expect(ClearFinished(saved: "oneHour") == .fifteenMinutes)
        #expect(ClearFinished(saved: "endOfDay") == .nextDay)
        #expect(ClearFinished(saved: "nextDay") == .nextDay)
        #expect(ClearFinished(saved: "fifteenMinutes") == .fifteenMinutes)
        #expect(ClearFinished(saved: "nonsense") == nil)
    }

    /// Kept in view, a row ticked with a delay in minutes still clears once
    /// the app has seen it done and the delay has passed.
    @Test func aKeptRowClearsAfterAMinutesDelay() async throws {
        var (snapshot, _, _) = try await snapshot(["app/TODO.md": "- [x] Ticked\n"])
        let index = try #require(snapshot.items.firstIndex { $0.item.displayText == "Ticked" })
        let now = Date()
        snapshot.items[index].doneSince = now.addingTimeInterval(-400)
        snapshot.items[index].doneBeforeFirstRead = false
        let key = TaskList.Key(snapshot.items[index])
        #expect(rows(TaskList.build(snapshot, scope: .all, keep: [key], clearFinished: .fiveMinutes, now: now)).isEmpty)
        #expect(rows(TaskList.build(snapshot, scope: .all, keep: [key], clearFinished: .nextDay, now: now)).count == 1)
    }

    /// A row the squash notice's Undo brought back stays past its delay.
    @Test func aRolledBackRowStaysPastItsDelay() async throws {
        var (snapshot, _, _) = try await snapshot(["app/TODO.md": "- [x] Ticked\n"])
        let index = try #require(snapshot.items.firstIndex { $0.item.displayText == "Ticked" })
        let now = Date()
        snapshot.items[index].doneSince = now.addingTimeInterval(-400)
        snapshot.items[index].doneBeforeFirstRead = false
        let key = TaskList.Key(snapshot.items[index])
        #expect(rows(TaskList.build(snapshot, scope: .all, clearFinished: .fiveMinutes, now: now)).isEmpty)
        #expect(rows(TaskList.build(snapshot, scope: .all, clearFinished: .fiveMinutes, rolledBack: [key], now: now)).count == 1)
    }

    @Test func aTaggedSectionGoesOnceAllItsItemsRollOff() async throws {
        var (snapshot, _, _) = try await snapshot(["notes.md": "### Errands #todo\n- [x] Bank\n- [x] Post\n"])
        let bank = try #require(snapshot.items.firstIndex { $0.item.displayText == "Bank" })
        snapshot.items[bank].doneSince = Date()
        snapshot.items[bank].doneBeforeFirstRead = false
        let list = TaskList.build(snapshot, scope: .all)
        #expect(rows(list).count == 1)
        #expect(list.groups.first?.sections.first?.isDone == true)
        snapshot.items[bank].doneSince = Date.distantPast
        #expect(TaskList.build(snapshot, scope: .all).groups.isEmpty)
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

    /// A tagged heading's checkboxes and its own tagged lines are one
    /// group, in the file's order (T284).
    @Test func aTaggedSectionHoldsItsTaggedLinesToo() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/notes.md": "# Book notes\n\n### Chapter 3 #todo\n\n- [ ] Rewrite the opening scene\n- [ ] Check the timeline\n\n"
                + "A loose paragraph about pacing #todo\n\nAnother paragraph to tighten #todo\n\n## Later\n\nA line under another heading #todo\n",
            "app/first.md": "### Draft #todo\n\nA tagged line first #todo\n\n- [ ] Then a box\n",
        ])
        let sections = try #require(TaskList.build(snapshot, scope: .all).groups.first?.sections)
        let chapter = sections.filter { $0.title.hasPrefix("Chapter 3") }
        #expect(chapter.count == 1)
        #expect(chapter.first?.heading != nil)
        #expect(chapter.first?.rows.map(\.item.displayText) == [
            "Rewrite the opening scene", "Check the timeline",
            "A loose paragraph about pacing #todo", "Another paragraph to tighten #todo",
        ])
        #expect(sections.contains { $0.title == "Later" && $0.rows.count == 1 })
        let draft = sections.filter { $0.title.hasPrefix("Draft") }
        #expect(draft.count == 1)
        #expect(draft.first?.heading != nil)
        #expect(draft.first?.rows.map(\.item.displayText) == ["A tagged line first #todo", "Then a box"])
    }

    @Test func todayHoldsFocusTopPrioritiesAndRecentLines() async throws {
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
        var snapshot = try await index.snapshot()
        // A task is recent by its own line, first seen or changed in the
        // last two days; lines there at the first read are old, whatever
        // their file's date (notes.md was written just now).
        func seen(_ text: String, at date: Date) throws {
            let at = try #require(snapshot.items.firstIndex { $0.item.displayText == text })
            snapshot.items[at].openSince = date
        }
        try seen("Fresh #todo", at: now)
        try seen("Fresh but snoozed #todo #snooze", at: now)
        try seen("Day before yesterday #todo", at: dayBefore)

        let list = TaskList.build(snapshot, scope: .today, now: now)
        #expect(list.focus?.item.displayText == "The one #focus")
        #expect(rows(list) == ["app|TODO.md|Urgent #p0", "app|TODO.md|Soon #p1", "app|TODO.md|The one #focus",
                               "app|notes.md|Fresh #todo"])
        #expect(rows(TaskList.build(snapshot, scope: .all, now: now)).count == 7)
    }

    @Test func todaysBudgetCapsEachProjectAndTheWhole() async throws {
        let tree = try TempTree()
        for repo in ["app", "blog", "cli"] { try tree.gitRepo(repo, committed: Date()) }
        try tree.write("app/TODO.md", "- [ ] A1\n- [ ] A2\n- [ ] A3\n- [ ] A4\n- [ ] Urgent #p1\n- [ ] Lead #focus\n- [ ] Done one\n")
        try tree.write("blog/TODO.md", "- [ ] B1\n- [ ] B2\n- New idea #idea\n")
        try tree.write("cli/TODO.md", "- [ ] C1\n")
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        var snapshot = try await index.snapshot()
        // Newest first: A4, A3, … by the minute, then B, then C oldest.
        let now = Date()
        let order = ["A4", "A3", "A2", "A1", "B2", "B1", "C1", "Urgent #p1", "Lead #focus", "New idea #idea", "Done one"]
        for (at, text) in order.enumerated() {
            let item = try #require(snapshot.items.firstIndex { $0.item.displayText == text })
            snapshot.items[item].openSince = now.addingTimeInterval(-Double(at) * 60)
        }
        // A finished row keeps its slot, ahead of newer ones.
        let done = try #require(snapshot.items.firstIndex { $0.item.displayText == "Done one" })
        snapshot.items[done].item.status = .done
        snapshot.items[done].doneSince = now
        let budget = TaskList.Budget(perProject: 2, total: 4)
        func build(opened: Set<String> = [], foldOpen: Bool = false) -> TaskList {
            TaskList.build(snapshot, scope: .today, ideas: true, budget: budget, opened: opened, foldOpen: foldOpen, now: now)
        }
        let list = build()
        // app: Done one and A4 fill its two; blog gets B2 and B1; cli has no room.
        #expect(Set(rows(list)) == ["app|TODO.md|Done one", "app|TODO.md|A4", "app|TODO.md|Urgent #p1",
                                    "app|TODO.md|Lead #focus", "blog|TODO.md|B2", "blog|TODO.md|B1",
                                    "blog|TODO.md|New idea #idea"])
        #expect(list.groups.map(\.held) == [3, 0])
        #expect(list.foldedGroups == ["cli"])
        // The picker's Today reads the folded projects by ref, after the groups'.
        #expect(list.foldedProjects.map(\.path) == ["cli"])
        #expect(list.groups.compactMap(\.project).map(\.path) == ["app", "blog"])
        #expect(list.foldedRows == 1)
        #expect(list.heldBack.count == 4)

        // An opened "N more" lists the rest in place; the closing line opens to its projects.
        let app = try #require(list.groups.first { $0.title == "app" })
        let opened = build(opened: [app.id], foldOpen: true)
        #expect(rows(opened).count == 11)
        #expect(opened.groups.first { $0.title == "app" }?.opened == true)
        #expect(opened.firstFoldedGroup == opened.groups.last?.id)

        // Search passes over the budget.
        #expect(rows(TaskList.build(snapshot, scope: .today, search: SearchQuery("A"), budget: budget, now: now)).count >= 4)
    }

    /// Squash Done takes every finished row in its scope, block or list,
    /// those the budget held back included, so one squash is enough; and a
    /// finished row held back stays held when a slot frees, so it never
    /// arrives already finished (BUGS.md, Squash Done on Today works only once).
    @Test func squashDoneReachesFinishedRowsTheBudgetHeldBack() async throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/TODO.md", "- [ ] A1\n- [ ] A2\n- [x] D1\n- [x] D2\n- [x] D3\n")
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        var snapshot = try await index.snapshot()
        let now = Date()
        for (at, text) in ["D1", "D2", "D3", "A1", "A2"].enumerated() {
            let item = try #require(snapshot.items.firstIndex { $0.item.displayText == text })
            snapshot.items[item].openSince = now.addingTimeInterval(-Double(at) * 60)
            if text.hasPrefix("D") {
                snapshot.items[item].doneSince = now
                snapshot.items[item].doneBeforeFirstRead = false
            }
        }
        let budget = TaskList.Budget(perProject: 2, total: 4)
        func build(heldBefore: Set<TaskList.Key> = []) -> TaskList {
            TaskList.build(snapshot, scope: .today, budget: budget, heldBefore: heldBefore, now: now)
        }
        func names(_ items: [IndexedItem]) -> [String] { items.map(\.item.displayText).sorted() }
        let first = build()
        #expect(Set(rows(first)) == ["app|TODO.md|D1", "app|TODO.md|D2"])
        // The header's, the group's and the block's Squash Done take D3 too.
        #expect(names(first.finished) == ["D1", "D2", "D3"])
        let app = try #require(first.groups.first)
        #expect(names(app.finished) == ["D1", "D2", "D3"])
        #expect(names(try #require(app.sections.first).finished) == ["D1", "D2", "D3"])

        // Squashing them all leaves only open rows.
        func squash(_ texts: Set<String>) {
            for at in snapshot.items.indices where texts.contains(snapshot.items[at].item.displayText) {
                snapshot.items[at].squashed = true
            }
        }
        var squashed = snapshot
        swap(&squashed, &snapshot)
        squash(["D1", "D2", "D3"])
        #expect(Set(rows(build(heldBefore: first.heldBack))) == ["app|TODO.md|A1", "app|TODO.md|A2"])
        swap(&squashed, &snapshot)

        // D1 and D2 go (a timed clear, or the shown rows squashed): D3 was
        // held back, so it stays held, and the slots go to open rows.
        squash(["D1", "D2"])
        let after = build(heldBefore: first.heldBack)
        #expect(Set(rows(after)) == ["app|TODO.md|A1", "app|TODO.md|A2"])
        #expect(names(after.finished) == ["D3"])
        // Without that memory (a first build), the finished row leads.
        #expect(rows(build()).contains("app|TODO.md|D3"))
    }

    @Test func anEditToABusyFileBringsOnlyItsNewLineToToday() async throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/PLAN.md", "## Phase 1\n\n- [ ] Old one\n- [ ] Old two\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        try tree.write("app/PLAN.md", "## Phase 1\n\n- [ ] Old one\n- [ ] Old two\n- [ ] Added today\n")
        await index.apply(paths: [tree.absolute("app/PLAN.md")], root: root)
        let snapshot = try await index.snapshot()
        let today = TaskList.build(snapshot, scope: .today).groups.flatMap(\.sections).flatMap(\.rows).map(\.item.displayText)
        #expect(today == ["Added today"])
        #expect(TaskList.build(snapshot, scope: .all).groups.flatMap(\.sections).flatMap(\.rows).count == 3)
    }

    @Test func aFirstRunsTodayFillsFromTheNewestFiles() async throws {
        // BUGS.md: a first run's Today showed one idea, since every line was
        // there when the app first read it.
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.gitRepo("old", committed: Date())
        try tree.write("app/TODO.md", "- [ ] Fresh one\n- [ ] Fresh two\n- [ ] Urgent #p1\n")
        try tree.write("old/TODO.md", "- [ ] Stale one\n")
        try tree.touch("old/TODO.md", daysAgo: 40)
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        let list = TaskList.build(snapshot, scope: .today, budget: TaskList.Budget(perProject: 3, total: 2))
        // The newest file's lines first (#p1 always shows); the budget holds back the rest.
        #expect(rows(list) == ["app|TODO.md|Urgent #p1", "app|TODO.md|Fresh one", "app|TODO.md|Fresh two"])
        #expect(list.filledFromRecent)

        // Once a line is seen new, Today is its own again.
        try tree.write("old/TODO.md", "- [ ] Stale one\n- [ ] Added today\n")
        await index.apply(paths: [tree.absolute("old/TODO.md")], root: root)
        let later = TaskList.build(try await index.snapshot(), scope: .today)
        #expect(rows(later) == ["app|TODO.md|Urgent #p1", "old|TODO.md|Added today"])
        #expect(!later.filledFromRecent)
    }

    @Test func vaultsAreProjectsAndLooseItemsGroupByRoot() async throws {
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

    func twoProjects(_ files: [String: String], touched: [String: Double] = [:], now: Date = Date())
        async throws -> (IndexSnapshot, RootID, TempTree) {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: now)
        try tree.gitRepo("site", committed: now)
        // A file not in `touched` is two days old, as in `snapshot`.
        for (path, text) in files { try tree.write(path, text); try tree.touch(path, daysAgo: 2, from: now) }
        for (path, days) in touched { try tree.touch(path, daysAgo: days, from: now) }
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        return (try await index.snapshot(), root, tree)
    }

    @Test func eachGroupHasItsOwnFocusAndTheMostActiveLeads() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/TODO.md": "- [ ] App focus #focus\n- [ ] App work\n",
            "site/TODO.md": "- [ ] Site focus #focus\n- [ ] Site work\n",
        ], touched: ["app/TODO.md": 3])
        let all = TaskList.build(snapshot, scope: .all)
        #expect(all.focus?.item.displayText == "Site focus #focus")
        // The card's group leads the list.
        #expect(all.groups.map { $0.focus?.item.displayText } == ["Site focus #focus", "App focus #focus"])
        #expect(rows(all) == ["site|TODO.md|Site focus #focus", "site|TODO.md|Site work", "app|TODO.md|App focus #focus",
                              "app|TODO.md|App work"])
        #expect(all.promptID == "all")

        let app = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        #expect(app.focus?.item.displayText == "App focus #focus")
        #expect(rows(app) == ["app|TODO.md|App focus #focus", "app|TODO.md|App work"])
        #expect(app.promptID == "\(root)/app")
    }

    @Test func theCardPicksByPriorityThenNewestFileThenOrder() async throws {
        let (urgent, _, _) = try await twoProjects([
            "app/TODO.md": "- [ ] First #focus\n- [ ] Second #focus\n",
            "app/old.md": "- Older but urgent #todo #focus #p1\n",
        ], touched: ["app/old.md": 3])
        #expect(TaskList.build(urgent, scope: .all).focus?.item.displayText == "Older but urgent #todo #focus #p1")

        let (newest, _, _) = try await twoProjects([
            "app/TODO.md": "- [ ] First #focus\n- [ ] Second #focus\n",
            "app/new.md": "- Newer #todo #focus\n",
        ], touched: ["app/TODO.md": 3])
        #expect(TaskList.build(newest, scope: .all).focus?.item.displayText == "Newer #todo #focus")

        let (order, _, _) = try await twoProjects(["app/TODO.md": "- [ ] First #focus\n- [ ] Second #focus\n"])
        let list = TaskList.build(order, scope: .all)
        #expect(list.focus?.item.displayText == "First #focus")
        #expect(rows(list) == ["app|TODO.md|First #focus", "app|TODO.md|Second #focus"])
    }

    /// The card shows the heading's block, not one of its items (question 51).
    @Test func aFocusHeadingIsTheBlockOnTheCard() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/notes.md": "### Launch #todo #focus\n- [ ] Write notes\n- [ ] Tag it #p0\n",
        ])
        let list = TaskList.build(snapshot, scope: .all)
        #expect(list.focus?.fileFocus?.title == "Launch")
        #expect(list.focus?.fileFocus?.next == "Write notes")
        #expect(rows(list) == ["app|Launch #todo #focus|Tag it #p0", "app|Launch #todo #focus|Write notes"])
    }

    @Test func todayListsFocusRowsTheCardsIncluded() async throws {
        let (snapshot, _, _) = try await twoProjects([
            "app/TODO.md": "- [ ] App focus #focus #p0\n- [ ] Urgent #p0\n",
            "site/TODO.md": "- [ ] Site focus #focus #p1\n",
        ])
        let today = TaskList.build(snapshot, scope: .today)
        #expect(today.focus?.item.displayText == "App focus #focus #p0")
        // The card's item stays a row, and site's focus, waiting in the queue, too.
        #expect(rows(today) == ["app|TODO.md|App focus #focus #p0", "app|TODO.md|Urgent #p0", "site|TODO.md|Site focus #focus #p1"])
        #expect(today.groups.first?.focus?.item.displayText == "App focus #focus #p0")
        #expect(today.promptID == "today")
    }

    @Test func yesterdaysFocusLeadsWhileItsOpen() async throws {
        let (snapshot, _, _) = try await twoProjects([
            "app/TODO.md": "- [ ] App focus #focus #p0\n",
            "site/TODO.md": "- [ ] Site focus #focus\n",
        ])
        let site = try #require(snapshot.items.first { $0.item.displayText == "Site focus #focus" })
        #expect(TaskList.build(snapshot, scope: .today, carried: TaskList.Key(site)).focus?.item.displayText == "Site focus #focus")
        #expect(TaskList.build(snapshot, scope: .today).focus?.item.displayText == "App focus #focus #p0")
    }

    @Test func noFocusLeavesThePromptToTheScope() async throws {
        let (snapshot, _, _) = try await snapshot(["app/TODO.md": "- [ ] Work\n- [x] Old focus #focus\n"])
        let list = TaskList.build(snapshot, scope: .all)
        #expect(list.focus == nil)
        #expect(list.groups.first?.focus == nil)
    }

    @Test func vaultsHaveTheirOwnScope() async throws {
        let (snapshot, root, _) = try await snapshot([
            "notes/.obsidian/app.json": "{}",
            "notes/daily/today.md": "- Water plants #todo #focus\n- Call the bank #todo\n",
            "app/TODO.md": "- [ ] In the app\n",
            "loose.md": "- Loose #todo\n",
        ])
        let vault = RootPath(root: root, path: "notes")
        #expect(TaskList.scopes(in: snapshot).map(\.name) == ["app", "notes"])
        let list = TaskList.build(snapshot, scope: .project(vault))
        #expect(list.focus?.item.displayText == "Water plants #todo #focus")
        #expect(rows(list) == ["notes|today.md|Water plants #todo #focus", "notes|today.md|Call the bank #todo"])
        #expect(list.promptID == "\(root)/notes")
        let all = TaskList.build(snapshot, scope: .all)
        // The vault's focus is the card's, so its group leads.
        #expect(all.groups.map(\.title) == ["notes", "app", snapshot.roots[0].name])
        #expect(all.groups.first?.project == vault)
    }

    @Test func aFocusRaisesItsSectionInItsGroup() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/TODO.md": "## Scanner\n- [ ] Urgent #p0\n## Docs\n- [ ] Write it\n- [ ] Ship it #focus\n",
            "app/notes.md": "### Launch #todo\n- [ ] Second focus #focus\n- [ ] Tag it\n",
        ], touched: ["app/TODO.md": 0.5, "app/notes.md": 1])
        let app = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        #expect(app.focus?.item.displayText == "Ship it #focus")
        #expect(app.groups.first?.sections.map(\.title) == ["Docs", "Scanner", "Launch #todo"])
        // Ordering only: once it's done, the section goes back to its place.
        var done = snapshot
        let at = try #require(done.items.firstIndex { $0.item.displayText == "Ship it #focus" })
        done.items[at].item.status = .done
        let after = TaskList.build(done, scope: .project(RootPath(root: root, path: "app")))
        #expect(after.focus?.item.displayText == "Second focus #focus")
        #expect(after.groups.first?.sections.map(\.title) == ["Launch #todo", "Scanner", "Docs"])
    }

    /// A file changed within the settling time leads its project, newest
    /// first, below the focus, the Plan and a `#p0`, then drops back once
    /// it's quiet; an edit while the pointer's over the list waits (T170).
    @Test func aFileBeingEditedLeadsUntilItSettles() async throws {
        let now = Date()
        let (snapshot, root, _) = try await twoProjects([
            "app/PLAN.md": "## One\n- [ ] Build\n",
            "app/TODO.md": "- [ ] Urgent #p0\n",
            "app/later.md": "- [ ] Next #p1 #todo\n",
            "app/review.md": "- [ ] Read it #todo\n",
            "app/notes.md": "- [ ] Note it #todo\n",
        ], touched: ["app/PLAN.md": 1, "app/TODO.md": 1, "app/later.md": 1, "app/review.md": 1, "app/notes.md": 1], now: now)
        let app = RootPath(root: root, path: "app")
        func titles(_ editing: [String: TimeInterval]) -> [String] {
            let files = editing.reduce(into: [RootPath: Date]()) { $0[RootPath(root: root, path: $1.key)] = now.addingTimeInterval(-$1.value) }
            return TaskList.build(snapshot, scope: .project(app), editing: files, now: now).groups.first?.sections.map(\.title) ?? []
        }
        #expect(titles([:]) == ["Plan", "TODO.md", "later.md", "notes.md", "review.md"])
        #expect(titles(["app/review.md": 60, "app/notes.md": 600, "app/TODO.md": 30])
            == ["Plan", "TODO.md", "review.md", "notes.md", "later.md"])
        // From the snapshot: what changed within the hour.
        var edited = snapshot
        edited.changed[RootPath(root: root, path: "app/review.md")] = now.addingTimeInterval(-60)
        #expect(TaskList.editing(in: edited, now: now).keys.contains(RootPath(root: root, path: "app/review.md")))
        #expect(TaskList.build(edited, scope: .project(app), now: now).groups.first?.sections.map(\.title)
            == ["Plan", "TODO.md", "review.md", "later.md", "notes.md"])
        // An hour quiet, it's back in its place, and the list said when.
        let list = TaskList.build(edited, scope: .project(app), now: now)
        #expect(list.nextClear == now.addingTimeInterval(TaskList.settlingTime - 60))
        let later = now.addingTimeInterval(TaskList.settlingTime)
        #expect(TaskList.build(edited, scope: .project(app), now: later).groups.first?.sections.map(\.title)
            == ["Plan", "TODO.md", "later.md", "notes.md", "review.md"])
    }

    /// The card's item stays a row in its section, for context, so a
    /// section holding only that item still shows, raised (2026-10-19).
    @Test func theCardsItemStaysInItsSection() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/TODO.md": "## Scanner\n- [ ] Urgent #p0\n## Deferred\n- [ ] Ship it #focus\n"
                + "## Docs\n- [ ] Write it\n- [ ] Second #focus\n",
            "site/TODO.md": "- [ ] Site work\n",
        ])
        let app = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        #expect(app.focus?.item.displayText == "Ship it #focus")
        #expect(app.groups.first?.sections.map(\.title) == ["Deferred", "Scanner", "Docs"])
        #expect(app.groups.first?.sections.first?.rows.map(\.item.displayText) == ["Ship it #focus"])
        // Not with tasks filtered out.
        let ideas = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")), tasks: false, ideas: true)
        #expect(ideas.groups.isEmpty)
    }

    @Test func aGrantedFolderThatIsARepoIsAProjectWithAScope() async throws {
        let tree = try TempTree()
        try tree.gitRepo("", committed: Date())
        try tree.write("TODO.md", "- [ ] At the top\n")
        try tree.gitRepo("lib", committed: Date())
        try tree.write("lib/TODO.md", "- [ ] In the lib\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        let name = snapshot.roots[0].name
        #expect(snapshot.projects.map(\.ref.path).sorted() == ["", "lib"])
        #expect(TaskList.scopes(in: snapshot).map(\.name) == [name, "\(name)/lib"])
        let top = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "")))
        #expect(rows(top) == ["\(name)|TODO.md|At the top"])
    }

    @Test func aNestedProjectIsNamedByItsPathFromItsParent() {
        // Directly inside, one folder between, and more than one, elided.
        #expect(ProjectInfo.nestedName("w42-theme", at: "sites/w42/w42-theme", in: "w42", at: "sites/w42") == "w42/w42-theme")
        #expect(ProjectInfo.nestedName("w42", at: "sites/w42/themes/w42", in: "w42", at: "sites/w42") == "w42/themes/w42")
        #expect(ProjectInfo.nestedName("site", at: "fugu/docs/sites/site", in: "fugu", at: "fugu") == "fugu/…/sites/site")
        // Its own name last, whatever its folder; a granted folder as the parent.
        #expect(ProjectInfo.nestedName("Lib", at: "themes/lib", in: "projects", at: "") == "projects/themes/Lib")
    }

    @Test func aNestedNameSortsRightAfterItsParent() {
        let names = ["w42-blog", "w42/themes/w42", "w42", "a/b", "w42/a"]
        #expect(names.sorted(by: ProjectInfo.nameOrder) == ["a/b", "w42", "w42/a", "w42/themes/w42", "w42-blog"])
    }

    @Test func nestedProjectsInTheScopeMenu() async throws {
        let tree = try TempTree()
        try tree.gitRepo("w42", committed: Date())
        try tree.write("w42/TODO.md", "- [ ] Site work\n")
        try tree.gitRepo("w42/themes/w42", committed: Date())
        try tree.write("w42/themes/w42/TODO.md", "- [ ] Theme work\n")
        try tree.gitRepo("w42-blog", committed: Date())
        try tree.write("w42-blog/TODO.md", "- [ ] Blog work\n")
        // Two nested repos with the same path name, told apart by where they are.
        for outer in ["a/app", "b/app"] {
            try tree.gitRepo(outer, committed: Date())
            try tree.write("\(outer)/TODO.md", "- [ ] Work\n")
            try tree.gitRepo("\(outer)/lib", committed: Date())
            try tree.write("\(outer)/lib/TODO.md", "- [ ] Lib work\n")
        }
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        let root = snapshot.roots[0].name
        #expect(TaskList.scopes(in: snapshot).map(\.name) == [
            "app (\(root)/a)", "app/lib (\(root)/a/app)", "app (\(root)/b)", "app/lib (\(root)/b/app)",
            "w42", "w42/themes/w42", "w42-blog",
        ])
        await index.stop()
    }

    @Test func aRootListsItsIgnoresAndTheSubmodulesItDoesntIgnoreYet() async throws {
        let tree = try TempTree()
        try tree.gitRepo("", committed: Date())
        try tree.write(".gitmodules", "[submodule \"a\"]\n\tpath = themes/a\n[submodule \"b\"]\n\tpath = themes/b\n")
        try tree.write(".spacecommand.toml", "ignore = [\"themes/b/\", \"old/\"]\n")
        try tree.gitRepo("themes/a", committed: Date())
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        let root = try #require(try await index.snapshot().roots.first)
        #expect(root.ignores == ["themes/b/", "old/"])
        #expect(root.submodules == ["themes/a"])
    }

    @Test func aVaultInsideAProjectStaysPartOfIt() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/docs/.obsidian/app.json": "{}",
            "app/docs/notes.md": "- Document it #todo\n",
        ])
        #expect(snapshot.projects.map(\.ref.path) == ["app"])
        #expect(snapshot.suggestions.isEmpty)
        #expect(rows(TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))) == ["app|notes.md|Document it #todo"])
    }

    @Test func tagsDontLinkToAVault() async throws {
        let (snapshot, _, _) = try await snapshot([
            "notes/.obsidian/app.json": "{}",
            "notes/today.md": "- Plain #todo\n",
            "app/TODO.md": "- [ ] Write #notes up\n",
        ])
        #expect(snapshot.tagLinks["notes"] == .unmatched)
    }

    @Test func aGrantedFolderThatIsAVaultIsAProject() async throws {
        let tree = try TempTree()
        try tree.write(".obsidian/app.json", "{}")
        try tree.write("daily/today.md", "- Water plants #todo\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        #expect(snapshot.projects.map(\.ref) == [RootPath(root: root, path: "")])
        #expect(TaskList.scopes(in: snapshot).map(\.name) == [snapshot.roots[0].name])
    }

    @Test func aClashingTagLeadsWithTheProjectHoldingItsLines() async throws {
        let tree = try TempTree()
        try tree.gitRepo("home/app", committed: Date())
        try tree.gitRepo("work/app", committed: Date())
        try tree.write("work/app/TODO.md", "- [ ] Ship #app\n- [ ] Test #app\n")
        try tree.write("home/notes.md", "- Fix the #app icon #todo\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        #expect(snapshot.tagChoices == ["app"])
        #expect(snapshot.tagCandidates("app") == [RootPath(root: root, path: "work/app"), RootPath(root: root, path: "home/app")])
        #expect(snapshot.tagCandidates("nope").isEmpty)
    }

    @Test func symlinkedFoldersAreWatchedFollowedOrOffered() async throws {
        let tree = try TempTree()
        try tree.gitRepo("projects/app", committed: Date())
        try tree.write("elsewhere/shared/today.md", "- Shared #todo\n")
        try tree.write("elsewhere/other/today.md", "- Other #todo\n")
        let fm = FileManager.default
        try fm.createSymbolicLink(at: tree.url.appending(path: "projects/shared"), withDestinationURL: tree.url.appending(path: "elsewhere/shared"))
        try fm.createSymbolicLink(at: tree.url.appending(path: "projects/other"), withDestinationURL: tree.url.appending(path: "elsewhere/other"))
        try fm.createSymbolicLink(at: tree.url.appending(path: "projects/app-link"), withDestinationURL: tree.url.appending(path: "projects/app"))
        try tree.write("projects/.spacecommand.toml", "follow = [\"shared/\"]\n")
        let index = IndexService(store: try Store(), watching: false)
        let projects = try await index.addRoot(tree.url.appending(path: "projects"))
        func states() async throws -> [String: FolderLink.State] {
            let root = try #require(try await index.snapshot().roots.first { $0.id == projects })
            return Dictionary(uniqueKeysWithValues: root.links.map { ($0.path, $0.state) })
        }
        // Followed, but its target isn't granted yet; never read either way.
        #expect(try await states() == ["app-link": .watched, "other": .notFollowed, "shared": .followedNotGranted])
        #expect(try await index.snapshot().items.map(\.item.displayText).isEmpty)

        let shared = try await index.addRoot(tree.url.appending(path: "elsewhere/shared"))
        #expect(try await states()["shared"] == .followed(shared))
        let snapshot = try await index.snapshot()
        #expect(snapshot.roots.first { $0.id == shared }?.followedFrom?.lastPathComponent == "shared")
        #expect(snapshot.roots.first { $0.id == projects }?.skippedSymlinks == 1)
        #expect(snapshot.items.map(\.item.displayText) == ["Shared #todo"])
    }

    @Test func micrositesAreProjectsOnlyWhenTheSettingSaysSo() async throws {
        let (snapshot, _, _) = try await snapshot(["app/docs/hugo.toml": "title = \"Docs\"\n"])
        #expect(snapshot.projects.map(\.ref.path) == ["app"])
        #expect(snapshot.suggestions.map(\.folder.path) == ["app/docs"])
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/docs/hugo.toml", "title = \"Docs\"\n")
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        try await index.update(settings: IndexSettings(micrositesAreProjects: true))
        let on = try await index.snapshot()
        #expect(on.projects.map(\.ref.path).sorted() == ["app", "app/docs"])
        #expect(on.suggestions.isEmpty)
    }

    @Test func micrositeFixturesStaySitesAndAreListedInHidden() async throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/hugo.toml", "title = \"App\"\n")
        try tree.write("app/themes/fugu/exampleSite/hugo.toml", "title = \"Example\"\n")
        try tree.write("app/themes/fugu/tests/sites/x/hugo.toml", "title = \"X\"\n")
        try tree.write("app/docs/hugo.toml", "title = \"Docs\"\n")
        try tree.write("app/demo/hugo.toml", "title = \"Demo\"\n")
        try tree.write(".spacecommand.toml", "not_sites = [\"demo/\"]\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        try await index.update(settings: IndexSettings(micrositesAreProjects: true))
        let snapshot = try await index.snapshot()
        #expect(snapshot.projects.map(\.ref.path).sorted() == ["app", "app/docs"])
        #expect(snapshot.suggestions.isEmpty)
        #expect(snapshot.hidden.fixtureSites.map(\.path)
            == ["app/demo", "app/themes/fugu/exampleSite", "app/themes/fugu/tests/sites/x"])
        // Each keeps its place on Posts, inside its project.
        #expect(snapshot.sites.filter { $0.nestedIn == RootPath(root: root, path: "app") }.map(\.ref.path)
            == ["app/demo", "app/themes/fugu/exampleSite", "app/themes/fugu/tests/sites/x"])

        // An emptied list makes them projects.
        try await index.update(settings: IndexSettings(micrositesAreProjects: true, notSites: []))
        let none = try await index.snapshot()
        #expect(none.projects.map(\.ref.path).sorted()
            == ["app", "app/docs", "app/themes/fugu/exampleSite", "app/themes/fugu/tests/sites/x"])
        #expect(none.hidden.fixtureSites.map(\.path) == ["app/demo"])
    }

    @Test func stoppingAPromotionReturnsTheFolderToWhatItWas() async throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/exampleSite/hugo.toml", "title = \"Example\"\n")
        try tree.write("app/docs/hugo.toml", "title = \"Docs\"\n")
        try tree.write("books/novel/notes.md", "Notes\n")
        try tree.write(".spacecommand.toml", "promote = [\"books/novel\"]\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        try await index.update(settings: IndexSettings(micrositesAreProjects: true))
        let example = RootPath(root: root, path: "app/exampleSite")

        try await index.setPromoted(example, true)
        var snapshot = try await index.snapshot()
        #expect(snapshot.project(example)?.project.isPromoted == true)
        #expect(snapshot.project(example)?.promotedInConfig == false)
        #expect(snapshot.project(example)?.canStopPromotion == true)
        #expect(snapshot.hidden.fixtureSites.isEmpty)
        // A promotion from the folder's .spacecommand.toml is the file's to take back.
        #expect(snapshot.project(RootPath(root: root, path: "books/novel"))?.promotedInConfig == true)
        #expect(snapshot.project(RootPath(root: root, path: "books/novel"))?.canStopPromotion == false)

        try await index.setPromoted(example, false)
        snapshot = try await index.snapshot()
        #expect(snapshot.project(example) == nil)
        #expect(snapshot.hidden.fixtureSites == [example])

        // With microsites off, a stopped site is a suggestion again.
        try await index.update(settings: IndexSettings())
        let docs = RootPath(root: root, path: "app/docs")
        try await index.setPromoted(docs, true)
        try await index.setPromoted(docs, false)
        #expect(try await index.snapshot().suggestions.map(\.folder).contains(docs))
    }

    @Test func aSiteInANestedProjectIsNamedFromItsFullName() async throws {
        let tree = try TempTree()
        try tree.gitRepo("chef", committed: Date())
        try tree.write("chef/hugo.toml", "title = \"Chef\"\n")
        try tree.gitRepo("chef/themes/fugu", committed: Date())
        try tree.write("chef/themes/fugu/exampleSite/hugo.toml", "title = \"Example\"\n")
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        let names = try await index.snapshot().sites.map(\.name).sorted(by: ProjectInfo.nameOrder)
        // Under chef/themes/fugu, not under a site named fugu elsewhere.
        #expect(names == ["chef", "chef/themes/fugu/exampleSite"])
    }

    @Test func aSetupFileIgnoredOnItsOwnLeavesTheRest() async throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/README.md", "# App\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let app = RootPath(root: root, path: "app")
        func missing() async throws -> [String] {
            try await index.snapshot().health[app]?.signals.flatMap { signal -> [String] in
                if case .missingSetup(let files) = signal { files } else { [] }
            } ?? []
        }
        #expect(try await missing() == ["LICENSE", "CHANGELOG", "CLAUDE"])
        try await index.setSetupFileHidden("LICENSE", for: app, true)
        #expect(try await missing() == ["CHANGELOG", "CLAUDE"])
        for file in ["CHANGELOG", "CLAUDE"] { try await index.setSetupFileHidden(file, for: app, true) }
        #expect(try await missing().isEmpty)
    }

    @Test func whatsPutAwayIsListedToBringBack() async throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("essays/PLAN.md", "## One\n- [ ] Draft\n")
        try tree.write("notes.md", "- Fix the #app icon #todo\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let app = RootPath(root: root, path: "app"), essays = RootPath(root: root, path: "essays")
        #expect(try await index.snapshot().hidden.isEmpty)
        try await index.setSuggestionDismissed(essays, true)
        try await index.setSetupFileHidden("LICENSE", for: app, true)
        try await index.setTagLink("app", to: nil)
        let hidden = try await index.snapshot().hidden
        #expect(hidden.suggestions.map(\.folder) == [essays])
        #expect(hidden.healthChecks.map(\.check) == ["missingSetup:LICENSE"])
        #expect(hidden.unlinkedTags == ["app"])
        try await index.setSuggestionDismissed(essays, false)
        try await index.showHealthCheck("missingSetup:LICENSE", for: app)
        try await index.clearTagLink("app")
        #expect(try await index.snapshot().hidden.isEmpty)
    }

    @Test func aProjectListsItsPlanByPhaseAndItsTaggedLinesApart() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/PLAN.md": "## One\n- [x] Start\n## Two\n- [ ] Build\n- [ ] Test\n## Three\n- [ ] Ship\n",
            "app/TODO.md": "- [ ] Tidy\n",
            "site/notes.md": "- Mention it in the #app docs #todo\n",
        ], touched: ["app/TODO.md": 1, "site/notes.md": 1])
        let list = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        let sections = try #require(list.groups.first?.sections)
        #expect(sections.map(\.title) == ["Plan", "TODO.md", "Tagged #app"])
        let plan = sections[0]
        #expect(plan.phases?.map(\.name) == ["One", "Two", "Three"])
        #expect(plan.currentPhase == 1)
        #expect(plan.rows.map(\.item.displayText) == ["Build", "Test"])
        #expect(plan.folded.map(\.item.displayText) == ["Ship"])
        #expect(sections[2].showsSources)
        // Elsewhere, the plan is a section per phase, as before.
        let all = TaskList.build(snapshot, scope: .all)
        #expect(all.groups.first?.sections.contains { $0.phases != nil } == false)
    }

    /// A project tag on a heading claims its section's tasks for that
    /// project: listed under its heading, with its repo, in the app's
    /// scope, in its group on All tasks, and still in their own repo's.
    @Test func aHeadingsProjectTagClaimsItsSection() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/TODO.md": "- [ ] Tidy\n",
            "site/notes.md": "# Notes\n\n## For the app #app\n\n- Write the docs #todo\n\n### Deeper\n\n- Screenshot #todo\n\n## Mine\n\n- Site work #todo\n",
        ], touched: ["app/TODO.md": 1, "site/notes.md": 1])
        let app = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        // In the app's scope each keeps its heading, with the repo it's in (question 10).
        #expect(rows(app) == ["app|TODO.md|Tidy", "app|For the app · site|Write the docs #todo", "app|Deeper · site|Screenshot #todo"])
        let all = rows(TaskList.build(snapshot, scope: .all))
        #expect(all.filter { $0.hasPrefix("app|") } == ["app|TODO.md|Tidy", "app|For the app|Write the docs #todo", "app|Deeper|Screenshot #todo"])
        let site = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "site")))
        #expect(rows(site) == ["site|For the app|Write the docs #todo", "site|Deeper|Screenshot #todo", "site|Mine|Site work #todo"])
    }

    /// A line tagged on its own still gathers under Tagged, beside a
    /// heading-claimed section, which keeps its heading.
    @Test func ownTagsGatherAndHeadingTagsKeepTheirHeading() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/TODO.md": "- [ ] Tidy\n",
            "site/notes.md": "# Notes\n\n## Footer #app\n\n- Fix the footer #todo\n\n## Mine\n\n- Ship the icon #todo #app\n- Site work #todo\n",
        ])
        let app = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        #expect(rows(app) == ["app|TODO.md|Tidy", "app|Footer · site|Fix the footer #todo", "app|Tagged #app|Ship the icon #todo #app"])
    }

    /// Show's file choices: one kind of well-known file's items, tasks and
    /// ideas alike, without the plan's phases unless it's Plan.
    @Test func showByFile() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/PLAN.md": "## One\n- [ ] Build\n",
            "app/BUGS.md": "- [ ] Crash on save\n- [ ] Maybe a crash log #idea\n",
            "app/docs/issues.md": "- [ ] Slow sync\n",
            "app/TODO.md": "- [ ] Tidy\n",
        ])
        let app = TaskList.Scope.project(RootPath(root: root, path: "app"))
        func rows(_ files: ShowFile) -> [String] {
            TaskList.build(snapshot, scope: app, tasks: true, ideas: true, files: files)
                .groups.flatMap(\.sections).flatMap(\.rows).map(\.item.displayText).sorted()
        }
        #expect(rows(.bugs) == ["Crash on save", "Maybe a crash log #idea", "Slow sync"])
        #expect(rows(.plan) == ["Build"])
        let bugs = TaskList.build(snapshot, scope: app, tasks: true, ideas: true, files: .bugs)
        #expect(bugs.groups.flatMap(\.sections).allSatisfy { $0.phases == nil })
        #expect(TaskList.has(.bugs, in: snapshot, scope: app))
        #expect(!TaskList.has(.tests, in: snapshot, scope: app))
    }

    /// Any phase opens in place, listing its items after the earlier open
    /// phases'; the current one starts open and can be folded.
    @Test func anyPhaseOpensInPlace() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/PLAN.md": "## One\n- [x] Start\n## Two\n- [ ] Build\n## Three\n- [ ] Ship\n- [ ] Tell\n",
        ])
        let app = RootPath(root: root, path: "app"), file = RootPath(root: root, path: "app/PLAN.md")
        func plan(_ states: [String: Bool]) throws -> TaskList.Section {
            try #require(TaskList.build(snapshot, scope: .project(app), phaseStates: [file: states]).groups.first?.sections.first)
        }
        #expect(try plan([:]).openPhases == [1])
        let both = try plan(["Three": true])
        #expect(both.openPhases == [1, 2])
        #expect(both.rows.map(\.item.displayText) == ["Build", "Ship", "Tell"])
        #expect(both.rows.map { both.phase(of: $0) } == [1, 2, 2])
        let folded = try plan(["Two": false, "Three": true])
        #expect(folded.openPhases == [2])
        #expect(folded.rows.map(\.item.displayText) == ["Ship", "Tell"])
        #expect(folded.folded.map(\.item.displayText) == ["Build"])
    }

    /// A finished phase folds, unless one of its items is still shown,
    /// finished within the Squash done items delay.
    @Test func aPhaseThatJustFinishedKeepsItsRow() async throws {
        var (snapshot, root, _) = try await twoProjects([
            "app/PLAN.md": "## One\n- [x] Start\n## Two\n- [x] Sketch\n## Three\n- [ ] Ship\n",
        ])
        let scope = TaskList.Scope.project(RootPath(root: root, path: "app"))
        func plan(_ clear: ClearFinished = .nextDay) throws -> TaskList.Section {
            try #require(TaskList.build(snapshot, scope: scope, clearFinished: clear).groups.first?.sections.first)
        }
        // Done before the app first read them: both long finished.
        #expect(try plan().justFinished.isEmpty)
        let at = try #require(snapshot.items.firstIndex { $0.item.displayText == "Sketch" })
        snapshot.items[at].doneSince = Date().addingTimeInterval(-400)
        snapshot.items[at].doneBeforeFirstRead = false
        #expect(try plan().justFinished == [1])
        #expect(try plan(.fiveMinutes).justFinished.isEmpty)
    }

    @Test func mentionsAreGatheredFromTheTasks() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "- [ ] Ask @sarah about the oven\n- [x] Sent to @Sarah\n- [ ] Waiting on @kim\n",
            "notes.md": "- Pair with @kim and @sarah #todo\n- Mail bruce@example.com #todo\n",
        ])
        #expect(snapshot.mentions == [
            Mention(handle: "sarah", open: 2, total: 3),
            Mention(handle: "kim", open: 2, total: 2),
        ])
    }

    @Test func noGroupLeadsWithoutAFocusOnTheCard() async throws {
        let (snapshot, _, _) = try await twoProjects([
            "app/TODO.md": "- [ ] App work\n",
            "site/TODO.md": "- [ ] Site work\n",
        ])
        #expect(TaskList.build(snapshot, scope: .all).groups.map(\.title) == ["app", "site"])
    }

    @Test func squashedItemsRollOffAtOnce() async throws {
        var (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "- [x] Just now\n- [x] This morning\n- [ ] Open\n",
            "notes.md": "### Errands #todo\n- [x] Bank\n",
        ])
        for at in snapshot.items.indices where snapshot.items[at].item.isDone {
            snapshot.items[at].doneSince = Date()
            snapshot.items[at].doneBeforeFirstRead = false
        }
        let just = try #require(snapshot.items.first { $0.item.displayText == "Just now" })
        let before = TaskList.build(snapshot, scope: .all, keep: [TaskList.Key(just)])
        #expect(before.finished.map(\.item.displayText) == ["Just now", "This morning", "Bank"])
        #expect(before.groups.first?.finished.count == 2)
        for at in snapshot.items.indices where snapshot.items[at].item.isDone {
            snapshot.items[at].squashed = true
        }
        // Even one finished in this view goes, and the tagged section with it.
        let after = TaskList.build(snapshot, scope: .all, keep: [TaskList.Key(just)])
        #expect(rows(after) == ["app|TODO.md|Open"])
        #expect(after.finished.isEmpty)
    }

    @Test func aFocusTaggedForAnotherProjectIsThatProjectsFocus() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/TODO.md": "- [ ] For the site #focus #site\n- [ ] App work\n",
            "site/TODO.md": "- [ ] Site work\n",
        ])
        let app = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        #expect(app.focus == nil)
        let site = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "site")))
        #expect(site.focus?.item.displayText == "For the site #focus #site")
        let all = TaskList.build(snapshot, scope: .all)
        #expect(all.focusGroup == "\(root)/site")
    }

    @Test func aFocusSetTodayLeadsItsGroupsCardAheadOfPriority() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/TODO.md": "- [ ] Older urgent #focus #p0\n- [ ] Just set #focus\n",
        ])
        let new = try #require(snapshot.items.first { $0.item.displayText == "Just set #focus" })
        let scope = TaskList.Scope.project(RootPath(root: root, path: "app"))
        #expect(TaskList.build(snapshot, scope: scope).focus?.item.displayText == "Older urgent #focus #p0")
        let list = TaskList.build(snapshot, scope: scope, setToday: [TaskList.Key(new)])
        #expect(list.focus?.item.displayText == "Just set #focus")
        #expect(rows(list) == ["app|TODO.md|Older urgent #focus #p0", "app|TODO.md|Just set #focus"])
    }

    @Test func aFocusSetTodayLeadsYesterdays() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/TODO.md": "- [ ] App focus #focus #p0\n",
            "site/TODO.md": "- [ ] Site focus #focus\n",
        ])
        let app = try #require(snapshot.items.first { $0.item.displayText == "App focus #focus #p0" })
        let site = try #require(snapshot.items.first { $0.item.displayText == "Site focus #focus" })
        let list = TaskList.build(snapshot, scope: .today, setToday: [TaskList.Key(site)], carried: TaskList.Key(app))
        #expect(list.focus?.item.displayText == "Site focus #focus")
        #expect(list.focusGroup == "\(root)/site")
    }

    func offer(_ snapshot: IndexSnapshot, scope: TaskList.Scope, after done: String,
               notNow: Set<TaskList.Key> = []) throws -> TaskList {
        let finished = try #require(snapshot.items.first { $0.item.displayText == done })
        return TaskList.build(snapshot, scope: scope, keep: [TaskList.Key(finished)], finished: finished, notNow: notNow)
    }

    @Test func aFinishedFocusOffersAnotherInItsGroupFirst() async throws {
        let (snapshot, _, _) = try await twoProjects([
            "app/TODO.md": "- [x] Done #focus\n- [ ] Next in line\n- [ ] Also focus #focus\n",
            "site/TODO.md": "- [ ] Site focus #focus #p0\n",
        ])
        let list = try offer(snapshot, scope: .today, after: "Done #focus")
        #expect(list.offer?.candidate?.item.displayText == "Also focus #focus")
        #expect(list.offer?.group == list.groups.first?.id)
        #expect(list.focus == nil)
    }

    @Test func thenTheNextRankedFocusElsewhereInTodayAndAll() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/TODO.md": "- [x] Done #focus\n- [ ] Next in line\n",
            "site/TODO.md": "- [ ] Site focus #focus\n",
        ])
        #expect(try offer(snapshot, scope: .all, after: "Done #focus").offer?.candidate?.item.displayText == "Site focus #focus")
        let app = try offer(snapshot, scope: .project(RootPath(root: root, path: "app")), after: "Done #focus")
        #expect(app.offer?.candidate?.item.displayText == "Next in line")
        // The candidate stays in its list while it's offered.
        #expect(rows(app) == ["app|TODO.md|Done #focus", "app|TODO.md|Next in line"])
    }

    @Test func aFocusRowOffersItsOwnGroupsNextNotTheCards() async throws {
        let (snapshot, _, _) = try await twoProjects([
            "app/TODO.md": "- [x] Done #focus\n- [ ] Next in line\n",
            "site/TODO.md": "- [ ] Site focus #focus\n",
        ])
        let finished = try #require(snapshot.items.first { $0.item.displayText == "Done #focus" })
        let list = TaskList.build(snapshot, scope: .all, keep: [TaskList.Key(finished)], finished: finished, fromRow: true)
        #expect(list.offer?.candidate?.item.displayText == "Next in line")
    }

    @Test func thenTheNextOpenItemOnDownTheFile() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "- [ ] Before\n## Now\n- [x] Done #focus\n- [x] Finished already\n- [ ] Later #snooze\n## Next\n- [ ] Next in line\n",
        ])
        let list = try offer(snapshot, scope: .all, after: "Done #focus")
        #expect(list.offer?.candidate?.item.displayText == "Next in line")
        #expect(rows(list) == ["app|TODO.md|Before", "app|Now|Done #focus", "app|Next|Next in line"])
    }

    @Test func thenFromTheTopWhenItWasTheLast() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "- [x] Finished already\n- [ ] First open\n- [ ] Second open\n- [x] Done #focus\n",
        ])
        #expect(try offer(snapshot, scope: .all, after: "Done #focus").offer?.candidate?.item.displayText == "First open")
    }

    @Test func noOfferWithoutACandidateOrBeforeItReadsAsDone() async throws {
        let (snapshot, _, _) = try await snapshot(["app/TODO.md": "- [x] Before\n- [x] Done #focus\n- [ ] Open focus #focus\n"])
        let open = try #require(snapshot.items.first { $0.item.displayText == "Open focus #focus" })
        #expect(try offer(snapshot, scope: .all, after: "Done #focus").offer?.candidate == open)
        // Turned down, and nothing else open: no offer, and no focus.
        let none = try offer(snapshot, scope: .all, after: "Done #focus", notNow: [TaskList.Key(open)])
        #expect(none.offer == nil)
        #expect(none.focus == nil)
        // Undone (⌘Z): open again, so it's the card, not an offer.
        let undone = TaskList.build(snapshot, scope: .all, finished: open)
        #expect(undone.offer == nil)
        #expect(undone.focus == open)
    }

    @Test func scopeNamesTwoShareAreToldApart() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "- [ ] In the app\n",
            "notes/app/.obsidian/app.json": "{}",
            "notes/app/today.md": "- Vault work #todo\n",
            "work/app/.obsidian/app.json": "{}",
            "work/app/today.md": "- Other vault #todo\n",
        ])
        let root = snapshot.roots[0].name
        let names = TaskList.scopes(in: snapshot).map(\.name)
        #expect(names == ["app", "app (\(root)/notes)", "app (\(root)/work)"])
        #expect(Set(names).count == names.count)
    }

    // MARK: Search

    @Test func searchReachesPastRollOffSnoozeAndTodaysWindow() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "## Scanner\n- [ ] Persist IDs #p0\n- [x] Old persistence work\n- [ ] Persist later #snooze\n- [ ] Unrelated\n",
            "app/notes.md": "- Persistence idea #idea\n",
        ])
        let search = SearchQuery("persist")
        // Done before the app first read it, so it has rolled off; snoozed; and Today
        // would leave out a file not changed in two days. Search finds them all.
        #expect(rows(TaskList.build(snapshot, scope: .all, search: search)) == [
            "app|Scanner|Persist IDs #p0", "app|Scanner|Old persistence work", "app|Scanner|Persist later #snooze",
        ])
        #expect(rows(TaskList.build(snapshot, scope: .today, search: search, now: Date().addingTimeInterval(9 * 86_400))).count == 3)
        // The filters still apply.
        #expect(rows(TaskList.build(snapshot, scope: .all, tasks: false, ideas: true, search: search)) == [
            "app|notes.md|Persistence idea #idea",
        ])
        #expect(TaskList.build(snapshot, scope: .all, search: SearchQuery("nothing-like-it")).groups.isEmpty)
    }

    @Test func searchMatchesTagsHandlesHeadingsAndFileNamesWithEveryWord() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "## Scanner\n- [ ] Persist IDs #p0\n- [ ] Ask @dana about **FSEvents**\n",
            "app/notes.md": "- Ship it #todo\n- Café menu #todo #api\n",
        ])
        func found(_ text: String) -> [String] { rows(TaskList.build(snapshot, scope: .all, search: SearchQuery(text))) }
        #expect(found("#p0") == ["app|Scanner|Persist IDs #p0"])
        #expect(found("@dana") == ["app|Scanner|Ask @dana about **FSEvents**"])
        // Markdown as shown: "about FSEvents" reads across the bold markers.
        #expect(found("about fsevents").count == 1)
        // A heading or a file name brings in all it holds.
        #expect(found("scanner").count == 2)
        #expect(found("notes.md").count == 2)
        // Accents and case are ignored, and every word must match.
        #expect(found("CAFE api") == ["app|notes.md|Café menu #todo #api"])
        #expect(found("cafe scanner").isEmpty)
        // The tags a row never shows aren't read, though TODO.md's name is.
        #expect(found("todo").allSatisfy { $0.contains("|Scanner|") })
    }

    @Test func typingOnAndTakingBackFindTheSameAsAFreshSearch() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/TODO.md": "## Scanner\n- [ ] Search the index #p0\n- [ ] Seal the jar\n- [ ] Sea salt\n",
            "app/notes.md": "- Season it #todo\n- Second pass #idea\n",
        ])
        func found(_ text: String, in snapshot: IndexSnapshot) -> [String] {
            rows(TaskList.build(snapshot, scope: .all, ideas: true, search: SearchQuery(text)))
        }
        let queries = ["s", "se", "sea", "sear", "search", "sear", "sea", "se", "s", "se a", "sea x", "scanner se"]
        var fresh: [String: [String]] = [:]
        for query in queries {
            // A new snapshot each time has nothing remembered.
            var copy = snapshot
            copy.items = snapshot.items
            fresh[query] = found(query, in: copy)
        }
        for query in queries { #expect(found(query, in: snapshot) == fresh[query], "\(query)") }
        #expect(fresh["sea"]?.count == 4)
        #expect(fresh["search"] == ["app|Scanner|Search the index #p0"])
    }

    @Test func searchListsPlanMatchesUnderTheirPhase() async throws {
        let (snapshot, _, _) = try await snapshot([
            "app/PLAN.md": "# Plan\n## Phase 1: Start\n- [x] Begin search\n## Phase 2: Next\n- [ ] Search tasks\n## Phase 3: Later\n- [ ] Search posts\n",
        ])
        let ref = try #require(snapshot.projects.first?.ref)
        let list = TaskList.build(snapshot, scope: .project(ref), search: SearchQuery("search"))
        let sections = list.groups.flatMap(\.sections)
        #expect(sections.allSatisfy { $0.phases == nil })
        #expect(sections.flatMap(\.rows).count == 3)
    }

    // MARK: The focus queue

    @Test func placementsOrderTheQueueAndAMissingOneGoesToTheFront() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/TODO.md": "- [ ] A #focus #p1\n- [ ] B #focus\n- [ ] C #focus\n- [ ] D #focus\n",
        ], touched: [:])
        let app = TaskList.Scope.project(RootPath(root: root, path: "app"))
        let items = snapshot.items.filter { $0.item.isFocus }
        func key(_ text: String) -> TaskList.Key { TaskList.Key(items.first { $0.item.displayText.hasPrefix(text) }!) }
        var prompts = FocusPrompts()
        // Focus Next: B, then C, each right behind A, the card.
        prompts.place(key("B"), behind: key("A"), on: "2026-10-18")
        prompts.place(key("C"), behind: key("A"), on: "2026-10-18")
        func order(_ prompts: FocusPrompts, without gone: Set<String> = []) -> [String] {
            TaskList.queue(items.filter { !gone.contains(String($0.item.displayText.prefix(1))) },
                           placements: prompts.queue, in: snapshot).map { String($0.item.displayText.prefix(1)) }
        }
        #expect(order(prompts) == ["A", "C", "B", "D"])
        #expect(TaskList.build(snapshot, scope: app, queue: prompts.queue).focus?.item.displayText.hasPrefix("A") == true)
        // A finished: its queue keeps its order.
        #expect(order(prompts, without: ["A"]) == ["C", "B", "D"])
        // Focus Now on D: in front, the old card right behind.
        prompts.place(key("D"), behind: nil, on: "2026-10-18")
        prompts.place(key("A"), behind: key("D"), on: "2026-10-18")
        #expect(order(prompts) == ["D", "A", "C", "B"])
        #expect(TaskList.build(snapshot, scope: app, queue: prompts.queue).queued == 4)
    }

    /// Skip sends an item to the back for the day, behind those skipped
    /// before it; the count keeps them; tomorrow the usual order is back.
    @Test func skippedItemsGoToTheBackInTheOrderSkipped() async throws {
        let (snapshot, root, _) = try await twoProjects([
            "app/TODO.md": "- [ ] A #focus #p1\n- [ ] B #focus #p2\n- [ ] C #focus #p3\n",
        ], touched: [:])
        let app = TaskList.Scope.project(RootPath(root: root, path: "app"))
        let items = snapshot.items.filter { $0.item.isFocus }
        func key(_ text: String) -> TaskList.Key { TaskList.Key(items.first { $0.item.displayText.hasPrefix(text) }!) }
        func order(_ list: TaskList) -> [String] { list.queue.map { String($0.item.displayText.prefix(1)) } }
        var prompts = FocusPrompts()
        #expect(order(TaskList.build(snapshot, scope: app)) == ["A", "B", "C"])
        prompts.skip(key("A"), on: "2026-10-26")
        var list = TaskList.build(snapshot, scope: app, skipped: prompts.skipped(on: "2026-10-26"))
        #expect(order(list) == ["B", "C", "A"])
        #expect(list.focus.map(TaskList.Key.init) == key("B"))
        #expect(list.queued == 3 && list.skipped == [key("A")])
        // Every item skipped: they come round in the order they were.
        prompts.skip(key("C"), on: "2026-10-26")
        prompts.skip(key("B"), on: "2026-10-26")
        list = TaskList.build(snapshot, scope: app, skipped: prompts.skipped(on: "2026-10-26"))
        #expect(order(list) == ["A", "C", "B"])
        // Focus Now on a skipped one brings it back.
        prompts.unskip(key("B"))
        #expect(order(TaskList.build(snapshot, scope: app, skipped: prompts.skipped(on: "2026-10-26"))) == ["B", "A", "C"])
        // Tomorrow, the usual order.
        #expect(prompts.skipped(on: "2026-10-27").isEmpty)
        _ = prompts.saw(Set(items.map(TaskList.Key.init)), on: "2026-10-27")
        #expect(prompts.skipped(on: "2026-10-26").isEmpty)
    }

    /// Today's queue: each group's queue in turn, by how their cards rank,
    /// and a group whose card was skipped goes after the rest.
    @Test func todaysQueueRunsGroupByGroupAndSkipsGoLast() async throws {
        let (snapshot, _, _) = try await twoProjects([
            "app/TODO.md": "- [ ] A1 #focus #p1\n- [ ] A2 #focus #p3\n",
            "site/TODO.md": "- [ ] S1 #focus #p2\n",
        ], touched: [:])
        let items = snapshot.items.filter { $0.item.isFocus }
        func key(_ text: String) -> TaskList.Key { TaskList.Key(items.first { $0.item.displayText.hasPrefix(text) }!) }
        func order(_ list: TaskList) -> [String] { list.queue.map { String($0.item.displayText.prefix(2)) } }
        #expect(order(TaskList.build(snapshot, scope: .all)) == ["A1", "A2", "S1"])
        let list = TaskList.build(snapshot, scope: .all, skipped: [key("A1")])
        #expect(order(list) == ["S1", "A2", "A1"])
        #expect(list.focus.map(TaskList.Key.init) == key("S1"))
    }

    @Test func aProjectsNextTasksRankByPriorityAndLeaveOutTheFocus() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/TODO.md": """
            - [ ] First
            - [ ] Second
            - [ ] Urgent #p0
            - [ ] Third
            - [ ] Fourth
            - [ ] Fifth
            - [ ] The focus #focus
            - [ ] Set aside #snooze
            - [x] Finished
            - Someday #idea
            """,
            "app/TESTING.md": "- [ ] T1. A hand test\n",
        ])
        let list = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        let next = list.nextTasks()
        #expect(next.rows.map(\.item.item.anchor.text) == ["Urgent", "First", "Second", "Third", "Fourth"])
        // Fifth and the focus are counted, though neither is listed.
        #expect(next.open == 7)
    }

    @Test func aProjectsNextTasksKeepAJustTickedRowWithoutUsingTheCount() async throws {
        let (snapshot, root, _) = try await snapshot(["app/TODO.md": "- [x] Ticked\n- [ ] One\n- [ ] Two\n- [ ] Three\n"])
        let key = TaskList.Key(try #require(snapshot.items.first { $0.item.isDone }))
        let list = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")), keep: [key])
        #expect(list.nextTasks(limit: 2).rows.map(\.item.item.anchor.text) == ["One", "Two"])
        #expect(list.nextTasks(limit: 2, keep: [key]).rows.map(\.item.item.anchor.text) == ["Ticked", "One", "Two"])
    }

    @Test func aProjectsNextTasksComeFromOtherPhasesOnceTheCurrentOneIsShort() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/PLAN.md": "# Plan\n\n## One\n\n- [x] Done\n- [ ] Now\n\n## Two\n\n- [ ] Later\n",
        ])
        let list = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        let next = list.nextTasks()
        #expect(next.rows.map(\.item.item.anchor.text) == ["Now", "Later"])
        #expect(next.open == 2)
    }

    @Test func aProjectWithNothingOpenHasNoNextTasks() async throws {
        let (snapshot, root, _) = try await snapshot(["app/TODO.md": "- [x] Done\n- [ ] Only the focus #focus\n"])
        let list = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        #expect(list.nextTasks().rows.isEmpty)
    }
    @Test func aProjectsNextListHoldsOnlyItsNextRowsInOrder() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/PLAN.md": "# Plan\n\n## One\n\n- [ ] Now\n\n## Two\n\n- [ ] Later\n",
            "app/TODO.md": "- [ ] Urgent #p0\n- [ ] Plain\n",
        ])
        let list = TaskList.build(snapshot, scope: .project(RootPath(root: root, path: "app")))
        let next = list.narrowedToNext(limit: 2)
        #expect(next.list.groups.flatMap { $0.sections.flatMap(\.rows) }.map(\.item.anchor.text) == ["Urgent", "Now"])
        #expect(next.list.groups.allSatisfy { $0.sections.count == 1 && $0.sections[0].phases == nil && $0.sections[0].folded.isEmpty })
        #expect(next.open == 4)
    }
}
