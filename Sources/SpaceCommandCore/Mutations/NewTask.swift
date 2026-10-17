/// A task typed into the panel, written as a new line in a task file
/// (docs/design/tasks.md, Adding a task).
public enum NewTask {
    /// Where in a file with `##` sections the line goes.
    public enum Placement: Hashable, Sendable, Codable {
        /// Before the first `##`, after any title or front matter.
        case top
        /// In the `##` section with this heading text.
        case section(String)
    }

    /// `- [ ] text #todo`, from what was typed. Tags stay as typed, so
    /// `#p1` is written as a tag; `#todo` is added unless the text already
    /// says what it is. Nil when there's nothing but whitespace.
    public static func line(_ typed: String) -> String? {
        let text = typed.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingWhitespace()
        guard !text.isEmpty else { return nil }
        let kinds: [TagRole] = [.todo, .todone, .idea, .principle]
        let named = TagExtractor.tags(in: text).contains { kinds.contains($0.role) }
        return "- [ ] " + text + (named ? "" : " #todo")
    }

    /// The file's `##` headings, in file order: the sections a task can go to.
    public static func sections(in text: String) -> [String] {
        MarkdownDocument(text).lines.compactMap { line in
            line.isBody && line.heading?.level == 2 ? line.heading?.text : nil
        }
    }

    /// The text with `line` added. A file with `##` sections takes it where
    /// `placement` says: in a section, after its last open task, or right
    /// under the heading when it has none; at the top, after the last open
    /// task before the first `##`, or right after the title or front
    /// matter. A file without sections takes it after its last open task,
    /// so it joins the list rather than landing under a closing "Done", or
    /// at the end. Line endings, the BOM and a missing final newline are
    /// kept. Nil when the section isn't there any more.
    public static func appending(_ line: String, to text: String, at placement: Placement = .top) -> String? {
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        let headings = document.lines.filter { $0.isBody && $0.heading?.level == 2 }
        // Where it joins a list, the list's own spacing stands.
        let region: Range<Int>
        let otherwise: Int
        if headings.isEmpty {
            region = 0..<document.count
            otherwise = document.lines.last(where: { !$0.isBlank }).map { $0.index + 1 } ?? 0
        } else {
            switch placement {
            case .top:
                region = 0..<headings[0].index
                otherwise = afterTitle(document, before: headings[0].index)
            case .section(let name):
                guard let heading = headings.first(where: { $0.heading?.text == name }) else { return nil }
                let end = document.lines[(heading.index + 1)...].first { $0.isBody && ($0.heading?.level ?? 7) <= 2 }?.index
                    ?? document.count
                region = (heading.index + 1)..<end
                otherwise = heading.index + 1
            }
        }
        if let at = afterLastOpenTask(document, in: region) {
            lines.replace(at..<at, with: [line])
        } else {
            lines.replace(otherwise..<otherwise, with: spaced(line, at: otherwise, in: document))
        }
        return lines.text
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
    private static func spaced(_ line: String, at index: Int, in document: MarkdownDocument) -> [String] {
        let joins = { (other: MarkdownLine) in other.isBlank || other.listItem != nil }
        var contents = [line]
        if index > 0, !joins(document[index - 1]) { contents.insert("", at: 0) }
        if index < document.count, !joins(document[index]) { contents.append("") }
        return contents
    }
}
