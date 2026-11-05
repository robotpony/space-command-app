import Testing
@testable import SpaceCommandCore

/// A note's title and draft state, for Posts (questions 65–66).
@Suite struct NoteFactsTests {
    private func facts(_ lines: String...) -> NoteFacts? {
        DocumentParser.parse(lines.joined(separator: "\n") + "\n", path: "notes/stew.md").note
    }

    @Test func workingOnMakesADraft() {
        #expect(facts("---", "working_on: the rye section", "---", "", "Text.") == NoteFacts(draft: true, note: "the rye section"))
    }

    @Test func draftTrueMakesADraft() {
        #expect(facts("---", "title: Stew", "draft: true", "---") == NoteFacts(title: "Stew", draft: true))
        #expect(facts("---", "title: Stew", "draft: false", "---") == NoteFacts(title: "Stew"))
    }

    /// `#draft` at file level: on the title heading, or a bare tag line.
    @Test func aFileLevelDraftTagMakesADraft() {
        #expect(facts("# Starters #draft", "", "Text.") == NoteFacts(title: "Starters", draft: true, draftTag: true))
        #expect(facts("Some prose.", "", "#draft #p2", "", "More.") == NoteFacts(draft: true, draftTag: true))
    }

    /// In prose, a list or a section's heading, it's only a tag.
    @Test func aDraftTagElsewhereIsNot() {
        #expect(facts("Not a #draft yet.") == nil)
        #expect(facts("- #draft") == nil)
        #expect(facts("# Starters", "", "## Rye #draft") == NoteFacts(title: "Starters"))
    }

    @Test func theTitleIsTheFrontMattersThenTheHeading() {
        #expect(facts("---", "title: \"Stew #focus\"", "---", "", "# Other") == NoteFacts(title: "Stew"))
        #expect(facts("Intro.", "", "# Chapter 4 · Starters") == NoteFacts(title: "Chapter 4 · Starters"))
        #expect(facts("## Only a section") == nil)
        #expect(facts("```", "# not a heading", "```") == nil)
    }
}
