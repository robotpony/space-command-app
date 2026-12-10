import Testing
@testable import SpaceCommandCore

/// Tags on a line, and the checks built on them (CR-28).
@Suite struct TagGuardTests {
    @Test func aLineWithoutAHashHasNoTags() {
        #expect(TagExtractor.tags(in: "plain prose, no tags at all").isEmpty)
        #expect(TagExtractor.tags(in: "").isEmpty)
        #expect(TagExtractor.tags(in: "issue #123 and #todo").map(\.raw) == ["todo"])
    }

    @Test func struckThroughLooksPastTrailingTags() {
        #expect(ItemText.isStruckThrough(content: "~~ship it~~ #todo #p1"))
        #expect(ItemText.isStruckThrough(content: "  ~~ship it~~"))
        #expect(!ItemText.isStruckThrough(content: "ship it #todo"))
        #expect(!ItemText.isStruckThrough(content: "~~ship~~ it #todo"))
        #expect(!ItemText.isStruckThrough(content: "~~~~"))
    }
}
