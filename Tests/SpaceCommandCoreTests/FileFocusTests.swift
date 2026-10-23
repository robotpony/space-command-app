import Testing
@testable import SpaceCommandCore

@Suite struct FileFocusTests {
    private let post = doc("---", "title: \"Stew\"", "draft: true", "---", "", "<!--", "Draft notes", "-->", "", "Opening.",
                           "", "## Method", "", "Brown the beef (#todo find time).", "", "## Serving", "", "Bowls.")

    @Test func aBareLineMakesTheFileTheFocus() {
        #expect(FileFocus.line(in: MarkdownDocument(doc("# Plan", "", "#focus", "", "- [ ] A #todo"))) == 2)
        #expect(FileFocus.line(in: MarkdownDocument(doc("# Plan", "", "#focus  "))) == 2)
    }

    @Test func notAHeadingsIndentedOrFencedOrFrontMatter() {
        #expect(FileFocus.line(in: MarkdownDocument(doc("## Goals #todo #focus", "- [ ] A"))) == nil)
        #expect(FileFocus.line(in: MarkdownDocument(doc("  #focus"))) == nil)
        #expect(FileFocus.line(in: MarkdownDocument(doc("```", "#focus", "```"))) == nil)
        #expect(FileFocus.line(in: MarkdownDocument(doc("---", "#focus", "---", "Body"))) == nil)
        #expect(FileFocus.line(in: MarkdownDocument(doc("Ship it #focus"))) == nil)
    }

    /// A help page's example: a fence holding front matter and the line, so
    /// the fenced `---` is never read as front matter's end (BUGS.md).
    @Test func notAFencedExampleWithFrontMatter() {
        let page = doc("# Focus", "", "Put it on a line of its own:", "", "```", "---", "title: \"Proofing\"", "draft: true",
                       "---", "#focus", "", "The fridge slows everything down.", "```", "", "Or in its title:", "", "```", "---",
                       "title: \"Proofing #focus\"", "---", "```")
        #expect(FileFocus.line(in: MarkdownDocument(page)) == nil)
        #expect(DocumentParser.parse(page, path: "docs/help/focus.md").focusLine == nil)
        #expect(DocumentParser.parse(page, path: "docs/help/focus.md").items.isEmpty)
    }

    @Test func parsedDocumentCarriesIt() {
        #expect(DocumentParser.parse(doc("#focus", "", "- [ ] A #todo"), path: "notes.md").focusLine == 0)
        #expect(DocumentParser.parse(doc("- [ ] A #todo"), path: "notes.md").focusLine == nil)
    }

