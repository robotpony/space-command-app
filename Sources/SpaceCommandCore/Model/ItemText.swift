/// Text helpers shared by the parsers, anchors and mutations.
enum ItemText {
    /// The line's content with its tags, `@YYYY-MM-DD` stamps, block IDs
    /// (`^id`) and strike-through markers taken out, and whitespace
    /// collapsed. Empty means the line is only markers and tags. This is the
    /// text an anchor matches on, so changing an item's state (its checkbox,
    /// priority, snooze or focus) never changes it.
    static func normalized(_ line: MarkdownLine) -> String {
        normalized(content: line.content)
    }

    static func normalized(content: String) -> String {
        var text = removingTags(from: content)
        // Regex is slow per line, so each runs only when its marker is there.
        if text.contains("@") { text = text.replacing(/@\d{4}-\d{2}-\d{2}/, with: "") }
        if text.contains("^") { text = text.replacing(/\^[A-Za-z0-9-]+\s*$/, with: "") }
        if text.contains("~~") { text = text.replacing("~~", with: "") }
        return text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func hasContent(_ line: MarkdownLine) -> Bool {
        !normalized(line).isEmpty
    }

    /// The content shown in a row: markers and strike-through removed, tags kept.
    static func display(_ line: MarkdownLine) -> String {
        var text = line.content
        if isStruckThrough(content: text) {
            text = text.replacing("~~", with: "")
        }
        text = removingCommentMarks(from: text)
        return text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// A task kept in an HTML comment, as in a post (`<!-- #todo … -->`),
    /// reads without the comment's marks. `-->` goes only after a `<!--` or
    /// at the line's end, where a longer comment closes, so prose arrows stay.
    static func removingCommentMarks(from text: String) -> String {
        guard text.contains("<!--") || text.contains("-->") else { return text }
        var text = text.trimmingWhitespace()
        if text.hasSuffix("-->") { text = String(text.dropLast(3)) }
        while let open = text.range(of: "<!--") {
            let close = text[open.upperBound...].range(of: "-->")
            if let close { text.removeSubrange(close) }
            text.removeSubrange(open)
        }
        return text
    }

    /// True when the content, ignoring trailing tags, is wrapped in `~~`.
    static func isStruckThrough(content: String) -> Bool {
        guard content.contains("~~") else { return false }
        var text = content.trimmingWhitespace()
        // Tags may sit after the closing ~~. Found once: cutting from the end
        // leaves the earlier tags' ranges as they were (CR-28).
        var tags = TagExtractor.tags(in: text)
        while let tag = tags.last, tag.range.upperBound == text.utf16.count {
            let cut = text.utf16.index(text.utf16.startIndex, offsetBy: tag.range.lowerBound)
            text = String(text[..<cut]).trimmingWhitespace()
            tags.removeLast()
        }
        return text.count >= 5 && text.hasPrefix("~~") && text.hasSuffix("~~")
    }

    static func removingTags(from text: String) -> String {
        let tags = TagExtractor.tags(in: text)
        guard !tags.isEmpty else { return text }
        var utf16 = Array(text.utf16)
        for tag in tags.reversed() {
            utf16.removeSubrange(tag.range)
        }
        return String(decoding: utf16, as: UTF16.self)
    }

    /// A heading or bold sub-heading turned into a section label: markers,
    /// tags and `@mentions` removed.
    static func label(_ text: String) -> String {
        var label = removingTags(from: text)
        if label.contains("@") { label = label.replacing(/@\w[\w.-]*/, with: "") }
        label = label.replacing("**", with: "").replacing("__", with: "")
        return label.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// A line that is only bold text, maybe followed by tags or mentions
    /// (`**Tuesday**`, `**Tuesday** #weekly`), acts as a section label.
    static func isBoldSubheading(_ text: String) -> Bool {
        let text = text.trimmingWhitespace()
        guard text.hasPrefix("**") || text.hasPrefix("__") else { return false }
        return text.wholeMatch(of: /(\*\*|__)[^*_]+?\1(\s+[#@][\w.\/-]+)*/) != nil
    }
}
