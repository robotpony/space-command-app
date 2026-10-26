import Testing
@testable import SpaceCommandCore

/// Tags at the block and file levels (CLAUDE.md › Tag system, questions 91 and 92).
@Suite struct TagLevelsTests {
    private func items(_ lines: String..., path: String = "notes.md") -> [Item] {
        DocumentParser.parse(lines.joined(separator: "\n") + "\n", path: path).items
    }

    private func item(_ items: [Item], _ text: String) -> Item? {
        items.first { $0.displayText.hasPrefix(text) }
    }

    /// A project tag on the title heading puts every item under it (91).
    @Test func aTitlesProjectTagCoversTheFile() {
        let read = items("# Notes #scorekeep", "", "- Call the bank #todo", "", "## Later", "", "- Fix the icon #todo #app")
        #expect(item(read, "Call the bank")?.categoryTags == ["scorekeep"])
        #expect(item(read, "Fix the icon")?.categoryTags.sorted() == ["app", "scorekeep"])
    }

    /// So does a bare tag line, anywhere in the body (91).
    @Test func aBareTagLineCoversTheFile() {
        let read = items("Some prose.", "", "#scorekeep #p2", "", "- Call the bank #todo", "- Urgent #todo #p0")
        #expect(item(read, "Call the bank")?.categoryTags == ["scorekeep"])
        #expect(item(read, "Call the bank")?.priority == .p2)
        // Its own priority wins.
        #expect(item(read, "Urgent")?.priority == .p0)
    }

    /// A tag in prose isn't a bare line, and neither is a list item of tags.
    @Test func onlyABareLineCounts() {
        let read = items("Filed under #scorekeep for now.", "", "- #p1", "", "- Call the bank #todo")
        #expect(item(read, "Call the bank")?.categoryTags == [])
        #expect(item(read, "Call the bank")?.priority == nil)
    }

    /// A heading's priority covers its section and subsections; a nearer
    /// heading's wins (92).
    @Test func aHeadingsPriorityCoversItsSection() {
        let read = items("# Plan", "", "## Soon #p1", "", "- First #todo", "", "### Sooner #p0", "", "- Second #todo",
                         "", "## Later", "", "- Third #todo")
        #expect(item(read, "First")?.priority == .p1)
        #expect(item(read, "Second")?.priority == .p0)
        #expect(item(read, "Third")?.priority == nil)
    }

    /// A heading's project tag covers its section's items, subsections
    /// included, as the title's covers the file (the user, 2026-10-26).
    /// Plain bullets stay plain.
    @Test func aHeadingsProjectTagCoversItsSection() {
        let read = items("# Notes", "", "## For the app #app", "", "- Write the docs #todo", "- A plain bullet", "",
                         "### Deeper", "", "- Screenshot #idea", "", "## Mine", "", "- Site work #todo")
        #expect(item(read, "Write the docs")?.categoryTags == ["app"])
        #expect(item(read, "Screenshot")?.categoryTags == ["app"])
        #expect(item(read, "Site work")?.categoryTags == [])
        #expect(item(read, "A plain bullet") == nil)
        // In a task file too.
        let todo = items("# TODO", "", "## Docs #app", "", "- [ ] Write them", path: "TODO.md")
        #expect(item(todo, "Write them")?.categoryTags == ["app"])
    }

    /// `#snooze` on a heading or the file snoozes every item under it (92).
    @Test func snoozeCoversAHeadingOrTheFile() {
        let section = items("## Someday #snooze", "", "- [ ] Tray popover #todo", "", "## Now", "", "- [ ] Ship #todo")
        #expect(item(section, "Tray popover")?.isSnoozed == true)
        #expect(item(section, "Ship")?.isSnoozed == false)
        let file = items("# Ideas #snooze", "", "- Later #todo")
        #expect(item(file, "Later")?.isSnoozed == true)
    }

    /// Every shape: a task file's items take their heading's priority.
    @Test func aTaskFilesHeadingsCoverItsItems() {
        let read = items("# TODO", "", "## Before the beta #p1", "", "- [ ] Check it", "", "## Someday #snooze", "",
                         "- [ ] Tray popover", path: "TODO.md")
        #expect(item(read, "Check it")?.priority == .p1)
        #expect(item(read, "Tray popover")?.isSnoozed == true)
    }