    @Test func addingGoesAfterTheFrontMatter() {
        let added = FileFocus.adding(to: post)
        #expect(added == doc("---", "title: \"Stew\"", "draft: true", "---", "", "#focus", "", "<!--", "Draft notes", "-->", "",
                             "Opening.", "", "## Method", "", "Brown the beef (#todo find time).", "", "## Serving", "", "Bowls."))
        #expect(added.flatMap(FileFocus.adding) == nil)
        #expect(FileFocus.adding(to: doc("# Plan", "", "- [ ] A")) == doc("#focus", "", "# Plan", "", "- [ ] A"))
    }

    @Test func removingPutsItBack() {
        #expect(FileFocus.adding(to: post).flatMap(FileFocus.removing) == post)
        #expect(FileFocus.removing(from: post) == nil)
        #expect(FileFocus.removing(from: doc("# Plan", "#focus", "- [ ] A")) == doc("# Plan", "- [ ] A"))
    }

    @Test func aTitlesFocusMakesThePostTheFocus() {
        #expect(FileFocus.line(in: MarkdownDocument(doc("---", "title: \"Sidebars, revisited #focus\"", "---", "Body"))) == 1)
        #expect(FileFocus.line(in: MarkdownDocument(doc("---", "title: 'Sidebars #focus'", "---"))) == 1)
        #expect(FileFocus.line(in: MarkdownDocument(doc("---", "title: Sidebars, revisited #focus", "---"))) == 1)
        #expect(FileFocus.line(in: MarkdownDocument(doc("+++", "title = \"#focus Sidebars\"", "+++"))) == 1)
        // The title's comes first, where there's a bare line too.
        #expect(FileFocus.line(in: MarkdownDocument(doc("---", "title: \"A #focus\"", "---", "", "#focus"))) == 1)
    }

    @Test func parsedDocumentSaysWhenItsTheTitle() {
        #expect(DocumentParser.parse(doc("---", "title: \"A #focus\"", "---", "- [ ] B #todo"), path: "p.md").titleFocus)
        #expect(!DocumentParser.parse(doc("---", "title: A", "---", "", "#focus"), path: "p.md").titleFocus)
    }

    @Test func onlyTheTitleCounts() {
        #expect(FileFocus.line(in: MarkdownDocument(doc("---", "title: Sidebars", "tags: [focus]", "---"))) == nil)
        #expect(FileFocus.line(in: MarkdownDocument(doc("---", "title: Sidebars", "summary: \"Ship it #focus\"", "---"))) == nil)
        #expect(FileFocus.line(in: MarkdownDocument(doc("---", "title: \"Sidebars #focused\"", "---"))) == nil)
        #expect(FileFocus.line(in: MarkdownDocument(doc("---", "title: \"See `#focus`\"", "---"))) == nil)
    }

    @Test func removingTakesItOutOfTheTitle() {
        #expect(FileFocus.removing(from: doc("---", "title: \"Sidebars, revisited #focus\"", "---", "Body"))
            == doc("---", "title: \"Sidebars, revisited\"", "---", "Body"))
        #expect(FileFocus.removing(from: doc("+++", "title = '#focus Sidebars'", "+++")) == doc("+++", "title = 'Sidebars'", "+++"))
        #expect(FileFocus.removing(from: doc("---", "title: Sidebars #focus", "---", "", "#focus", "", "Body"))
            == doc("---", "title: Sidebars", "---", "", "Body"))
        // Focus has nothing to add.
        #expect(FileFocus.adding(to: doc("---", "title: \"A #focus\"", "---")) == nil)
    }

    @Test func theTitleShowsWithoutIt() {
        #expect(PostFacts(FrontMatter(MarkdownDocument(doc("---", "title: \"Sidebars, revisited #focus\"", "---")))!)?.title
            == "Sidebars, revisited")
        #expect(PostFacts(FrontMatter(MarkdownDocument(doc("---", "title: \"#focus Sidebars\"", "---")))!)?.title == "Sidebars")
        #expect(PostFacts(FrontMatter(MarkdownDocument(doc("---", "title: \"#Focus\"", "draft: true", "---")))!)?.title == nil)
        #expect(FileFocus.displayTitle("Sidebars #todo") == "Sidebars #todo")
    }

    @Test func postTopIsAfterTheDraftNotes() {
        let once = NewTask.appending("- [ ] Pick a photo #todo", toPost: post, at: .top)
        #expect(once == doc("---", "title: \"Stew\"", "draft: true", "---", "", "<!--", "Draft notes", "-->", "",
                            "- [ ] Pick a photo #todo", "", "Opening.", "", "## Method", "", "Brown the beef (#todo find time).", "",
                            "## Serving", "", "Bowls."))
        // The next joins the list.
        let twice = once.flatMap { NewTask.appending("- [ ] Check salt #todo", toPost: $0, at: .top) }
        #expect(twice?.contains("- [ ] Pick a photo #todo\n- [ ] Check salt #todo\n\nOpening.") == true)
    }

    @Test func postTopIsAfterTheFocusLine() {
        let focused = FileFocus.adding(to: doc("---", "title: x", "---", "", "Opening."))!
        #expect(NewTask.appending("- [ ] A #todo", toPost: focused, at: .top)
            == doc("---", "title: x", "---", "", "#focus", "", "- [ ] A #todo", "", "Opening."))
    }

    @Test func aSectionTakesItAtItsEnd() {
        #expect(NewTask.appending("- [ ] Rest it #todo", toPost: post, at: .section("Method"))
            == doc("---", "title: \"Stew\"", "draft: true", "---", "", "<!--", "Draft notes", "-->", "", "Opening.",
                   "", "## Method", "", "Brown the beef (#todo find time).", "", "- [ ] Rest it #todo", "", "## Serving", "", "Bowls."))
        #expect(NewTask.appending("- [ ] Garnish #todo", toPost: post, at: .section("Serving"))?.hasSuffix("Bowls.\n\n- [ ] Garnish #todo\n") == true)
        #expect(NewTask.appending("- [ ] A #todo", toPost: post, at: .section("Gone")) == nil)
    }
}

