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
        // A fence opened behind `> ` (a quote or callout) ends with the
        // quote, closed or not, so a quote can't swallow the rest of the file.
        var fence: (character: Character, length: Int, quoted: Bool)?
        for (index, text) in texts.enumerated() {
            if let frontMatter, frontMatter.contains(index) {
                lines.append(MarkdownLine(index: index, text: text, region: .frontMatter))
                continue
            }
            if let open = fence {
                let quoted = Self.isQuoted(text)
                if open.quoted && !quoted {
                    fence = nil
                } else {
                    if let run = Self.fenceRun(text), run.character == open.character, run.length >= open.length, run.isBare {
                        fence = nil
                    }
                    lines.append(MarkdownLine(index: index, text: text, region: .code))
                    continue
                }
            }
            if let run = Self.fenceRun(text), run.character == "~" || !run.info.contains("`") {
                fence = (run.character, run.length, Self.isQuoted(text))
                lines.append(MarkdownLine(index: index, text: text, region: .code))
                continue
            }
            lines.append(MarkdownLine(index: index, text: text, region: .body))
        }
        self.lines = lines
    }

    /// Lines already classified, as `Wrapping` rebuilds them.
    init(lines: [MarkdownLine], frontMatterRange: Range<Int>?) {
        self.lines = lines
        self.frontMatterRange = frontMatterRange
    }

    public var count: Int { lines.count }

    /// The file's title: its first heading, when that's a `#` one. A later
    /// `#` after other headings is a section, not the title, so its tags
    /// don't cover the lines above it.
    public var titleIndex: Int? {
        guard let first = lines.first(where: { $0.isBody && $0.heading != nil }), first.heading?.level == 1 else { return nil }
        return first.index
    }
    public subscript(index: Int) -> MarkdownLine { lines[index] }

    static func frontMatterRange(_ texts: [String]) -> Range<Int>? {
        guard let first = texts.first?.trimmingWhitespace(), first == "---" || first == "+++" else { return nil }
        for index in texts.indices.dropFirst() {
            let line = texts[index].trimmingWhitespace()
            if line == first || (first == "---" && line == "...") {
                // A file that opens with a thematic break and has another
                // further down isn't front matter: between `---` lines,
                // every unindented line is a YAML key, a list item or a comment.
                if first == "---", !texts[1..<index].allSatisfy(Self.readsAsYAML) { return nil }
                return 0..<(index + 1)
            }
        }
        return nil
    }

    private static func readsAsYAML(_ text: String) -> Bool {
        guard let first = text.first else { return true }
        if first == " " || first == "\t" || first == "#" || text.hasPrefix("- ") || text == "-" { return true }
        if text.trimmingWhitespace().isEmpty { return true }
        return text.contains(":")
    }

    private struct FenceRun {
        let character: Character
        let length: Int
        let info: Substring
        var isBare: Bool { info.allSatisfy(\.isWhitespace) }
    }

    /// Text behind `>` quote markers, as a quote or an Obsidian callout
    /// holds it: `> - [ ] Task`, `>> text`.
    static func unquoted(_ text: Substring) -> Substring {
        var rest = text.drop(while: { $0 == " " || $0 == "\t" })
        while rest.first == ">" {
            rest = rest.dropFirst()
            if rest.first == " " { rest = rest.dropFirst() }
        }
        return rest
    }

    static func isQuoted(_ text: String) -> Bool {
        text.drop(while: { $0 == " " || $0 == "\t" }).first == ">"
    }

    private static func fenceRun(_ text: String) -> FenceRun? {
        let trimmed = unquoted(Substring(text)).drop(while: { $0 == " " || $0 == "\t" })
        guard let character = trimmed.first, character == "`" || character == "~" else { return nil }
        let length = trimmed.prefix(while: { $0 == character }).count
        guard length >= 3 else { return nil }
        return FenceRun(character: character, length: length, info: trimmed.dropFirst(length))
    }
}
