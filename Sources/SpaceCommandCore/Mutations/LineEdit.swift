/// Minimal edits to a single line. Each touches only the characters it
/// must: no whitespace is collapsed and nothing else on the line moves.
enum LineEdit {
    static func replacing(_ line: String, utf16 range: Range<Int>, with replacement: String) -> String {
        var utf16 = Array(line.utf16)
        utf16.replaceSubrange(range, with: replacement.utf16)
        return String(decoding: utf16, as: UTF16.self)
    }

    /// Sets the checkbox's state character.
    static func settingCheckbox(_ line: MarkdownLine, to state: Character) -> String? {
        guard let offset = line.listItem?.checkboxOffset else { return nil }
        return replacing(line.text, utf16: offset..<(offset + 1), with: String(state))
    }

    /// Adds `[x] ` (or `[ ] `) after a plain bullet's marker.
    static func insertingCheckbox(_ line: MarkdownLine, checked: Bool) -> String? {
        guard let listItem = line.listItem, listItem.checkbox == nil else { return nil }
        let box = checked ? "[x] " : "[ ] "
        return replacing(line.text, utf16: listItem.contentOffset..<listItem.contentOffset, with: box)
    }

    /// Renames a tag in place, keeping the case style it was written in
    /// (`#TODO` becomes `#TODONE`).
    static func renaming(_ line: String, tag: Tag, to newName: String) -> String {
        let written = tag.raw == tag.raw.uppercased() && tag.raw != tag.raw.lowercased()
            ? newName.uppercased() : newName
        return replacing(line, utf16: tag.range, with: "#" + written)
    }

    /// Removes a tag and one space beside it (the one before, else the one after).
    static func removing(_ line: String, tag: Tag) -> String {
        let utf16 = Array(line.utf16)
        var range = tag.range
        if range.lowerBound > 0, utf16[range.lowerBound - 1] == 0x20 {
            range = (range.lowerBound - 1)..<range.upperBound
        } else if range.upperBound < utf16.count, utf16[range.upperBound] == 0x20 {
            range = range.lowerBound..<(range.upperBound + 1)
        }
        return replacing(line, utf16: range, with: "")
    }

    static func removing(_ line: String, tags: [Tag]) -> String {
        // Right to left, so earlier ranges stay valid.
        tags.sorted { $0.range.lowerBound > $1.range.lowerBound }.reduce(line) { removing($0, tag: $1) }
    }

    /// Adds ` #tag` at the end of the line's text, before any trailing
    /// whitespace (a Markdown hard break stays a hard break).
    static func appending(_ line: String, tag name: String) -> String {
        appending(line, text: "#" + name)
    }

    static func appending(_ line: String, text: String) -> String {
        let trimmedCount = line.trimmingTrailingWhitespace().utf16.count
        let separator = trimmedCount == 0 ? "" : " "
        return replacing(line, utf16: trimmedCount..<trimmedCount, with: separator + text)
    }

    /// Wraps the item's text in `~~`, leaving trailing tags outside.
    static func strikingThrough(_ line: MarkdownLine) -> String {
        let (start, end) = textSpan(line)
        var text = replacing(line.text, utf16: end..<end, with: "~~")
        text = replacing(text, utf16: start..<start, with: "~~")
        return text
    }

    /// Removes the `~~` wrapping the item's text.
    static func unstriking(_ line: MarkdownLine) -> String? {
        let (start, end) = textSpan(line)
        let utf16 = Array(line.text.utf16)
        let tilde: UInt16 = 0x7E
        guard end - start >= 4, utf16[start] == tilde, utf16[start + 1] == tilde,
              utf16[end - 1] == tilde, utf16[end - 2] == tilde else { return nil }
        var text = replacing(line.text, utf16: (end - 2)..<end, with: "")
        text = replacing(text, utf16: start..<(start + 2), with: "")
        return text
    }

    /// UTF-16 span of the item's own text: after the list marker and
    /// checkbox, before trailing tags and whitespace.
    static func textSpan(_ line: MarkdownLine) -> (Int, Int) {
        let utf16 = Array(line.text.utf16)
        var start = line.listItem?.contentOffset ?? 0
        if line.listItem == nil {
            while start < utf16.count, utf16[start] == 0x20 || utf16[start] == 0x09 { start += 1 }
        }
        var end = utf16.count
        var tags = line.tags.filter { $0.range.lowerBound >= start }
        while true {
            while end > start, utf16[end - 1] == 0x20 || utf16[end - 1] == 0x09 { end -= 1 }
            guard let last = tags.last, last.range.upperBound == end else { break }
            end = last.range.lowerBound
            tags.removeLast()
        }
        return (start, max(start, end))
    }
}

extension String {
    func trimmingTrailingWhitespace() -> String {
        guard let end = lastIndex(where: { !$0.isWhitespace }) else { return "" }
        return String(self[...end])
    }
}
