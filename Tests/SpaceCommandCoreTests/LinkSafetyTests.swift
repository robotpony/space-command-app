import Testing
@testable import SpaceCommandCore

/// Tags in an image's alt text or a link's target are never items, as in
/// code; a link's text still counts.
@Suite struct LinkSafetyTests {
    @Test func linksAndImagesFixture() throws {
        let items = parse(try Fixture.text("links-and-images.md"), path: "links.md")
        #expect(items.map { "\($0.lineNumber) \($0.kind.rawValue) \($0.summary)" } == [
            "7 todo An escaped \\[bracket #todo\\] is plain text, so this line is a task.",
            "8 todo [Write the #todo text of a link](https://example.com/#anchor) counts.",
            "10 idea A link [to `code #todo`](url) keeps code safe, and #idea outside counts.",
            "11 todo A checkbox with a [link](https://example.com/#todo) #todo",
        ])
    }

    @Test func tagsInAltTextAndTargetsAreSkipped() {
        #expect(TagExtractor.tags(in: "![a #todo](x.png)").isEmpty)
        #expect(TagExtractor.tags(in: "[text](url \"title #todo\")").isEmpty)
        #expect(TagExtractor.tags(in: "[a #todo](url)").map(\.raw) == ["todo"])
        #expect(TagExtractor.tags(in: "[a #todo] #idea").map(\.raw) == ["todo", "idea"])
    }

    @Test func mentionsInTargetsAreSkipped() {
        #expect(MentionExtractor.mentions(in: "![ask @kim](x.png) [mail](mailto: @sam) @lee") == ["lee"])
    }
}
