import Testing
@testable import SpaceCommandCore

@Suite struct TaskFileTests {
    @Test func wellKnownNamesPickTheirShape() {
        #expect(DocumentParser.parse("", path: "app/PLAN.md").shape == .plan)
        #expect(DocumentParser.parse("- [ ] a", path: "app/todo.md").shape == .checkboxList)
        #expect(DocumentParser.parse("### a", path: "BUGS.md").shape == .headerReport)
        #expect(DocumentParser.parse("- [ ] a", path: "BUGS.md").shape == .checkboxList)
        #expect(DocumentParser.parse("- [ ] a", path: "notes/README.md").shape == .taggedLines)
    }

    @Test func filenameGivesTheDefaultKind() {
        #expect(parse("- [ ] Crash on save\n", path: "BUGS.md")[0].kind == .bug)
        #expect(parse("- [ ] Crash on save\n", path: "ISSUES.md")[0].kind == .bug)
        #expect(parse("- [ ] Ship it\n", path: "TODOS.md")[0].kind == .todo)
        #expect(parse("- Add YAML export\n", path: "IDEAS.md")[0].kind == .idea)
        #expect(parse("- [ ] Plugin system #idea\n", path: "BUGS.md")[0].kind == .idea)
    }

    /// TESTING.md is a well-known task file: its boxes count without a tag,
    /// and a tagged `###` over them is a section label, so nothing counts twice.
    @Test func testingFileIsATaskFile() {
        let text = doc("# Testing", "", "### Hand tests #todo", "", "- [ ] T1. Focus queue", "    1. Open Today.",
                       "- [x] T2. Dragging", "")
        let parsed = DocumentParser.parse(text, path: "TESTING.md")
        #expect(parsed.shape == .checkboxList)
        #expect(parsed.items.map { "\($0.kind.rawValue) \($0.status.rawValue) \($0.summary)" } == [
            "todo open T1. Focus queue",
            "todo done T2. Dragging",
        ])
        #expect(DocumentParser.parse("- [ ] a", path: "app/tests.md").shape == .checkboxList)
    }

    /// A test file of headings with no boxes and no T-numbers is a guide,
    /// such as thwarter's cargo commands under `## Unit testing with Cargo`:
    /// it counts no tests. T-numbered headings, boxes, and the same headings
    /// in another file still read as before (T255).
    @Test func aTestingGuideCountsNoTests() {
        let guide = doc("# Testing Guide", "", "Run these.", "", "## Unit testing with Cargo", "",
                        "```bash", "cargo test", "```", "", "## Console transcripts", "", "Prose.", "",
                        "### What a broken world looks like", "", "More prose.", "", "## CI", "")
        #expect(DocumentParser.parse(guide, path: "TESTING.md").items.isEmpty)
        #expect(DocumentParser.parse(guide, path: "app/TESTS.md").items.isEmpty)
        #expect(DocumentParser.parse(guide, path: "BUGS.md").items.count == 3)

        let numbered = doc("# Testing", "", "## T1. Focus queue", "", "### Steps", "", "1. Open Today.", "",
                           "## T2. Dragging", "", "1. Drag it.", "")
        #expect(DocumentParser.parse(numbered, path: "TESTING.md").items.count == 2)
        // TESTING-STEPS.md's `### T183.` steps aren't a test file at all.
        #expect(!WellKnownFile.tests.matches("TESTING-STEPS.md"))

        let mixed = doc("# Testing", "", "## Setup", "", "Prose.", "", "### Open", "", "- [ ] Login works", "")
        #expect(DocumentParser.parse(mixed, path: "TESTING.md").items.map(\.summary) == ["Login works"])
    }

    /// Settings › Tasks › Task files: a well-known file turned off reads as
    /// tagged lines, aliases with it; TEST.md is a test file.
    @Test func wellKnownFilesTurnedOff() {
        #expect(DocumentParser.parse("- [ ] a", path: "TEST.md").shape == .checkboxList)
        #expect(DocumentParser.parse("- [ ] a", path: "ISSUES.md", off: [.bugs]).shape == .taggedLines)
        #expect(DocumentParser.parse("- [ ] a", path: "app/PLAN.md", off: [.bugs]).shape == .plan)
        #expect(parse("- [ ] Untagged\n- [ ] Tagged #todo\n", path: "TODOS.md").count == 2)
        #expect(DocumentParser.parse("- [ ] Untagged\n- [ ] Tagged #todo\n", path: "TODOS.md", off: [.todo]).items.map(\.summary)
            == ["Tagged #todo"])
        // A folder's own format still wins.
        let custom = TaskFormat(glob: Glob("TODO.md"), reader: .shape(.checkboxList))
        #expect(DocumentParser.parse("- [ ] a", path: "TODO.md", formats: [custom], off: [.todo]).shape == .checkboxList)
    }

    @Test func checkboxList() throws {
        let items = parse(try Fixture.text("TODO-flat.md"), path: "app/TODO.md")
        #expect(items.map(\.summary) == [
            "✓ Add error handling for malformed files",
            "✓ Implement recursive directory scanning",
            "Add caching mechanism for git operations",
            "Implement plugin system for custom technology detectors #idea",
            "Support YAML export",
            "Support JSON export",
        ])
        #expect(items.map(\.status) == [.done, .done, .open, .open, .open, .done])
        #expect(items.map(\.kind) == [.todo, .todo, .todo, .idea, .todo, .todo])
        #expect(items.map(\.form) == [.plainBullet, .plainBullet, .plainBullet, .plainBullet, .checkbox, .checkbox])
        #expect(items[2].section == "Future Enhancements")
    }

    @Test func headerReport() throws {
        let items = parse(try Fixture.text("BUGS-report.md"), path: "app/BUGS.md")
        #expect(items.map(\.summary) == [
            "Tag cloud shows pills with zero matching TODOs",
            "Should image files be scanned at all?",
            "Table width miscalculates on narrow terminals",
        ])
        #expect(items.map(\.status) == [.open, .open, .done])
        #expect(items.map(\.kind) == [.bug, .idea, .bug])
        #expect(items.map(\.form) == [.headerNested, .headerNested, .headerNested])
        #expect(items[0].priority == .p1)
        #expect(items[0].block == 4..<15)
        #expect(items[2].section == "Fixed")
    }

    @Test func headerReportWithStatusInItemHeadings() throws {
        let items = parse(try Fixture.text("ISSUES-standalone.md"), path: "ISSUES.md")
        #expect(items.count == 2)
        #expect(items.map(\.form) == [.headerStandalone, .headerStandalone])
        #expect(items.map(\.status) == [.open, .done])
    }

    @Test func headingsOverAListArentAReport() {
        // Found in the snapshot diff: an IDEAS.md with checkboxes under a ###
        // was read as one big header-report item.
        let text = doc("## Food memory ideas", "", "Intro.", "", "### History essays #ideas", "", "- [ ] Minestrone", "- [ ] Burgers")
        let parsed = DocumentParser.parse(text, path: "IDEAS.md")
        #expect(parsed.shape == .checkboxList)
        #expect(parsed.items.map(\.summary) == ["Minestrone", "Burgers"])
        #expect(parsed.items.allSatisfy { $0.kind == .idea })
    }

    @Test func groupedOpenListIsntAReport() throws {
        // This repo's BUGS.md, once its ## Open grouped checkboxes under ###s,
        // read as a report: each group one bug, so ticking "Search" moved the
        // whole group, its open box with it, to the end of ## Fixed.
        let text = doc("# Bugs", "", "## Open", "", "### Search #focus", "", "- [ ] Search is slow", "",
                       "### To fix", "", "- [ ] Zoomed reads as full screen", "", "## Fixed", "", "- 2026-10-26: pencil too dark")
        let parsed = DocumentParser.parse(text, path: "BUGS.md")
        #expect(parsed.shape == .checkboxList)
        #expect(parsed.items.map(\.summary) == ["Search is slow", "Zoomed reads as full screen", "2026-10-26: pencil too dark"])
        #expect(parsed.items.map(\.status) == [.open, .open, .done])
        #expect(try mutated(.complete, "Search", in: text, path: "BUGS.md")
            == text.replacingOccurrences(of: "- [ ] Search is slow", with: "- [x] Search is slow"))
        #expect(SectionFocus.adding(to: text.replacingOccurrences(of: " #focus", with: ""), heading: "Search", near: 4) == text)
    }

    @Test func thisReposBugsFileHasNoItems() {
        let text = doc("# Bugs", "", "Working log.", "", "## Open", "", "_None._", "", "## Fixed", "", "_None yet._")
        #expect(parse(text, path: "BUGS.md").isEmpty)
    }

    @Test func plan() throws {
        let parsed = DocumentParser.parse(try Fixture.text("PLAN.md"), path: "PLAN.md")
        let plan = try #require(parsed.plan)
        #expect(plan.phases.map(\.name) == ["Phase 1 · Design", "Phase 2 · Platform spikes", "Phase 3 · Core"])
        #expect(plan.phases.map(\.done) == [1, 2, 1])
        #expect(plan.phases.map(\.total) == [1, 2, 4])
        #expect(plan.currentPhase?.name == "Phase 3 · Core")
        #expect(plan.done == 4)
        #expect(plan.total == 7)
        #expect(parsed.items.count == 7)
        #expect(parsed.items.last?.section == "Phase 3 · Core")
        #expect(parsed.items.first { $0.priority == .p1 }?.summary == "Tag extraction with code-block safety #p1")
    }

    @Test func planWithThirdLevelPhases() throws {
        let plan = try #require(DocumentParser.parse(doc("# Plan", "### Alpha", "- [x] one", "### Beta", "- [ ] two"),
                                                     path: "PLAN.md").plan)
        #expect(plan.phases.map(\.name) == ["Alpha", "Beta"])
        #expect(plan.currentPhase?.name == "Beta")
    }

    @Test func planWithNoCheckboxes() throws {
        let plan = try #require(DocumentParser.parse(doc("## Status", "Prototype built.", "## Next", "- Deploy"),
                                                     path: "PLAN.md").plan)
        #expect(plan.phases.isEmpty)
        #expect(plan.currentPhase == nil)
    }
}

