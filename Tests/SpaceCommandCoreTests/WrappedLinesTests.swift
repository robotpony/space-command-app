import Testing
@testable import SpaceCommandCore

/// The wrapped-lines example from the help (docs/help/markdown.md › 8.
/// Wrapped lines), kept here so scanning this repo doesn't read its tasks.
let wrappedExample = doc(
    "### Chapter 3 #todo",
    "",
    "- [ ] Finish the chapter on",
    "  sourdough starters #focus",
    "- [ ] Retest the rye starter",
    "- [ ] Write the sidebar",
    "on dead starters",
    "",
    "#todo Buy rye flour",
    "#todo Order a new",
    "  proofing basket #p1",
    "#todo Email the editor",
    "",
    "- ~~Fix the oven timer",
    "  bug~~ #todo",
    "- ~~Fix the scale~~",
    "  readout #todo")

@Suite struct WrappedLinesTests {
    private func item(_ prefix: String, in text: String = wrappedExample, path: String = "note.md") throws -> Item {
        try #require(parse(text, path: path).first { $0.summary.hasPrefix(prefix) })
    }

    // MARK: Reading: the help's cases

    @Test func anIndentedLineCarriesTheTaskOnWithItsTag() throws {
        let finish = try item("Finish")
        #expect(finish.summary == "Finish the chapter on sourdough starters #focus")
        #expect(finish.isFocus)
        #expect(finish.line == 2 && finish.continuation == 3..<4 && finish.lines == 2..<4)
        // The carrying line isn't an item of its own.
        #expect(parse(wrappedExample).filter { $0.line == 3 }.isEmpty)
    }

    @Test func aLineAtTheMarginStaysAPlainLine() throws {
        let items = parse(wrappedExample)
        #expect(try item("Write").summary == "Write the sidebar")
        #expect(!items.contains { $0.summary.contains("dead starters") })
    }

    @Test func aTaggedParagraphLineWrapsTheSameWay() throws {
        let basket = try item("#todo Order")
        #expect(basket.summary == "#todo Order a new proofing basket #p1")
        #expect(basket.priority == .p1)
        #expect(try item("#todo Buy").priority == nil)
        let email = try item("#todo Email")
        #expect(email.summary == "#todo Email the editor" && email.continuation == nil)
    }

    @Test func aStrikeThroughCountsOnlyAcrossTheWholeItem() throws {
        #expect(try item("Fix the oven").isDone)
        #expect(try item("Fix the oven").summary == "Fix the oven timer bug #todo")
        #expect(try !item("~~Fix the scale").isDone)
    }

