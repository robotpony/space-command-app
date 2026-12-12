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
        // Its versions and its pointer to the full list stay (9b8372e8).
        let text = doc("## One", "- [x] Done (squashed; 0.94.0–0.100.0; in full with `git show 4c1c40a4:PLAN.md`): a; b",
                       "- [x] Keychain settled: the key pair", "- [x] Fourth")
        let preview = try #require(PhaseSquash.preview(text, phase: "One", near: 0))
        #expect(preview.line == "Done (squashed; 0.94.0–0.100.0; in full with `git show 4c1c40a4:PLAN.md`): a; b; Keychain settled; Fourth")
    }

    @Test func anOpenLineRefusesTheSquash() {
        // The phase isn't finished, so nothing is offered or written.
        let text = doc("## One", "- [x] A", "- [ ] Go live: the release", "- [x] B")
        #expect(PhaseSquash.preview(text, phase: "One", near: 0) == nil)
        #expect(throws: Refusal.self) { try PhaseSquash.squash(text, phase: "One", near: 0, to: "Done (squashed): A; B").get() }
    }

    @Test func anOpenItemNestedUnderADoneOneRefusesTheSquash() {
        // Squash would delete it with its parent (review 2026-12-08).
        for nested in ["    - Still to do #todo", "    - An idea #idea", "    TODO: check the logs", "    - [!] T4 failed"] {
            let text = doc("## One", "- [x] A", nested, "- [x] B")
            #expect(PhaseSquash.preview(text, phase: "One", near: 0) == nil, "\(nested)")
            #expect(throws: Refusal.self) { try PhaseSquash.squash(text, phase: "One", near: 0, to: "Done (squashed): A; B").get() }
        }
        // Done or plain nested lines go with their parent, as before.
        for nested in ["    - Done now #todone", "    - ~~Dropped #todo~~", "    Notes under it.", "    - [x] Sub #todo"] {
            let text = doc("## One", "- [x] A", nested, "- [x] B")
            #expect(PhaseSquash.preview(text, phase: "One", near: 0) != nil, "\(nested)")
        }
    }

    @Test func everyEarlierSquashKeepsItsNote() throws {
        let text = doc("## One", "- [x] Done (squashed; 0.90–0.93; in full with `git show aaa:PLAN.md`): a",
                       "- [x] Done (squashed; 0.94–0.99; in full with `git show bbb:PLAN.md`): b", "- [x] c")
        let preview = try #require(PhaseSquash.preview(text, phase: "One", near: 0))
        // Their remarks each once, and one pointer naming both commits (0.175.1).
        #expect(preview.line == "Done (squashed; 0.90–0.93; 0.94–0.99; in full with `git show aaa:PLAN.md` and `git show bbb:PLAN.md`): a; b; c")
    }

    @Test func aNoteWithBracketsIsKeptWhole() throws {
        let text = doc("## One", "- [x] Done (squashed; in full (see git) with `git show a:x)`): a; b", "- [x] c")
        let preview = try #require(PhaseSquash.preview(text, phase: "One", near: 0))
        #expect(preview.line == "Done (squashed; in full (see git) with `git show a:x)`): a; b; c")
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
