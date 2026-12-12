import Testing
@testable import SpaceCommandCore

/// Squash Phase's line, as Bruce asked after squashing this repo's plan
/// (2026-12-12): one short form for every item, an earlier squash nested
/// under an item keeps its list, the pointer to the full text always
/// written, and clean joins.
@Suite struct SquashShortFormTests {
    @Test func everyItemGetsTheSameShortForm() {
        #expect(PhaseSquash.shortForm("The copy log: Debug builds log every copy (0.170.6)") == "The copy log")
        #expect(PhaseSquash.shortForm("Project info open by default (`docs/design/projects.md` › Project info) (0.170.1, T249)")
            == "Project info open by default")
        #expect(PhaseSquash.shortForm("Remove the usage log (question 86; checked in Phase 21); gone in 0.169.2 (the user)")
            == "Remove the usage log")
        #expect(PhaseSquash.shortForm("One order for every filter bar, Snoozed last.") == "One order for every filter bar, Snoozed last")
        // A colon inside code or brackets, or with no space after it, isn't a break.
        #expect(PhaseSquash.shortForm("The feed's address, `https://space-command.ca/appcast.xml`, in the app")
            == "The feed's address, `https://space-command.ca/appcast.xml`, in the app")
        #expect(PhaseSquash.shortForm("Search at 10:30 (see notes: later)") == "Search at 10:30")
        // Brackets that are the whole item stay.
        #expect(PhaseSquash.shortForm("(T70)") == "(T70)")
    }

    @Test func aTrailingLinkIsNotARemark() {
        // A Markdown link stays whole, as one earlier in the line does.
        #expect(PhaseSquash.shortForm("See the [design](docs/x.md)") == "See the [design](docs/x.md)")
        #expect(PhaseSquash.shortForm("See the [design](docs/x.md).") == "See the [design](docs/x.md)")
        #expect(PhaseSquash.shortForm("[Spec](https://example.com/a_(b))") == "[Spec](https://example.com/a_(b))")
        // A remark after a link still goes, and the link stays.
        #expect(PhaseSquash.shortForm("The [spec](x.md) (0.170.1)") == "The [spec](x.md)")
        #expect(PhaseSquash.shortForm("The [spec](x.md) (0.170.1) (T249).") == "The [spec](x.md)")
        // A remark holding a link is still a remark.
        #expect(PhaseSquash.shortForm("Ship it (see [notes](n.md))") == "Ship it")
    }

    private let phase = doc(
        "## Phase 20",
        "",
        "- [x] Done (squashed; 0.155.0; in full with `git show aaa:PLAN.md`): the usage log, search under a second.",
        "- [x] Performance: idle CPU within budget. Left:",
        "  - [x] Done (squashed): search at scale, off the main thread (T192)",
        "  - [x] Debug lag: compared with Release",
        "  - [x] UI timing: signposts and budgets",
        "- [x] Go live: the first release's download URL (`docs/design/site.md`)",
        "- [x] A snoozed row's moon in the box's place (0.171.4, T264)",
        "")

    @Test func aNestedSquashKeepsItsListAndTheRestAreCounted() throws {
        let preview = try #require(PhaseSquash.preview(phase, phase: "Phase 20", near: 0))
        #expect(preview.line == "Done (squashed; 0.155.0; in full with `git show aaa:PLAN.md`): the usage log, "
            + "search under a second; Performance; search at scale, off the main thread (T192); Go live; "
            + "A snoozed row's moon in the box's place")
        #expect(preview.replaces == 4 && preview.nested == 2)
    }

    @Test func thePointerIsAlwaysWritten() throws {
        let committed = PhaseSquash.fullText(of: "Phase 20", near: 0, in: phase, commit: "1234abcd", path: "PLAN.md",
                                             committed: phase.replacing("- [x] Go live", with: "- [ ] Go live"))
        #expect(committed == .commit("1234abcd", path: "PLAN.md"))
        let line = try #require(PhaseSquash.preview(phase, phase: "Phase 20", near: 0, fullText: committed)).line
        #expect(line.hasPrefix("Done (squashed; 0.155.0; in full with `git show aaa:PLAN.md` and `git show 1234abcd:PLAN.md`): "))

        let changed = PhaseSquash.fullText(of: "Phase 20", near: 0, in: phase, commit: "1234abcd", path: "PLAN.md",
                                           committed: phase.replacing("Go live", with: "Launch"))
        #expect(changed == .uncommitted)
        #expect(PhaseSquash.fullText(of: "Phase 20", near: 0, in: phase, commit: "1234abcd", path: "PLAN.md",
                                     committed: nil) == .uncommitted)
        let plain = doc("## One", "- [x] A", "- [x] B")
        #expect(try #require(PhaseSquash.preview(plain, phase: "One", near: 0, fullText: .uncommitted)).line
            == "Done (squashed; full text not committed yet): A; B")
        #expect(try #require(PhaseSquash.preview(plain, phase: "One", near: 0, fullText: .commit("ab12", path: "docs/PLAN.md"))).line
            == "Done (squashed; in full with `git show ab12:docs/PLAN.md`): A; B")
    }

    @Test func joinsAreCleanAndAStaleUncommittedNoteGoes() throws {
        let text = doc("## One", "- [x] Done (squashed; full text not committed yet): a; b.", "- [x] C.")
        #expect(try #require(PhaseSquash.preview(text, phase: "One", near: 0, fullText: .commit("ab12", path: "PLAN.md"))).line
            == "Done (squashed; in full with `git show ab12:PLAN.md`): a; b; C")
    }
}