    @Test func everyCaseReadsAsTheHelpSays() {
        let summaries = parse(wrappedExample).map(\.summary)
        #expect(summaries == [
            "Chapter 3 #todo",
            "Finish the chapter on sourdough starters #focus",
            "Retest the rye starter",
            "Write the sidebar",
            "#todo Buy rye flour",
            "#todo Order a new proofing basket #p1",
            "#todo Email the editor",
            "Fix the oven timer bug #todo",
            "~~Fix the scale~~ readout #todo",
        ])
    }

    // MARK: Reading: where a wrap ends

    @Test func flushLinesNeverJoin() throws {
        let text = doc("- [ ] Feed the starter #todo", "twice a day #p1")
        #expect(try item("Feed", in: text).priority == nil)
        #expect(try item("Feed", in: text).continuation == nil)
    }

    @Test func aNestedItemARuleOrAFenceEndsTheWrap() throws {
        let text = doc(
            "- [ ] Parent task #todo",
            "  carried on",
            "  - [ ] Child task #todo",
            "    also carried",
            "  ---",
            "- [ ] Fenced #todo",
            "  ```",
            "  code #p1",
            "  ```")
        #expect(try item("Parent", in: text).summary == "Parent task #todo carried on")
        #expect(try item("Child", in: text).summary == "Child task #todo also carried")
        #expect(try item("Fenced", in: text).continuation == nil)
        #expect(try item("Fenced", in: text).priority == nil)
    }

    @Test func aWrapEndsAtABlankLine() throws {
        let text = doc("- [ ] Proof the dough #todo", "", "  a second paragraph #p0")
        #expect(try item("Proof", in: text).priority == nil)
    }

    @Test func aPlainBulletWithItsTagOnTheNextLineIsATask() throws {
        let text = doc("- Order more", "  rye flour #todo")
        #expect(try item("Order", in: text).kind == .todo)
    }

    @Test func taskFilesWrapToo() throws {
        let plan = doc("## Phase 1", "", "- [ ] Feeding reminder fires twice", "  after a time-zone change #p0")
        #expect(try item("Feeding", in: plan, path: "PLAN.md").priority == .p0)
        let todo = doc("- [ ] Restock the", "  bread flour #p2")
        #expect(try item("Restock", in: todo, path: "TODO.md").priority == .p2)
    }

    @Test func aTestsResultNoteStaysANote() throws {
        let tests = doc("- [ ] T1. The panel opens", "  Result: it jumps")
        #expect(try item("T1", in: tests, path: "TESTING.md").summary == "T1. The panel opens")
        #expect(TestRound.summary(of: doc("- [!] T1. The panel opens", "  Result: it jumps"), path: "TESTING.md")
            .failed.map(\.result) == ["it jumps"])
    }

    // MARK: Writing

    @Test func completingTicksTheBoxOnTheFirstLine() throws {
        #expect(try mutated(.complete, "Finish", in: wrappedExample).contains(
            "- [x] Finish the chapter on\n  sourdough starters #focus\n"))
    }

    @Test func aTagIsChangedWhereverItSits() throws {
        #expect(try mutated(.unfocus, "Finish", in: wrappedExample).contains(
            "- [ ] Finish the chapter on\n  sourdough starters\n- [ ] Retest"))
        #expect(try mutated(.setPriority(.p0), "#todo Order", in: wrappedExample).contains(
            "#todo Order a new\n  proofing basket #p0\n"))
        #expect(try mutated(.complete, "#todo Order", in: wrappedExample).contains(
            "#todone Order a new\n  proofing basket #p1\n"))
    }

    @Test func aNewTagGoesOnTheLastLine() throws {
        #expect(try mutated(.focus, "#todo Order", in: wrappedExample).contains(
            "#todo Order a new\n  proofing basket #p1 #focus\n"))
        #expect(try mutated(.snooze(until: nil), "Retest", in: doc("- [ ] Retest the rye", "  starter #todo")) ==
            doc("- [ ] Retest the rye", "  starter #todo #snooze"))
    }

    @Test func aLineLeftEmptyGoes() throws {
        #expect(try mutated(.setPriority(nil), "Bake", in: doc("- [ ] Bake the test loaf #todo", "  #p1", "- [ ] Next #todo"))
            == doc("- [ ] Bake the test loaf #todo", "- [ ] Next #todo"))
    }

    @Test func letGoStrikesTheWholeItemAndReopenTakesItOff() throws {
        let idea = doc("- A troubleshooting chart", "  for flat loaves #idea")
        let struck = try mutated(.complete, "A troubleshooting", in: idea)
        #expect(struck == doc("- ~~A troubleshooting chart", "  for flat loaves~~ #idea"))
        #expect(try item("A troubleshooting", in: struck).isDone)
        #expect(try mutated(.reopen, "A troubleshooting", in: struck) == idea)
    }

    @Test func reopeningAWrappedStrikeThrough() throws {
        #expect(try mutated(.reopen, "Fix the oven", in: wrappedExample).contains(
            "- Fix the oven timer\n  bug #todo\n"))
    }

    @Test func aTriageRecordGoesOnTheLastLine() throws {
        let text = doc("### Sort #triage", "", "- Try a longer", "  cold proof")
        #expect(try mutated(.setTriage(.later), "Try", in: text) ==
            doc("### Sort #triage", "", "- Try a longer", "  cold proof → Future"))
    }
}
