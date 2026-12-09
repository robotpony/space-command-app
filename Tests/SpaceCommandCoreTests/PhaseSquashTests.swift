import Foundation
import Testing
@testable import SpaceCommandCore

/// Squash Phase (docs/design/tasks.md, Auto-squash finished phases).
@Suite struct PhaseSquashTests {
    private let plan = doc(
        "# Plan",
        "",
        "## Phase 18 · Playtest",
        "",
        "Weeks of use on real folders.",
        "",
        "- [x] Hand tests T127–T138: site details, the focus card, Copy",
        "    - [x] T127 passed",
        "    Notes under it.",
        "- [x] The Writer under real editors #p1",
        "",
        "Between them.",
        "",
        "- [x] **BUGS.md › Open is empty.**",
        "",
        "## Phase 19 · Beta",
        "",
        "- [ ] The first beta")

    @Test func thePreviewNamesEachItemCutAtItsColon() throws {
        let preview = try #require(PhaseSquash.preview(plan, phase: "Phase 18 · Playtest", near: 2))
        #expect(preview.line == "Done (squashed): Hand tests T127–T138; The Writer under real editors; BUGS.md › Open is empty")
        #expect(preview.replaces == 3)
    }

    @Test func squashKeepsTheHeadingAndProseAndWritesOneLine() throws {
        let squashed = try PhaseSquash.squash(plan, phase: "Phase 18 · Playtest", near: 2, to: "Done (squashed): all of it").get()
        #expect(squashed == doc(
            "# Plan",
            "",
            "## Phase 18 · Playtest",
            "",
            "Weeks of use on real folders.",
            "",
            "- [x] Done (squashed): all of it",
            "",
            "Between them.",
            "",
            "## Phase 19 · Beta",
            "",
            "- [ ] The first beta"))
    }

    @Test func anEarlierSquashFoldsInFirst() throws {
        let text = doc("## One", "- [x] Done (squashed): a; b", "  * [x] Third: more", "- [x] Fourth")
        let preview = try #require(PhaseSquash.preview(text, phase: "One", near: 0))
        #expect(preview.line == "Done (squashed): a; b; Fourth")
        // The nested line goes with its parent; the first line's marker stays.
        #expect(try PhaseSquash.squash(text, phase: "One", near: 0, to: preview.line).get()
            == doc("## One", "- [x] Done (squashed): a; b; Fourth"))
    }

    @Test func anEarlierSquashKeepsItsNote() throws {
        // Its versions and its pointer to the full list stay (953e05bf).
        let text = doc("## One", "- [x] Done (squashed; 0.94.0–0.100.0; in full with `git show 897c2ffd:PLAN.md`): a; b",
                       "- [x] Keychain settled: the key pair", "- [x] Fourth")
        let preview = try #require(PhaseSquash.preview(text, phase: "One", near: 0))
        #expect(preview.line == "Done (squashed; 0.94.0–0.100.0; in full with `git show 897c2ffd:PLAN.md`): a; b; Keychain settled; Fourth")
    }

    @Test func anOpenLineRefusesTheSquash() {
        // The phase isn't finished, so nothing is offered or written.
        let text = doc("## One", "- [x] A", "- [ ] Go live: the release", "- [x] B")
        #expect(PhaseSquash.preview(text, phase: "One", near: 0) == nil)
        #expect(throws: Refusal.self) { try PhaseSquash.squash(text, phase: "One", near: 0, to: "Done (squashed): A; B").get() }
    }

    @Test func itsOfferedOnlyForAFinishedPhaseWithMoreThanOneDoneLine() {
        #expect(PhaseSquash.preview(plan, phase: "Phase 19 · Beta", near: 15) == nil)
        #expect(PhaseSquash.preview(doc("## One", "- [x] Only"), phase: "One", near: 0) == nil)
        #expect(PhaseSquash.preview(doc("## One", "- [x] A", "- [ ] B", "- [x] C"), phase: "One", near: 0) == nil)
        #expect(PhaseSquash.preview(plan, phase: "Phase 9", near: 0) == nil)
        // Reopened since the preview: the write is refused.
        guard case .failure = PhaseSquash.squash(doc("## One", "- [x] A", "- [ ] B", "- [x] C"), phase: "One", near: 0, to: "x")
        else { Issue.record("Squashed a phase with an open task"); return }
    }

    @Test func aTopLevelHashThreePhaseEndsAtTheNextOne() throws {
        let text = doc("### One", "- [x] A", "- [x] B", "### Two", "- [x] C")
        #expect(try PhaseSquash.squash(text, phase: "One", near: 0, to: "Done (squashed): A; B").get()
            == doc("### One", "- [x] Done (squashed): A; B", "### Two", "- [x] C"))
    }
}
