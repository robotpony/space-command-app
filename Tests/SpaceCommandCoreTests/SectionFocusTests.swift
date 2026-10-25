import Testing
@testable import SpaceCommandCore

@Suite struct SectionFocusTests {
    private let todo = doc("# TODO", "", "## Before the beta", "", "- [ ] Check ⌘,", "- [ ] Write the email", "",
                           "### Notes", "", "- [ ] Pick testers", "", "## Someday", "", "- [ ] Tray popover")

    @Test func headingsRunToTheNextOfTheirLevel() {
        let headings = SectionFocus.headings(in: MarkdownDocument(todo))
        #expect(headings.map(\.title) == ["TODO", "Before the beta", "Notes", "Someday"])
        #expect(headings[1].end == 11)
        #expect(headings[1].contains(9))
        #expect(!headings[1].contains(13))
        #expect(headings[2].end == 11)
        #expect(headings[3].end == 14)
    }

    @Test func addingTagsTheHeadingsEnd() {
        let added = SectionFocus.adding(to: todo, heading: "Before the beta", near: 2)
        #expect(added?.contains("## Before the beta #focus\n") == true)
        #expect(SectionFocus.headings(in: MarkdownDocument(added ?? "")).first { $0.title == "Before the beta" }?.focus == true)
        // Found again after lines above it move.
        #expect(SectionFocus.adding(to: "Intro\n\n" + todo, heading: "Someday", near: 11)?.contains("## Someday #focus\n") == true)
        #expect(SectionFocus.adding(to: added ?? "", heading: "Before the beta", near: 2) == nil)
        #expect(SectionFocus.adding(to: todo, heading: "Gone", near: 2) == nil)
    }

    @Test func removingTakesOnlyTheTag() {
        let focused = todo.replacingOccurrences(of: "## Someday", with: "## Someday #p1 #focus")
        #expect(SectionFocus.removing(from: focused, heading: "Someday", near: 11) == todo.replacingOccurrences(of: "## Someday", with: "## Someday #p1"))
        #expect(SectionFocus.removing(from: todo, heading: "Someday", near: 11) == nil)
    }

    @Test func finishingEndsABlockWithNothingOpen() {
        let focused = doc("## Goals #focus", "", "- [x] A", "- [ ] B", "", "## Other #focus", "", "- [x] C")
        #expect(SectionFocus.finishing(focused, path: "TODO.md") == doc("## Goals #focus", "", "- [x] A", "- [ ] B", "", "## Other", "", "- [x] C"))
        let tests = doc("## Round 2 #focus", "", "- [x] T1. A", "- [ ] T2. B #fail")
        #expect(SectionFocus.finishing(tests, path: "TESTING.md") == doc("## Round 2", "", "- [x] T1. A", "- [ ] T2. B #fail"))
    }
}
