/// Wrapped lines, read as Markdown reads them (docs/design/tasks.md ›
/// Wrapped lines, decided 2026-12-12): a line indented under a list item,
/// or under a tagged paragraph line, carries it on, until a blank line, a
/// heading, a list item, a code fence or a line at the item's own indent or
/// shallower.
///
/// Unlike CommonMark, a line at the item's own indent never joins (no lazy
/// continuation), so tagged lines stacked without blank lines between them
/// stay separate items.
enum Wrapping {
    /// The document with each wrapped item's lines joined onto its first
    /// line with a space, its other lines left blank so every index stays
    /// where it was; and, for each joined line, the lines that carried it on.
    /// The same document, unchanged, when nothing wraps.
    ///
    /// In a test file (`resultNotes`), an indented `Result:` line under a
    /// test is its note, read by New Round, not more of its name.
    static func join(_ document: MarkdownDocument, resultNotes: Bool = false)
        -> (document: MarkdownDocument, continuations: [Int: Range<Int>]) {
        let lines = document.lines
        var continuations: [Int: Range<Int>] = [:]
        var index = 0
        while index < lines.count {
            let head = lines[index]
            index += 1
            guard let indent = headIndent(head) else { continue }
            var end = index
            while end < lines.count, continues(lines[end], under: indent),
                  !resultNotes || !isResultNote(lines[end].text) { end += 1 }
            if end > index {
                continuations[head.index] = index..<end
                index = end
            }
        }
        guard !continuations.isEmpty else { return (document, [:]) }

        var joined = lines
        for (head, range) in continuations {
            var text = lines[head].text.trimmingTrailingWhitespace()
            for line in range {
                text += " " + lines[line].text.trimmingWhitespace()
                joined[line] = MarkdownLine(index: line, text: "", region: .body)
            }
            joined[head] = MarkdownLine(index: head, text: text, region: .body)
        }
        return (MarkdownDocument(lines: joined, frontMatterRange: document.frontMatterRange), continuations)
    }

    /// The indent a line's carrying lines must go past, when it can be
    /// carried on: any list item, or a paragraph line with a kind tag or a
    /// TODO mark. Quoted lines aren't joined.
    static func headIndent(_ line: MarkdownLine) -> Int? {
        guard line.isBody, line.heading == nil, !line.isBlank, !MarkdownDocument.isQuoted(line.text) else { return nil }
        if let listItem = line.listItem { return listItem.indent }
        let carries = TodoMarker.isMarked(line) || line.tags.contains { tag in
            switch tag.role {
            case .todo, .todone, .idea, .principle, .triage: true
            default: false
            }
        }
        return carries ? leadingIndent(line.text) : nil
    }

    static func continues(_ line: MarkdownLine, under indent: Int) -> Bool {
        guard line.isBody, line.heading == nil, line.listItem == nil, !line.isBlank,
              !MarkdownDocument.isQuoted(line.text), leadingIndent(line.text) > indent else { return false }
        // A run of `-`, `=`, `*` or `_` is a rule or a heading's underline,
        // never more words.
        return !line.text.allSatisfy { "-=*_ \t".contains($0) }
    }

    static func isResultNote(_ text: String) -> Bool {
        text.drop { $0 == " " || $0 == "\t" }.hasPrefix("Result:")
    }

    /// Leading whitespace in columns, a tab counting as four, as a list
    /// item's indent is measured.
    static func leadingIndent(_ text: String) -> Int {
        var columns = 0
        for character in text {
            if character == " " { columns += 1 } else if character == "\t" { columns += 4 } else { break }
        }
        return columns
    }
}