    /// A bare `#todo` line makes the file's checkbox lines and TODO lines
    /// tasks, never its plain bullets or prose (questions 90 and 111).
    @Test func aBareKindLineCoversCheckboxesAndTodoLines() {
        let read = items("#todo", "", "- [ ] Boxed", "- [x] Boxed and done", "- Plain bullet", "TODO: call the bank",
                         "- TODO fix the link", "Some prose about TODO lists.", "todo: lowercase", "~~TODO: struck~~")
        #expect(read.map(\.displayText) == ["Boxed", "Boxed and done", "TODO: call the bank", "TODO fix the link", "TODO: struck"])
        #expect(read.allSatisfy { $0.kind == .todo })
        #expect(read.map(\.isDone) == [false, true, false, false, true])
    }

    /// A kind tag on the `#` title is the file's, as a bare line's is: the
    /// title isn't an item, and plain bullets under it aren't either; a
    /// `##` heading's kind tag is still a block's (question 110).
    @Test func aTitlesKindTagCoversTheFile() {
        let read = items("# Groceries #todo", "", "- [ ] Milk", "- Bread", "TODO: eggs", "", "## Party #todo", "", "- Cake", "- [ ] Candles")
        #expect(read.map(\.displayText) == ["Milk", "TODO: eggs", "Party #todo", "Cake", "Candles"])
        #expect(read.allSatisfy { $0.kind == .todo })
        #expect(read.first { $0.displayText == "Party #todo" }?.source == .taggedHeading)
        // Only the title: a later `#` heading is still a block.
        let later = items("# Notes", "", "- Plain", "", "# Errands #todo", "", "- Post office")
        #expect(later.map(\.displayText) == ["Errands #todo", "Post office"])
    }

    /// Under a file's kind, a line tagged `#todo` is still a task, and
    /// ticking it writes `#todone`, not a strike (question 111).
    @Test func aTodoLineUnderAFileKindTicksToTodone() throws {
        let text = "# Groceries #todo\n\n- Bread\n#todo call the baker\n- [ ] Milk\n"
        let read = DocumentParser.parse(text, path: "notes.md").items
        #expect(read.map(\.displayText) == ["#todo call the baker", "Milk"])
        let item = try #require(read.first)
        let done = try Mutator.apply(.complete, to: item.anchor, in: text).get().text
        #expect(done.contains("#todone call the baker"))
        #expect(!done.contains("~~"))
        #expect(try #require(DocumentParser.parse(done, path: "notes.md").items.first).isDone)
    }

    @Test func aBareIdeaLineMakesIdeas() {
        let read = items("#idea", "", "- [ ] A box", "- Not this")
        #expect(read.map(\.kind) == [.idea])
    }

    /// Ticking a TODO line with no box or tag strikes it through, and
    /// reopening takes the strike off (question 112).
    @Test func tickingATodoLineStrikesIt() throws {
        let text = "#todo\n\nTODO: call the bank\n- TODO fix the link\n"
        for line in ["TODO: call the bank", "- TODO fix the link"] {
            let item = try #require(DocumentParser.parse(text, path: "notes.md").items.first { $0.text == line })
            let done = try Mutator.apply(.complete, to: item.anchor, in: text).get().text
            #expect(done.contains(line.hasPrefix("-") ? "- ~~TODO fix the link~~" : "~~TODO: call the bank~~"))
            let struck = try #require(DocumentParser.parse(done, path: "notes.md").items.first { $0.line == item.line })
            #expect(struck.isDone)
            #expect(try Mutator.apply(.reopen, to: struck.anchor, in: done).get().text == text)
        }
    }

    /// `#focus` stays where it's written: a heading's isn't handed to its items.
    @Test func focusIsntHandedDown() {
        let read = items("#focus", "", "## Goals #p1 #focus", "", "- [ ] One #todo")
        #expect(item(read, "One")?.isFocus == false)
        #expect(item(read, "One")?.priority == .p1)
    }
}
