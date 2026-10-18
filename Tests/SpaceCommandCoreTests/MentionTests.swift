import Testing
@testable import SpaceCommandCore

@Suite struct MentionTests {
    @Test(arguments: [
        ("Ask @sarah about the oven #todo", ["sarah"]),
        ("Waiting on @dev.ops and (@Kim)", ["dev.ops", "Kim"]),
        ("Ping @mx.", ["mx"]),
        ("@lead starts the line", ["lead"]),
        ("Mail bruce@example.com", []),
        ("See https://x.com/@someone", []),
        ("Due @2026-10-17 or @today, @Tomorrow, @yesterday", []),
        ("Run `git log @alice` first", []),
        ("A lone @ sign", []),
    ])
    func handles(_ line: String, _ expected: [String]) {
        #expect(MentionExtractor.mentions(in: line) == expected)
    }

    @Test func rangesAreUTF16AndIncludeTheAt() {
        let line = "Café with @Zoë."
        let match = MentionExtractor.matches(in: line)
        #expect(match.map(\.handle) == ["Zoë"])
        let utf16 = Array(line.utf16)
        #expect(String(decoding: utf16[match[0].range], as: UTF16.self) == "@Zoë")
    }

    @Test func anItemNamesEachHandleOnce() throws {
        let file = TaggedLinesParser.parse(MarkdownDocument("- [ ] Ask @sarah, then @Sarah again #todo\n"), path: "a.md")
        #expect(try #require(file.first).mentions == ["sarah"])
    }
}
