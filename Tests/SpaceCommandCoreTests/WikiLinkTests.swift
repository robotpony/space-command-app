import Testing
@testable import SpaceCommandCore

@Suite struct WikiLinkTests {
    typealias Span = InlineMarkdown.Span

    @Test func aWikiLinkShowsItsNote() {
        #expect(InlineMarkdown.spans("work on comic tools again [[robotpony2]]") ==
                [Span("work on comic tools again "), Span("robotpony2", wiki: "robotpony2")])
    }

    @Test func anAliasOrHeadingShowsInstead() {
        #expect(InlineMarkdown.spans("see [[robotpony2|the comic]]") == [Span("see "), Span("the comic", wiki: "robotpony2")])
        #expect(InlineMarkdown.spans("[[robotpony2#Tools]] next") ==
                [Span("robotpony2 › Tools", wiki: "robotpony2"), Span(" next")])
        #expect(InlineMarkdown.spans("[[Projects/robotpony2]]") == [Span("robotpony2", wiki: "Projects/robotpony2")])
        // A heading in the same note has nothing to open.
        #expect(InlineMarkdown.spans("[[#Setup]]") == [Span("Setup")])
    }

    @Test func anEmbedIsHidden() {
        #expect(InlineMarkdown.spans("sketch ![[board.png]] here") == [Span("sketch here")])
        #expect(InlineMarkdown.spans("![[board.png]] first") == [Span("first")])
    }

    @Test func unclosedOrEmptyStaysAsTyped() {
        #expect(InlineMarkdown.spans("a [[note without end") == [Span("a [[note without end")])
        #expect(InlineMarkdown.spans("empty [[]] pair") == [Span("empty [[]] pair")])
        #expect(InlineMarkdown.spans("`[[code]]` stays") == [Span("[[code]]", code: true), Span(" stays")])
    }

    @Test func styledAroundIt() {
        #expect(InlineMarkdown.spans("**read [[note]]**") == [Span("read ", bold: true), Span("note", bold: true, wiki: "note")])
    }

    static let paths = ["Projects/robotpony2.md", "Daily/2026-10-19.md", "a/Ideas.md", "b/Ideas.md", "notes.txt",
                        "Archive/Old Note.markdown"]

    @Test func resolvesByNameIgnoringCase() {
        #expect(WikiLink.resolve("robotpony2", among: Self.paths) == "Projects/robotpony2.md")
        #expect(WikiLink.resolve("RobotPony2", among: Self.paths) == "Projects/robotpony2.md")
        #expect(WikiLink.resolve("robotpony2.md", among: Self.paths) == "Projects/robotpony2.md")
        #expect(WikiLink.resolve("Old Note", among: Self.paths) == "Archive/Old Note.markdown")
    }

    @Test func neverGuesses() {
        // Two notes share the name, so neither is picked.
        #expect(WikiLink.resolve("Ideas", among: Self.paths) == nil)
        #expect(WikiLink.resolve("a/Ideas", among: Self.paths) == "a/Ideas.md")
        #expect(WikiLink.resolve("missing", among: Self.paths) == nil)
        // Only notes: a text file of the name isn't one.
        #expect(WikiLink.resolve("notes", among: Self.paths) == nil)
    }
}
