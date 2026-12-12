import Testing
@testable import SpaceCommandCore

/// In `PLAN.md`, a bullet or line tagged as a task counts toward its phase
/// as a box does; a struck or `#todone` one is done; ideas and principles
/// stay out (Bruce, 2026-12-12).
@Suite struct PlanTaggedLinesTests {
    private let plan = doc(
        "## Phase 1",
        "",
        "- [x] Weigh the flour",
        "- Fix the scale #todo",
        "- ~~Fix the timer~~ #todo",
        "- Clean the bench #todone",
        "#todo Order a new",
        "  proofing basket",
        "- Bigger oven someday #idea",
        "- Keep it simple #principle",
        "- A plain note, no tag")

    private func phase(_ text: String) throws -> Plan.Phase {
        try #require(DocumentParser.parse(text, path: "PLAN.md").plan?.phases.first)
    }

    @Test func taggedLinesCountTowardTheirPhase() throws {
        let phase = try phase(plan)
        #expect(phase.total == 5 && phase.done == 3)
        let items = DocumentParser.parse(plan, path: "PLAN.md").items
        #expect(items.map(\.displayText) == ["Weigh the flour", "Fix the scale #todo", "Fix the timer #todo",
                                             "Clean the bench #todone", "#todo Order a new proofing basket"])
        #expect(items.map(\.isDone) == [true, false, true, true, false])
        #expect(items[1].form == .plainBullet && items[4].form == .line)
    }

    @Test func completingATaggedBulletWritesTodone() throws {
        let text = doc("## Phase 1", "- Fix the scale #todo")
        let done = try mutated(.complete, "Fix", in: text, path: "PLAN.md")
        #expect(done == doc("## Phase 1", "- Fix the scale #todone"))
        #expect(try phase(done).done == 1)
        #expect(try mutated(.reopen, "Fix", in: done, path: "PLAN.md") == text)
    }

    @Test func squashFoldsInDoneTaggedLines() throws {
        let text = doc("## Phase 1", "", "- [x] Weigh the flour", "- Clean the bench #todone",
                       "- ~~Fix the timer~~ #todo", "#todone Order a new", "  proofing basket", "")
        let preview = try #require(PhaseSquash.preview(text, phase: "Phase 1", near: 0))
        #expect(preview.replaces == 4)
        #expect(preview.line == "Done (squashed): Weigh the flour; Clean the bench; Fix the timer; Order a new proofing basket")
        #expect(try PhaseSquash.squash(text, phase: "Phase 1", near: 0, to: preview.line).get()
            == doc("## Phase 1", "", "- [x] " + preview.line, ""))
    }

    @Test func anOpenTaggedLineStopsSquash() throws {
        let text = doc("## Phase 1", "- [x] Weigh the flour", "- [x] Sift it", "- Fix the scale #todo")
        #expect(PhaseSquash.preview(text, phase: "Phase 1", near: 0) == nil)
        let wrapped = doc("## Phase 1", "- [x] Weigh the flour", "- [x] Sift it", "- Fix the", "  scale #todo")
        #expect(PhaseSquash.preview(wrapped, phase: "Phase 1", near: 0) == nil)
    }

    @Test func aStruckBoxDoesntStopSquash() throws {
        let text = doc("## Phase 1", "- [x] Weigh the flour", "- [ ] ~~Sift it~~")
        #expect(try #require(PhaseSquash.preview(text, phase: "Phase 1", near: 0)).replaces == 2)
    }
}
