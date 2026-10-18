import Testing
@testable import SpaceCommandCore

@Suite struct NewTaskTests {
    @Test func lineGetsABoxAndTodo() {
        #expect(NewTask.line("  Add a LICENSE ") == "- [ ] Add a LICENSE #todo")
    }

    @Test func priorityStaysATag() {
        #expect(NewTask.line("Fix the build #p1") == "- [ ] Fix the build #p1 #todo")
    }

    @Test func aKindAlreadyTypedIsntDoubled() {
        #expect(NewTask.line("Fix it #TODO") == "- [ ] Fix it #TODO")
        #expect(NewTask.line("Try a tray #idea") == "- [ ] Try a tray #idea")
        // In backticks it's code, not a tag.
        #expect(NewTask.line("Explain `#todo`") == "- [ ] Explain `#todo` #todo")
    }

    @Test func blankIsNothing() {
        #expect(NewTask.line(" \n ") == nil)
    }

    @Test func emptyFileGetsJustTheLine() {
        #expect(NewTask.appending("- [ ] A #todo", to: "") == "- [ ] A #todo\n")
    }

    @Test func goesAfterTheLastOpenTask() {
        let text = doc("# TODO", "", "- [ ] One #todo", "- [ ] Two #todo", "", "## Done", "", "- [x] Old #todone")
        #expect(NewTask.appending("- [ ] New #todo", to: text)
            == doc("# TODO", "", "- [ ] One #todo", "- [ ] Two #todo", "- [ ] New #todo", "", "## Done", "", "- [x] Old #todone"))
    }

    @Test func skipsTheLastTasksContinuation() {
        let text = doc("- [ ] One #todo", "  more about one", "", "Notes")
        #expect(NewTask.appending("- [ ] New #todo", to: text)
            == doc("- [ ] One #todo", "  more about one", "- [ ] New #todo", "", "Notes"))
    }

    @Test func withNoOpenTaskItGoesAtTheEndAfterABlank() {
        #expect(NewTask.appending("- [ ] New #todo", to: doc("# TODO", "", ""))
            == doc("# TODO", "", "- [ ] New #todo", "", ""))
        #expect(NewTask.appending("- [ ] New #todo", to: doc("- [x] Done #todone"))
            == doc("- [x] Done #todone", "- [ ] New #todo"))
    }

    @Test func tasksInCodeDontCount() {
        let text = doc("```", "- [ ] Example", "```")
        #expect(NewTask.appending("- [ ] New #todo", to: text) == doc("```", "- [ ] Example", "```", "", "- [ ] New #todo"))
    }

    @Test func keepsLineEndingsAndAMissingFinalNewline() {
        #expect(NewTask.appending("- [ ] New #todo", to: "- [ ] A #todo\r\n") == "- [ ] A #todo\r\n- [ ] New #todo\r\n")
        #expect(NewTask.appending("- [ ] New #todo", to: "- [ ] A #todo") == "- [ ] A #todo\n- [ ] New #todo")
    }

    @Test func sectionsAreTheLevelTwoHeadings() {
        let text = doc("# Plan", "## Site", "### Detail", "```", "## Not one", "```", "## Methods")
        #expect(NewTask.sections(in: text) == ["Site", "Methods"])
    }

    @Test func inASectionAfterItsLastOpenTask() {
        let text = doc("# Plan", "", "## Site", "", "- [ ] A", "- [x] B", "", "## Methods", "", "- [ ] C")
        #expect(NewTask.appending("- [ ] New #todo", to: text, at: .section("Site"))
            == doc("# Plan", "", "## Site", "", "- [ ] A", "- [ ] New #todo", "- [x] B", "", "## Methods", "", "- [ ] C"))
    }

    @Test func aSubsectionBelongsToItsSection() {
        let text = doc("## Site", "### Pages", "- [ ] A", "## Methods", "- [ ] C")
        #expect(NewTask.appending("- [ ] New #todo", to: text, at: .section("Site"))
            == doc("## Site", "### Pages", "- [ ] A", "- [ ] New #todo", "## Methods", "- [ ] C"))
    }

    @Test func anEmptySectionTakesItUnderItsHeading() {
        let text = doc("## Site", "", "## Methods", "- [x] Done")
        #expect(NewTask.appending("- [ ] New #todo", to: text, at: .section("Site"))
            == doc("## Site", "", "- [ ] New #todo", "", "## Methods", "- [x] Done"))
        #expect(NewTask.appending("- [ ] New #todo", to: text, at: .section("Methods"))
            == doc("## Site", "", "## Methods", "", "- [ ] New #todo", "- [x] Done"))
    }

    @Test func aMissingSectionIsNil() {
        #expect(NewTask.appending("- [ ] New #todo", to: doc("## Site"), at: .section("Gone")) == nil)
    }

    @Test func topGoesAfterTheTitleAndBeforeTheFirstSection() {
        let text = doc("---", "title: Plan", "---", "# Plan", "", "Intro.", "", "## Site", "- [ ] A")
        #expect(NewTask.appending("- [ ] New #todo", to: text, at: .top)
            == doc("---", "title: Plan", "---", "# Plan", "", "- [ ] New #todo", "", "Intro.", "", "## Site", "- [ ] A"))
    }

    @Test func topJoinsOpenTasksAboveTheFirstSection() {
        let text = doc("# TODO", "", "- [ ] A", "", "## Later", "- [ ] B")
        #expect(NewTask.appending("- [ ] New #todo", to: text, at: .top)
            == doc("# TODO", "", "- [ ] A", "- [ ] New #todo", "", "## Later", "- [ ] B"))
    }

    @Test func underATaggedHeadingTheLineHasNoTodo() {
        #expect(NewTask.line("Fix the build #p1", tagged: false) == "- [ ] Fix the build #p1")
    }

    @Test func inATaggedHeadingAfterItsLastOpenItem() {
        let text = doc("# TODO", "", "### Methods #todo", "", "- [ ] A", "- [x] B", "", "### Later #idea", "- [ ] C")
        #expect(NewTask.appending("- [ ] New", to: text, at: .heading(line: 2, text: "### Methods #todo"))
            == doc("# TODO", "", "### Methods #todo", "", "- [ ] A", "- [ ] New", "- [x] B", "", "### Later #idea", "- [ ] C"))
    }

    @Test func anEmptyTaggedHeadingTakesItUnderneath() {
        let text = doc("## Site", "### Methods #todo", "", "## Later")
        #expect(NewTask.appending("- [ ] New", to: text, at: .heading(line: 1, text: "### Methods #todo"))
            == doc("## Site", "### Methods #todo", "", "- [ ] New", "", "## Later"))
    }

    @Test func aTaggedHeadingThatMovedIsFoundByItsText() {
        let text = doc("Intro", "", "### Methods #todo", "- [ ] A")
        #expect(NewTask.appending("- [ ] New", to: text, at: .heading(line: 0, text: "### Methods #todo"))
            == doc("Intro", "", "### Methods #todo", "- [ ] A", "- [ ] New"))
        #expect(NewTask.appending("- [ ] New", to: text, at: .heading(line: 2, text: "### Gone #todo")) == nil)
    }

    @Test func placementIsIgnoredWithoutSections() {
        #expect(NewTask.appending("- [ ] New #todo", to: doc("- [ ] A"), at: .section("Site")) == doc("- [ ] A", "- [ ] New #todo"))
    }

    @Test func checkboxesInFencedExamplesDontCount() {
        // A help page: its only checkboxes are examples, and it mentions #todo.
        let page = "# Tasks\n\nWrite a #todo line.\n\n```\n- [ ] Example task\n```\n"
        #expect(!NewTask.usesCheckboxes(page))
        #expect(NewTask.usesCheckboxes("- [ ] Real task\n"))
        #expect(NewTask.usesCheckboxes("Notes, no tasks yet.\n"))
        #expect(!NewTask.usesCheckboxes("- Ship it #todo\n"))
    }
}
