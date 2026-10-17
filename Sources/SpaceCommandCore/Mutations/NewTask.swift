/// A task typed into the panel, written as a new line in a task file
/// (docs/design/tasks.md, Adding a task).
public enum NewTask {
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

    /// The text with `line` added: after the last open task at the top
    /// level, with any lines that continue it, so it joins the list rather
    /// than landing under a closing "Done" section. With no open task, it
    /// goes after the last line with anything on it, a blank line apart
    /// unless that's a list item. Line endings, the BOM and a missing final
    /// newline are kept.
    public static func appending(_ line: String, to text: String) -> String {
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        let isOpenTask = { (line: MarkdownLine) in
            line.isBody && line.listItem.map { $0.indent == 0 && $0.checkbox?.isDone == false } ?? false
        }
        let at: Int
        var contents = [line]
        if let last = document.lines.last(where: isOpenTask) {
            // Its block runs on over indented lines (and blanks between them).
            var end = last.index + 1
            var scan = end
            while scan < document.count {
                let next = document[scan]
                if next.isBlank { scan += 1; continue }
                guard next.text.first?.isWhitespace == true else { break }
                scan += 1
                end = scan
            }
            at = end
        } else if let last = document.lines.last(where: { !$0.isBlank }) {
            at = last.index + 1
            if last.listItem == nil { contents.insert("", at: 0) }
        } else {
            at = 0
        }
        lines.replace(at..<at, with: contents)
        return lines.text
    }
}
