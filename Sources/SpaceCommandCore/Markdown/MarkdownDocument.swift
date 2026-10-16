/// A Markdown file split into classified lines.
///
/// Tracks the two regions that never hold items: front-matter at the top of
/// the file (`---` YAML or `+++` TOML), and fenced code blocks. A fence opens
/// with three or more backticks or tildes at any indent and closes with a
/// run of the same character at least as long, so a ```` block can hold a
/// ``` example.
public struct MarkdownDocument: Sendable {
    public let lines: [MarkdownLine]
    /// Front-matter line range, delimiters included.
    public let frontMatterRange: Range<Int>?

    public init(_ text: String) {
        self.init(lines: TextLines(text).contents)
    }

    public init(lines texts: [String]) {
        let frontMatter = Self.frontMatterRange(texts)
        frontMatterRange = frontMatter

        var lines: [MarkdownLine] = []
        lines.reserveCapacity(texts.count)
        var fence: (character: Character, length: Int)?
        for (index, text) in texts.enumerated() {
            if let frontMatter, frontMatter.contains(index) {
                lines.append(MarkdownLine(index: index, text: text, region: .frontMatter))
                continue
            }
            if let open = fence {
                if let run = Self.fenceRun(text), run.character == open.character, run.length >= open.length, run.isBare {
                    fence = nil
                }
                lines.append(MarkdownLine(index: index, text: text, region: .code))
                continue
            }
            if let run = Self.fenceRun(text), run.character == "~" || !run.info.contains("`") {
                fence = (run.character, run.length)
                lines.append(MarkdownLine(index: index, text: text, region: .code))
                continue
            }
            lines.append(MarkdownLine(index: index, text: text, region: .body))
        }
        self.lines = lines
    }

    public var count: Int { lines.count }
    public subscript(index: Int) -> MarkdownLine { lines[index] }

    static func frontMatterRange(_ texts: [String]) -> Range<Int>? {
        guard let first = texts.first?.trimmingWhitespace(), first == "---" || first == "+++" else { return nil }
        for index in texts.indices.dropFirst() {
            let line = texts[index].trimmingWhitespace()
            if line == first || (first == "---" && line == "...") {
                return 0..<(index + 1)
            }
        }
        return nil
    }

    private struct FenceRun {
        let character: Character
        let length: Int
        let info: Substring
        var isBare: Bool { info.allSatisfy(\.isWhitespace) }
    }

    private static func fenceRun(_ text: String) -> FenceRun? {
        let trimmed = text.drop(while: { $0 == " " || $0 == "\t" })
        guard let character = trimmed.first, character == "`" || character == "~" else { return nil }
        let length = trimmed.prefix(while: { $0 == character }).count
        guard length >= 3 else { return nil }
        return FenceRun(character: character, length: length, info: trimmed.dropFirst(length))
    }
}
