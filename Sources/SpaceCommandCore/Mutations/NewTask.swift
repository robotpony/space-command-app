/// A task typed into the panel, written as a new line in a task file
/// (docs/design/tasks.md, Adding a task).
public enum NewTask {
    /// Where in a file with `##` sections the line goes.
    public enum Placement: Hashable, Sendable, Codable {
        /// Before the first `##`, after any title or front matter.
        case top
        /// In the `##` section with this heading text.
        case section(String)
        /// Under a tagged heading, found by the line as written; `line` is
        /// where it was, which settles between two that read the same.
        case heading(line: Int, text: String)
    }

    /// `- [ ] text #todo`, from what was typed. Tags stay as typed, so
    /// `#p1` is written as a tag; `#todo` is added unless the text already
    /// says what it is, or `tagged` is false because it goes under a tagged
    /// heading. Nil when there's nothing but whitespace.
    public static func line(_ typed: String, tagged: Bool = true) -> String? {
        let text = typed.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingWhitespace()
        guard !text.isEmpty else { return nil }
        guard tagged else { return "- [ ] " + text }
        let kinds: [TagRole] = [.todo, .todone, .idea, .principle]
        let named = TagExtractor.tags(in: text).contains { kinds.contains($0.role) }
        return "- [ ] " + text + (named ? "" : " #todo")
    }

    /// Whether a file keeps its tasks as checkboxes: it has one outside code,
    /// or has no `#todo` lines to follow either. Fenced examples don't count,
    /// as they don't for the scanner.
    public static func usesCheckboxes(_ text: String) -> Bool {
        let body = MarkdownDocument(text).lines.filter(\.isBody).map { $0.text.trimmingWhitespace() }
        let boxed = body.contains { $0.hasPrefix("- [ ] ") || $0.hasPrefix("- [x] ") || $0.hasPrefix("- [X] ") }
        return boxed || !body.contains { TagExtractor.tags(in: $0).contains { $0.role == .todo } }
    }

    /// The file's `##` headings, in file order: the sections a task can go to.
    public static func sections(in text: String) -> [String] {
        MarkdownDocument(text).lines.compactMap { line in
            line.isBody && line.heading?.level == 2 ? line.heading?.text : nil
        }
    }

    /// The `##` heading, as written, that a plan's phase of this name
    /// comes from: its label is the heading less its tags.
    public static func section(forPhase name: String, in text: String) -> String? {
        sections(in: text).first { ItemText.label($0) == name }
    }

    /// The text with `line` added. A file with `##` sections takes it where
    /// `placement` says: in a section, after its last open task, or right
    /// under the heading when it has none; at the top, after the last open
    /// task before the first `##`, or right after the title or front
    /// matter. A file without sections takes it after its last open task,
    /// so it joins the list rather than landing under a closing "Done", or
    /// at the end. A tagged heading takes it the way a section does, in any
    /// file. Line endings, the BOM and a missing final newline are kept.
    /// Nil when the section or heading isn't there any more.
    public static func appending(_ line: String, to text: String, at placement: Placement = .top) -> String? {
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        let headings = document.lines.filter { $0.isBody && $0.heading?.level == 2 }
        // Where it joins a list, the list's own spacing stands.
        let region: Range<Int>
        let otherwise: Int
        switch placement {
        case .heading(let at, let written):
            let found = at < document.count && document[at].isBody && document[at].text == written
                ? document[at]
                : SectionFocus.nearest(document.lines.filter { $0.isBody && $0.heading != nil && $0.text == written },
                                       to: at, at: \.index)
            guard let heading = found, let level = heading.heading?.level else { return nil }
            region = (heading.index + 1)..<sectionEnd(document, after: heading.index, level: level)
            otherwise = heading.index + 1
        case _ where headings.isEmpty:
            region = 0..<document.count
            otherwise = document.lines.last(where: { !$0.isBlank }).map { $0.index + 1 } ?? 0
        case .top:
            region = 0..<headings[0].index
            otherwise = afterTitle(document, before: headings[0].index)
        case .section(let name):
            guard let heading = headings.first(where: { $0.heading?.text == name }) else { return nil }
            region = (heading.index + 1)..<sectionEnd(document, after: heading.index, level: 2)
            otherwise = heading.index + 1
        }
        if let at = afterLastOpenTask(document, in: region) {
            lines.replace(at..<at, with: [line])
        } else {
            lines.replace(otherwise..<otherwise, with: spaced(line, at: otherwise, in: document))
        }
        return lines.text
    }

    /// The next heading at `level` or above, or the end.
    private static func sectionEnd(_ document: MarkdownDocument, after index: Int, level: Int) -> Int {
        document.lines[(index + 1)...].first { $0.isBody && ($0.heading?.level ?? 7) <= level }?.index ?? document.count
    }

    /// The line after the last open top-level task in `range`, and the
    /// indented lines that continue it. Nil when there's no open task.
    private static func afterLastOpenTask(_ document: MarkdownDocument, in range: Range<Int>) -> Int? {
        guard let last = document.lines[range].last(where: { line in
            line.isBody && line.listItem.map { $0.indent == 0 && $0.checkbox?.isDone == false } ?? false
        }) else { return nil }
        var end = last.index + 1
        var scan = end
        while scan < range.upperBound {
            let next = document[scan]
            if next.isBlank { scan += 1; continue }
            guard next.text.first?.isWhitespace == true else { break }
            scan += 1
            end = scan
        }
        return end
    }

    /// Past the front matter and a `#` title, when they come first.
    private static func afterTitle(_ document: MarkdownDocument, before end: Int) -> Int {
        var at = document.frontMatterRange?.upperBound ?? 0
        if let title = document.lines[at..<end].first(where: { !$0.isBlank }), title.heading?.level == 1 {
            at = title.index + 1
        }
        return at
    }

    /// The line, with a blank line apart from any neighbour that isn't a
    /// list item or blank, so it doesn't run into a heading or a paragraph.
    static func spaced(_ line: String, at index: Int, in document: MarkdownDocument) -> [String] {
        let joins = { (other: MarkdownLine) in other.isBlank || other.listItem != nil }
        var contents = [line]
        if index > 0, !joins(document[index - 1]) { contents.insert("", at: 0) }
        if index < document.count, !joins(document[index]) { contents.append("") }
        return contents
    }
}
