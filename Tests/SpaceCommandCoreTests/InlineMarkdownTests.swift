import Testing
@testable import SpaceCommandCore

@Suite struct InlineMarkdownTests {
    typealias Span = InlineMarkdown.Span

    @Test func boldItalicAndCodeLoseTheirMarkers() {
        #expect(InlineMarkdown.spans("**Rows show raw Markdown** (today)") ==
                [Span("Rows show raw Markdown", bold: true), Span(" (today)")])
        #expect(InlineMarkdown.spans("reading `BUGS.md`'s Open section") ==
                [Span("reading "), Span("BUGS.md", code: true), Span("'s Open section")])
        #expect(InlineMarkdown.spans("an *aside* and _another_") ==
                [Span("an "), Span("aside", italic: true), Span(" and "), Span("another", italic: true)])
        #expect(InlineMarkdown.spans("__strong__") == [Span("strong", bold: true)])
    }

    @Test func nestedSpans() {
        #expect(InlineMarkdown.spans("**fix `a.md` *now* please**") ==
                [Span("fix ", bold: true), Span("a.md", bold: true, code: true), Span(" ", bold: true),
                 Span("now", bold: true, italic: true), Span(" please", bold: true)])
    }

    @Test func plainTextStaysAsTyped() {
        #expect(InlineMarkdown.spans("snake_case_name stays") == [Span("snake_case_name stays")])
        #expect(InlineMarkdown.spans("2 * 3 * 4") == [Span("2 * 3 * 4")])
        #expect(InlineMarkdown.spans("an **unclosed bold") == [Span("an **unclosed bold")])
        #expect(InlineMarkdown.spans("a lone ` backtick") == [Span("a lone ` backtick")])
        #expect(InlineMarkdown.spans("~~struck~~ stays") == [Span("~~struck~~ stays")])
        #expect(InlineMarkdown.spans("escaped \\*stars\\*") == [Span("escaped *stars*")])
        #expect(InlineMarkdown.spans("") == [])
    }

    @Test func markersInsideCodeDontClose() {
        #expect(InlineMarkdown.spans("*see `a*b` here*") ==
                [Span("see ", italic: true), Span("a*b", italic: true, code: true), Span(" here", italic: true)])
    }

    @Test func linksShowTheirText() {
        #expect(InlineMarkdown.spans("Lentils: [Coconut lentils](http://localhost:1313/recipes/coconut-lentils/) (1:3)") == [
            Span("Lentils: "), Span("Coconut lentils", link: "http://localhost:1313/recipes/coconut-lentils/"), Span(" (1:3)"),
        ])
        #expect(InlineMarkdown.spans("[**bold** link](https://a.b)") == [
            Span("bold", bold: true, link: "https://a.b"), Span(" link", link: "https://a.b"),
        ])
        #expect(InlineMarkdown.spans("see <https://a.b/c> now") == [Span("see "), Span("https://a.b/c", link: "https://a.b/c"), Span(" now")])
        #expect(InlineMarkdown.spans("at https://a.b/c, then") == [Span("at "), Span("https://a.b/c", link: "https://a.b/c"), Span(", then")])
        #expect(InlineMarkdown.spans("not [a link] (here) or `[x](y)`") == [Span("not [a link] (here) or "), Span("[x](y)", code: true)])
    }

    /// A row opens only web and mail links; a scanned file's other links show
    /// their text and open nothing, whatever the text claims.
    @Test(arguments: [
        ("https://example.com/a?b=c", true), ("http://localhost:1313/recipes/", true), ("HTTPS://Example.com", true),
        ("mailto:someone@example.com", true),
        ("file:///Users/someone/Downloads/setup.command", false), ("file://localhost/etc/passwd", false),
        ("smb://server/share", false), ("afp://server/share", false), ("vscode://file/tmp/x", false),
        ("x-apple.systempreferences:com.apple.preference.security", false), ("javascript:alert%281%29", false),
        ("ftp://example.com/x", false), ("ssh://example.com", false), ("tel:5551234", false),
        ("docs/notes.md", false), ("/Applications/Calculator.app", false), ("https://", false), ("mailto:", false),
        ("", false),
    ])
    func onlyWebAndMailLinksOpen(link: String, opens: Bool) {
        #expect((InlineMarkdown.openable(link) != nil) == opens)
        // The span keeps what was written; the row decides what opens.
        let spans = InlineMarkdown.spans("see [setup](\(link)) now")
        if !link.isEmpty, spans.count == 3 { #expect(spans[1].link == link && spans[1].text == "setup") }
    }
}
