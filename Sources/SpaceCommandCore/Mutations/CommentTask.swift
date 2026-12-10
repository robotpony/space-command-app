/// A task kept in an HTML comment in a post, `<!-- #todo find the photo -->`,
/// is a note to the writer, not part of the post: done, it's taken out
/// rather than marked `#todone` (the user, 2026-10-24).
enum CommentTask {
    /// The text with the task on `line` taken out, or nil when that line
    /// isn't in an HTML comment. A comment left with nothing in it goes too.
    static func removing(line index: Int, in lines: TextLines) -> TextLines? {
        let line = lines[index]
        if let span = inlineComment(in: line) {
            var lines = lines
            let kept = (line[..<span.lowerBound] + line[span.upperBound...])
            if kept.trimmingWhitespace().isEmpty {
                lines.replace(index..<(index + 1), with: [])
                dropDoubledBlank(at: index, in: &lines)
            } else {
                // One space where the comment was, not two.
                let before = line[..<span.lowerBound].replacing(/\s+$/, with: "")
                let after = line[span.upperBound...].replacing(/^\s+/, with: "")
                let joined = before.isEmpty || after.isEmpty ? before + after : before + " " + after
                lines.replace(index..<(index + 1), with: [String(joined)])
            }
            return lines
        }
        guard let open = openingLine(above: index, in: lines) else { return nil }
        var lines = lines
        if let close = line.range(of: "-->") {
            // The task's line also closes the comment: the close stays.
            lines.replace(index..<(index + 1), with: [String(line[close.lowerBound...])])
        } else {
            lines.replace(index..<(index + 1), with: [])
        }
        // Nothing left between the marks: the comment goes.
        if let close = (open..<lines.count).first(where: { lines[$0].contains("-->") }) {
            let inside = (open...close).map { lines[$0] }.joined(separator: "\n")
                .replacing("<!--", with: "").replacing("-->", with: "")
            if inside.trimmingWhitespace().isEmpty {
                lines.replace(open..<(close + 1), with: [])
                dropDoubledBlank(at: open, in: &lines)
            }
        }
        return lines
    }

    /// The `<!-- … -->` on the line that holds its task tag; nil when the
    /// line's own text is tagged as a task, so a comment beside a task
    /// ("Find the photo `#todo` <!-- ask Sam -->") stays, and the task is
    /// done as usual.
    private static func inlineComment(in line: String) -> Range<String.Index>? {
        var spans: [Range<String.Index>] = []
        var from = line.startIndex
        while let open = line[from...].range(of: "<!--"), let close = line[open.upperBound...].range(of: "-->") {
            spans.append(open.lowerBound..<close.upperBound)
            from = close.upperBound
        }
        var outside = line
        for span in spans.reversed() { outside.replaceSubrange(span, with: " ") }
        if hasTask(outside) { return nil }
        return spans.first { hasTask(String(line[$0])) }
    }

    private static func hasTask(_ text: String) -> Bool {
        TagExtractor.tags(in: text).contains { $0.role == .todo }
    }

    /// The line a comment still open at `index` began on: a `<!--` above
    /// it with no `-->` after it before `index`.
    private static func openingLine(above index: Int, in lines: TextLines) -> Int? {
        if lines[index].contains("<!--") { return nil }
        for at in stride(from: index - 1, through: 0, by: -1) {
            let text = lines[at]
            let open = text.range(of: "<!--", options: .backwards)
            let close = text.range(of: "-->", options: .backwards)
            if let open, close.map({ $0.lowerBound < open.lowerBound }) ?? true { return at }
            if close != nil { return nil }
        }
        return nil
    }

    /// Two blank lines left touching where something was taken out: one goes.
    private static func dropDoubledBlank(at index: Int, in lines: inout TextLines) {
        guard index > 0, index < lines.count,
              lines[index - 1].trimmingWhitespace().isEmpty, lines[index].trimmingWhitespace().isEmpty else { return }
        lines.replace(index..<(index + 1), with: [])
    }
}
