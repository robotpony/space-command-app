import Testing
@testable import SpaceCommandCore

@Suite struct TextLinesTests {
    @Test(arguments: [
        "",
        "one",
        "one\n",
        "one\ntwo",
        "one\r\ntwo\r\n",
        "one\rtwo\r",
        "mixed\r\nendings\nhere\r",
        "\u{FEFF}# BOM\r\n- [ ] task\r\n",
        "\n\n\n",
        "emoji 👩‍💻\nand é\n",
    ])
    func roundTrips(_ text: String) {
        #expect(TextLines(text).text == text)
    }

    @Test func bomIsHeldApart() {
        let lines = TextLines("\u{FEFF}# Title\n")
        #expect(lines.hasBOM)
        #expect(lines[0] == "# Title")
    }

    @Test func dominantNewline() {
        #expect(TextLines("a\r\nb\r\nc\n").newline == "\r\n")
        #expect(TextLines("a").newline == "\n")
    }

    @Test func replaceUsesTheFilesNewlineAndKeepsAMissingFinalOne() {
        var lines = TextLines("a\r\nb")
        lines.replace(1..<2, with: ["b", "c"])
        #expect(lines.text == "a\r\nb\r\nc")
    }

    @Test func moveKeepsTheEnding() {
        var lines = TextLines("a\nb\nc")
        lines.move(2..<3, to: 0)
        #expect(lines.text == "c\na\nb")
    }
}

@Suite struct TagExtractorTests {
    func names(_ line: String) -> [String] { TagExtractor.tags(in: line).map(\.raw) }

    @Test func findsTagsAsWritten() {
        #expect(names("Fix it #todo #P1 #space-command") == ["todo", "P1", "space-command"])
        #expect(names("#todo at the start") == ["todo"])
        #expect(names("nested #area/sub-area tag") == ["area/sub-area"])
        #expect(names("stops at punctuation #todo: and #idea.") == ["todo", "idea"])
        #expect(names("unicode #café") == ["café"])
    }

    @Test func rangesCoverTheHash() {
        let tag = TagExtractor.tags(in: "é #todo")[0]
        #expect(tag.range == 2..<7)
    }

    @Test func skipsInlineCode() {
        #expect(names("`#todo` is not a tag") == [])
        #expect(names("``a #todo with `ticks` `` and #real") == ["real"])
        #expect(names("an unclosed ` backtick #todo") == ["todo"])
        #expect(names("`one` #todo `two`") == ["todo"])
    }

    @Test func skipsThingsThatArentTags() {
        #expect(names("issue #123") == [])
        #expect(names("https://example.com/page#todo") == [])
        #expect(names("[[Note#Heading]]") == [])
        #expect(names("### Heading") == [])
        #expect(names("C# and F#") == [])
        #expect(names(#"escaped \#todo"#) == [])
        #expect(names("# ") == [])
    }

    @Test func rolesAreCaseInsensitive() {
        let roles = TagExtractor.tags(in: "#TODO #Todos #todone #IDEA #ideation #principles #future #p4 #p5")
            .map(\.role)
        #expect(roles == [.todo, .todo, .todone, .idea, .idea, .principle, .snooze, .priority(.p4), .category])
    }
}

@Suite struct MarkdownDocumentTests {
    @Test func fencesHideEverythingInside() {
        let document = MarkdownDocument(doc(
            "before #todo",
            "```swift",
            "let x = 1 // #todo",
            "```",
            "~~~~",
            "```",
            "still inside #todo",
            "~~~~",
            "after #todo"))
        #expect(document.lines.map(\.region) == [.body, .code, .code, .code, .code, .code, .code, .code, .body])
        #expect(document.lines.filter { !$0.tags.isEmpty }.map(\.index) == [0, 8])
    }

    @Test func indentedFenceInsideAList() {
        let document = MarkdownDocument(doc("- item", "    ```", "    #todo", "    ```", "#todo"))
        #expect(document[2].region == .code)
        #expect(document[4].region == .body)
    }

    @Test func frontMatterIsNotBody() {
        let document = MarkdownDocument(doc("---", "tags: [todo]", "---", "# Title"))
        #expect(document.frontMatterRange == 0..<3)
        #expect(document[1].tags.isEmpty)
        #expect(document[3].heading?.text == "Title")
    }

    @Test func dashesLaterInTheFileArentFrontMatter() {
        let document = MarkdownDocument(doc("# Title", "---", "text #todo", "---"))
        #expect(document.frontMatterRange == nil)
        #expect(document[2].tags.count == 1)
    }

    @Test func aFileOpeningWithAThematicBreakIsntFrontMatter() {
        // (review 2026-12-08)
        let breaks = MarkdownDocument(doc("---", "- Buy milk #todo", "Some prose here.", "---", "More"))
        #expect(breaks.frontMatterRange == nil)
        #expect(breaks[1].tags.count == 1)
        let yaml = MarkdownDocument(doc("---", "title: Hello", "tags:", "  - one", "- two", "# a comment", "", "---", "Body"))
        #expect(yaml.frontMatterRange == 0..<8)
        #expect(MarkdownDocument(doc("---", "---", "Body")).frontMatterRange == 0..<2)
    }

    @Test func headings() {
        #expect(MarkdownLine.parseHeading("### Title #todo")?.level == 3)
        #expect(MarkdownLine.parseHeading("## Closed ##")?.text == "Closed")
        #expect(MarkdownLine.parseHeading("#todo not a heading") == nil)
        #expect(MarkdownLine.parseHeading("####### seven") == nil)
        #expect(MarkdownLine.parseHeading("    # indented code") == nil)
    }

    @Test func listItems() throws {
        let checked = try #require(MarkdownLine.parseListItem("  - [X] done"))
        #expect(checked.indent == 2)
        #expect(checked.checkbox == .done)
        let ordered = try #require(MarkdownLine.parseListItem("12. [ ] numbered"))
        #expect(ordered.ordered)
        #expect(ordered.checkbox == .open)
        #expect(MarkdownLine.parseListItem("* [/] in progress")?.checkbox == .other("/"))
        #expect(MarkdownLine.parseListItem("- [-] cancelled")?.checkbox?.isDone == true)
        #expect(MarkdownLine.parseListItem("-not a list") == nil)
        #expect(MarkdownLine.parseListItem("- [link](x) is not a box")?.checkbox == nil)
    }
}
