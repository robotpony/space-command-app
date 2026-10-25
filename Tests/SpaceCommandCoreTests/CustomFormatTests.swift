import Testing
@testable import SpaceCommandCore

@Suite struct GlobTests {
    @Test(arguments: [
        ("**/BUGS.md", "BUGS.md", true),
        ("**/BUGS.md", "app/docs/BUGS.md", true),
        ("BUGS.md", "app/BUGS.md", true),
        ("notes/*.txt", "notes/a.txt", true),
        ("notes/*.txt", "notes/deep/a.txt", false),
        ("notes/**/*.txt", "notes/deep/er/a.txt", true),
        ("notes/**/*.txt", "notes/a.txt", true),
        ("*.md", "a/b/c.md", true),
        ("/top.md", "top.md", true),
        ("log/202?-*.md", "log/2026-10.md", true),
        ("log/202?-*.md", "log/2026/10.md", false),
        ("PLAN.md", "PLAN.md.bak", false),
    ])
    func matches(_ glob: String, _ path: String, _ expected: Bool) {
        #expect(Glob(glob).matches(path) == expected)
    }
}

/// A well-known file is found by its name in any folder, ignoring case.
@Suite struct WellKnownFileTests {
    @Test(arguments: [
        ("TESTING.md", true), ("app/docs/testing.MD", true), ("Tests.md", true), ("app/TESTING.md.bak", false),
        ("app/MYTESTING.md", false), ("TESTING.md/notes.md", false), ("app/TESTIN@.md", false), ("app/TÉSTING.md", false),
    ])
    func testsAreFoundByName(path: String, found: Bool) {
        #expect(WellKnownFile.tests.matches(path) == found)
    }
}

@Suite struct CustomFormatTests {
    @Test func customFormatsComeFirst() {
        let format = TaskFormat(glob: Glob("**/PLAN.md"), reader: .shape(.taggedLines))
        #expect(DocumentParser.parse("", path: "PLAN.md", formats: [format]).shape == .taggedLines)
    }

    @Test func customShapeIsTakenAsWritten() {
        let format = TaskFormat(glob: Glob("tasks.md"), reader: .shape(.checkboxList))
        #expect(DocumentParser.parse("### Not a report", path: "tasks.md", formats: [format]).shape == .checkboxList)
    }

    @Test func pattern() throws {
        let pattern = try LinePattern(#"^\s*\[(?<done> |x)\] (?<text>.+?)(?: !(?<priority>\d))?$"#)
        let format = TaskFormat(glob: Glob("notes/*.txt"), reader: .pattern(pattern))
        let text = doc("[ ] buy milk !1", "[x] call mum", "plain line", "```", "[ ] fenced", "```", "[ ] write #idea")
        let items = parse(text, path: "notes/list.txt", formats: [format])
        #expect(items.map(\.lineNumber) == [1, 2, 7])
        #expect(items.map(\.status) == [.open, .done, .open])
        #expect(items[0].priority == .p1)
        #expect(items[2].kind == .idea)
        #expect(items.allSatisfy { $0.form == .pattern })
    }

    @Test func patternNeedsATextGroup() {
        #expect(throws: LinePattern.Problem.missingTextGroup) { try LinePattern(#"^\[(?<done>.)\]"#) }
        #expect(throws: LinePattern.Problem.self) { try LinePattern("(unclosed") }
    }

    @Test func rootConfig() throws {
        let config = RootConfig(toml: #"""
        # Space Command settings for this folder
        ignore = [
          "archive",   # old stuff
          'vendor',
        ]
        promote = ["books/novel"]
        not_sites = ["demo/"]

        [[tasks]]
        glob  = "**/BUGS.md"
        shape = "header-report"

        [[tasks]]
        glob    = "notes/*.txt"
        pattern = '^\s*\[(?<done> |x)\] (?<text>.+)$'
        kind    = "idea"

        [[tasks]]
        glob  = "x.md"
        shape = "lists"

        [[tasks]]
        shape = "plan"

        [[tasks]]
        glob    = "y.txt"
        pattern = '^(?<done>.)'
        """#)
        #expect(config.ignore == ["archive", "vendor"])
        #expect(config.promote == ["books/novel"])
        #expect(config.notSites == ["demo/"])
        #expect(config.tasks.count == 2)
        #expect(config.tasks[1].kind == .idea)
        #expect(config.tasks[1].glob.pattern == "notes/*.txt")
        #expect(config.problems == [
            #"tasks #3: unknown shape "lists""#,
            "tasks #4: needs a glob",
            "tasks #5: the pattern needs a (?<text>...) group",
        ])
        let items = parse("[x] done thing\n", path: "notes/a.txt", formats: config.tasks)
        #expect(items.first?.isDone == true)
    }
}