@Suite struct FrontMatterTests {
    @Test func yaml() throws {
        let frontMatter = try #require(FrontMatter(MarkdownDocument(try Fixture.text("post.md"))))
        #expect(frontMatter.format == .yaml)
        #expect(frontMatter.string("title") == "Notes on plain text")
        #expect(frontMatter.bool("draft") == true)
        #expect(frontMatter.day("date") == .init(year: 2026, month: 9, day: 4))
        #expect(frontMatter.list("tags") == ["writing", "tools"])
        #expect(frontMatter.string("summary") == "A short one.")
    }

    @Test func toml() throws {
        let frontMatter = try #require(FrontMatter(MarkdownDocument(doc(
            "+++", #"title = "Hello""#, "draft = false", "tags = ['a', \"b\"]", "reviewed = 2026-01-05", "+++"))))
        #expect(frontMatter.format == .toml)
        #expect(frontMatter.string("title") == "Hello")
        #expect(frontMatter.bool("draft") == false)
        #expect(frontMatter.list("tags") == ["a", "b"])
        #expect(frontMatter.day("reviewed") == .init(year: 2026, month: 1, day: 5))
    }

    @Test func bodyTagsArentItems() throws {
        #expect(parse(try Fixture.text("post.md")).isEmpty)
    }
}