@Suite struct TaskTextTests {
    /// An item on `line`, its `#todo`/`#todone` tags found wherever they sit,
    /// as the scanner does after a space, so the brackets can be tried
    /// whatever the tag rule says before them.
    private func item(_ line: String) -> Item {
        let units = Array(line.utf16)
        var tags = TagExtractor.tags(in: "")
        var at = 0
        while at < units.count {
            if units[at] == UInt16(UInt8(ascii: "#")) {
                var end = at + 1
                while end < units.count, let scalar = Unicode.Scalar(units[end]), TagExtractor.isTagScalar(scalar) { end += 1 }
                let raw = String(decoding: units[(at + 1)..<end], as: UTF16.self)
                if ["todo", "todone"].contains(raw) { tags.append(.init(raw: raw, range: at..<end)) }
                at = end
            } else {
                at += 1
            }
        }
        return Item(path: "post.md", line: 0, text: line, kind: .todo, status: .open, source: .taggedLine, form: .line,
                    tags: tags, inheritedTags: [], section: nil, childLines: [], block: nil,
                    anchor: Anchor(path: "post.md", text: line, heading: nil, neighbours: 0))
    }

    @Test func bracketsAreTheTask() {
        #expect(item("It's a .plan file (#todo link history), and a book (#todo find link).").taskText == "link history · find link")
        #expect(item("[#todo GAP: no statement yet]").taskText == "GAP: no statement yet")
        #expect(item("[#todone PERSONAL: muse]").taskText == "PERSONAL: muse")
    }

    @Test func otherwiseTheDisplayText() {
        let plain = item("- [ ] Pick a photo #todo")
        #expect(plain.taskText == plain.displayText)
    }
}

/// A `#` right after `(` or `[` starts a tag (the user, 2026-10-22, question 25).
@Suite struct BracketedTagTests {
    private func names(_ line: String) -> [String] { TagExtractor.tags(in: line).map(\.name) }

    @Test func afterAnOpeningBracket() {
        #expect(names("A book (#todo find link).") == ["todo"])
        #expect(names("[#todo GAP: no statement yet]") == ["todo"])
        #expect(names("Ship it (#p1)") == ["p1"])
    }

    @Test func numbersCodeAndLinkTargetsStillArent() {
        #expect(names("Fixed in (#123)").isEmpty)
        #expect(names("See `(#todo)`").isEmpty)
        #expect(names("[a link](https://x.test/#todo)").isEmpty)
        #expect(names("word#todo").isEmpty)
    }

    @Test func wikiLinksHoldNone() {
        #expect(names("See [[#Setup]] first #todo") == ["todo"])
        #expect(names("[[Note#Setup]]").isEmpty)
        #expect(names("[[#todo]]").isEmpty)
        #expect(names("[#todo GAP] and [[#Setup]]") == ["todo"])
        #expect(names("![[#Setup]] and ![[Note#Setup|#alias]]").isEmpty)
        #expect(names("[[Note#Setup|#alias]] #todo") == ["todo"])
        // Unclosed, it's text; in a code span, it opens nothing.
        #expect(names("[[#todo") == ["todo"])
        #expect(names("`[[` #todo ]]") == ["todo"])
    }

    @Test func aBracketedTaskIsAnItemThatReadsAsItsWords() {
        let items = TaggedLinesParser.parse(MarkdownDocument("It's a book (#todo find link), and a file (#todo link history)."),
                                            path: "post.md")
        #expect(items.count == 1)
        #expect(items.first?.kind == .todo)
        #expect(items.first?.taskText == "find link · link history")
    }
}
