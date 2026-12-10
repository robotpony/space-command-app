import Foundation
import Testing
@testable import SpaceCommandCore

/// New Round (docs/design/mocks/test-rounds.html).
@Suite struct TestRoundTests {
    private let tests = doc(
        "# Hand tests",
        "",
        "After any test that writes, run git status.",
        "",
        "- [x] T1. Focus queue (0.65.0). Run /debug.",
        "    1. Do a thing.",
        "    Result: Works.",
        "- [ ] T2. Dragging the panel (0.65.1) #fail",
        "    Result: Jumps back.",
        "- [!] T3. The pinned card",
        "    Result:",
        "- [ ] T4. Quiet Mode (0.69.0)",
        "    Result:")

    private func round(_ text: String, clear: Bool = true) throws -> String {
        try TestRound.newRound(text, path: "TESTING.md", version: "0.89.0", date: "2026-10-21", clearResults: clear).get()
    }

    @Test func itReadsTheRoundThatsEnding() {
        let summary = TestRound.summary(of: tests, path: "TESTING.md")
        #expect(summary.passed == 1 && summary.notRun == 1)
        #expect(summary.failed.map(\.label) == ["T2", "T3"])
        #expect(summary.failed.map(\.name) == ["Dragging the panel (0.65.1)", "The pinned card"])
        #expect(summary.failed.map(\.result) == ["Jumps back.", nil])
        #expect(summary.ran == nil)
    }

    @Test func aNewRoundUnticksClearsAndLogs() throws {
        #expect(try round(tests) == doc(
            "# Hand tests",
            "",
            "- 2026-10-21 · 1 passed, 2 failed (T2, T3), 1 not run · new round for 0.89.0",
            "",
            "After any test that writes, run git status.",
            "",
            "- [ ] T1. Focus queue (0.65.0). Run /debug.",
            "    1. Do a thing.",
            "    Result:",
            "- [ ] T2. Dragging the panel (0.65.1) #fail",
            "    Result:",
            "- [!] T3. The pinned card",
            "    Result:",
            "- [ ] T4. Quiet Mode (0.69.0)",
            "    Result:"))
    }

    @Test func resultsStayWhenAsked() throws {
        #expect(try round(tests, clear: false).contains("    Result: Works.\n"))
    }

    @Test func theNextRoundGoesOnTopAndNamesTheVersionItRan() throws {
        let first = try round(tests)
        // The log's lines aren't tests.
        #expect(TestRound.summary(of: first, path: "TESTING.md").tests.count == 4)
        #expect(TestRound.summary(of: first, path: "TESTING.md").ran == "0.89.0")
        let second = try TestRound.newRound(first, path: "TESTING.md", version: "0.90.0", date: "2026-10-22",
                                            clearResults: true).get()
        #expect(second.hasPrefix(doc(
            "# Hand tests",
            "",
            "- 2026-10-22 · 0.89.0: 0 passed, 2 failed (T2, T3), 2 not run · new round for 0.90.0",
            "- 2026-10-21 · 1 passed, 2 failed (T2, T3), 1 not run · new round for 0.89.0",
            "",
            "After any test that writes, run git status.")))
    }

    @Test func failuresGoToTheEndOfOpenAsTheFilesEntriesDo() {
        let bugs = doc(
            "# Bugs",
            "",
            "## Open",
            "",
            "- [ ] **Something else.** Found earlier.",
            "",
            "## Fixed",
            "",
            "- 2026-10-20: An old one.")
        let failed = TestRound.summary(of: tests, path: "TESTING.md").failed
        #expect(TestRound.logging(failed, ran: "0.88.8", in: bugs, path: "BUGS.md") == doc(
            "# Bugs",
            "",
            "## Open",
            "",
            "- [ ] **Something else.** Found earlier.",
            "- [ ] **T2 failed: Dragging the panel (0.65.1) (0.88.8).** Jumps back.",
            "- [ ] **T3 failed: The pinned card (0.88.8).**",
            "",
            "## Fixed",
            "",
            "- 2026-10-20: An old one."))
    }

    @Test func mixedLineEndingsStayAsTheyWere() throws {
        // Only the lines it adds take the file's usual ending (review 2026-12-08).
        let bugs = "# Bugs\r\n\r\n## Open\r\n\r\n- [ ] **Old.** One.\n\r\n## Fixed\r\n"
        let failed = TestRound.summary(of: tests, path: "TESTING.md").failed
        let logged = TestRound.logging(failed, ran: "0.88.8", in: bugs, path: "BUGS.md")
        #expect(logged.hasPrefix("# Bugs\r\n\r\n## Open\r\n\r\n- [ ] **Old.** One.\n- [ ] **T2"))
        #expect(logged.hasSuffix("\r\n\r\n## Fixed\r\n"))
        let file = "# Tests\n\n- [x] T1. One\r\n- [ ] T2. Two\n"
        let round = try TestRound.newRound(file, path: "TESTING.md", version: "0.2.0", date: "2026-12-09", clearResults: false).get()
        #expect(round.hasSuffix("- [ ] T1. One\r\n- [ ] T2. Two\n"))
    }

    @Test func oneAlreadyLoggedAndOpenIsLeftOut() {
        let bugs = doc("## Open", "", "- **T2 failed: Dragging the panel (0.88.7).** Jumps back.")
        let failed = TestRound.summary(of: tests, path: "TESTING.md").failed
        // Without boxes, as the file's entries are.
        #expect(TestRound.logging(failed, ran: nil, in: bugs, path: "BUGS.md") == doc(
            "## Open", "", "- **T2 failed: Dragging the panel (0.88.7).** Jumps back.",
            "- **T3 failed: The pinned card.**"))
        #expect(TestRound.logging(Array(failed.prefix(1)), ran: nil, in: bugs, path: "BUGS.md") == bugs)
    }

    @Test func aTodoFileOrANewOneGetsBoxedEntriesAtTheEnd() {
        let failed = Array(TestRound.summary(of: tests, path: "TESTING.md").failed.prefix(1))
        #expect(TestRound.logging(failed, ran: nil, in: "# To do\n\nSome notes.\n", path: "TODO.md") == doc(
            "# To do", "", "Some notes.", "", "- [ ] **T2 failed: Dragging the panel (0.65.1).** Jumps back."))
        #expect(TestRound.logging(failed, ran: nil, in: nil, path: "TODO.md")
            == "- [ ] **T2 failed: Dragging the panel (0.65.1).** Jumps back.\n")
    }

    @Test func aFileWithoutATitleStartsItsLogAtTheTop() throws {
        #expect(try round("- [x] T1. One\n").hasPrefix("- 2026-10-21 · 1 passed · new round for 0.89.0\n\n- [ ] T1. One\n"))
        #expect(TestRound.newRound("No tests here.\n", path: "TESTING.md", version: "1", date: "2026-10-21",
                                   clearResults: true) == .failure(.notApplicable("There are no tests in it.")))
    }
}
