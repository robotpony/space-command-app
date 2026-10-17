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

    @Test func placementIsIgnoredWithoutSections() {
        #expect(NewTask.appending("- [ ] New #todo", to: doc("- [ ] A"), at: .section("Site")) == doc("- [ ] A", "- [ ] New #todo"))
    }
}
