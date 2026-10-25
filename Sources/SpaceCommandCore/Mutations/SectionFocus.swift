/// One section of a file as the focus: `#focus` on its heading
/// (docs/design/focus.md, Focus a block, questions 49–52). The section runs
/// to the next heading of its level or higher, so it holds its
/// subsections. The card shows the block, not one of its tasks, and the
/// tick that leaves it nothing open takes the `#focus` off the heading.
public enum SectionFocus {
    /// A body heading, as the index keeps it: where it is, its label (tags
    /// left out, as a section's title is), and whether it's the focus.
    public struct Heading: Codable, Equatable, Sendable {
        /// Zero-based.
        public var line: Int
        public var level: Int
        public var title: String
        public var focus: Bool
        /// The line after its section's last.
        public var end: Int

        public init(line: Int, level: Int, title: String, focus: Bool, end: Int) {
            self.line = line
            self.level = level
            self.title = title
            self.focus = focus
            self.end = end
        }

        public func contains(_ line: Int) -> Bool { line > self.line && line < end }
    }

    /// Every body heading in the file, in order.
    public static func headings(in document: MarkdownDocument) -> [Heading] {
        let found = document.lines.compactMap { line -> (index: Int, level: Int, title: String, focus: Bool)? in
            guard line.isBody, let heading = line.heading else { return nil }
            return (line.index, heading.level, ItemText.label(heading.text), line.tags.contains { $0.role == .focus })
        }
        return found.enumerated().map { at, heading in
            let end = found[(at + 1)...].first { $0.level <= heading.level }?.index ?? document.count
            return Heading(line: heading.index, level: heading.level, title: heading.title, focus: heading.focus, end: end)
        }
    }

    /// The heading titled `title` nearest above `line` (on it, for a tagged
    /// heading), so a section is found again after the file has moved.
    static func heading(_ title: String, near line: Int, in document: MarkdownDocument) -> Heading? {
        let named = headings(in: document).filter { $0.title == title }
        return named.last { $0.line <= line } ?? named.first
    }

    /// The text with `#focus` at the end of the heading's line, as you'd
    /// type it. Nil when the heading's gone or is the focus already.
    public static func adding(to text: String, heading title: String, near line: Int) -> String? {
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        guard let heading = heading(title, near: line, in: document), !heading.focus else { return nil }
        var written = lines[heading.line]
        while written.last?.isWhitespace == true { written.removeLast() }
        lines[heading.line] = written + " #focus"
        return lines.text
    }

    /// The text without the heading's `#focus`. Nil when it hasn't one.
    public static func removing(from text: String, heading title: String, near line: Int) -> String? {
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        guard let heading = heading(title, near: line, in: document), heading.focus,
              let tag = document[heading.line].tags.first(where: { $0.role == .focus }) else { return nil }
        lines[heading.line] = FileFocus.cutting(tag.range, from: lines[heading.line])
        return lines.text
    }

    /// After a tick: the text without `#focus` on each focused heading whose
    /// section has no open task left, so the same write ends it.
    public static func finishing(_ text: String, path: String) -> String {
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        let items = DocumentParser.parse(document, path: path, format: TaskFormat.resolve(path: path, custom: [], off: [])).items
        for heading in headings(in: document).reversed() where heading.focus {
            guard !items.contains(where: { heading.contains($0.line) && isOpenTask($0) }),
                  let tag = document[heading.line].tags.first(where: { $0.role == .focus }) else { continue }
            lines[heading.line] = FileFocus.cutting(tag.range, from: lines[heading.line])
        }
        return lines.text
    }

    /// A task a block's focus waits on: open, not snoozed, not a heading; in
    /// a test file, one not yet run, so a block of tests ends once every
    /// test in it has run (failed ones included).
    public static func isOpenTask(_ item: Item) -> Bool {
        guard item.kind == .todo || item.kind == .bug, !item.isSnoozed, item.source != .taggedHeading else { return false }
        if let state = item.testState { return state == .notRun }
        return !item.isDone
    }
}
