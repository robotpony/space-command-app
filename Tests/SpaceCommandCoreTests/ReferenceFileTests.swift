import Testing
@testable import SpaceCommandCore

@Suite struct ReferenceFileTests {
    @Test func sectionsAreItems() {
        let text = "# References\n\nIntro.\n\n## Agents\n\n- claude\n- codex\n\n## Port\n\n```\n## not a heading\n1313\n```\n"
        let items = ReferenceFile.items(in: text)
        #expect(items.map(\.title) == ["Agents", "Port"])
        #expect(items[0].text == "- claude\n- codex")
        #expect(items[1].text == "```\n## not a heading\n1313\n```")
        #expect(items.map(\.line) == [4, 9])
    }

    @Test func savingAppendsASection() {
        #expect(ReferenceFile.newFile(title: "Agents", text: "- claude\n") == "# References\n\n## Agents\n\n- claude\n")
        #expect(ReferenceFile.appending(title: "Port", text: "1313", to: "# References\n\n## Agents\n\n- claude\n\n\n")
            == "# References\n\n## Agents\n\n- claude\n\n## Port\n\n1313\n")
        #expect(ReferenceFile.appending(title: "A", text: "x", to: "") == "## A\n\nx\n")
        // Headings in the text would split it, so it's fenced.
        #expect(ReferenceFile.section(title: "Notes", text: "# Title\nbody") == "## Notes\n\n````\n# Title\nbody\n````\n")
        #expect(ReferenceFile.items(in: ReferenceFile.newFile(title: "Notes", text: "# Title\nbody")).first?.text == "````\n# Title\nbody\n````")
    }

    @Test func aNewerSectionReplacesTheOldInPlace() {
        let text = "# References\n\n## Port\n\n1313\n\n## Agent map\n\n␣⌘ Agents · a · 2026-10-25\nold\n\n\n## Last\n\nz\n"
        let isMap: (ReferenceFile.Item) -> Bool = { $0.text.hasPrefix("␣⌘ Agents") }
        #expect(ReferenceFile.replacing(title: "Agent map", text: "␣⌘ Agents · a · 2026-10-26\nnew\n", in: text, where: isMap)
            == "# References\n\n## Port\n\n1313\n\n## Agent map\n\n␣⌘ Agents · a · 2026-10-26\nnew\n\n## Last\n\nz\n")
        // The last section, with or without a final newline.
        let last = "## Port\n\n1313\n\n## Agent map\n\n␣⌘ Agents · a · 2026-10-25\nold"
        #expect(ReferenceFile.replacing(title: "Map", text: "␣⌘ Agents · b\nnew", in: last, where: isMap)
            == "## Port\n\n1313\n\n## Map\n\n␣⌘ Agents · b\nnew\n")
        #expect(ReferenceFile.replacing(title: "Map", text: "x", in: "## Port\n\n1313\n", where: isMap) == nil)
    }

    @Test func defaultTitles() {
        #expect(ReferenceFile.defaultTitle(for: "\n**Agents** to try\nmore") == "Agents to try")
        #expect(ReferenceFile.defaultTitle(for: String(repeating: "word ", count: 20)).hasSuffix("…"))
    }
}
