/// A whole file as the focus: a bare `#focus` line at the left margin of
/// its body (docs/design/posts.md, Tasks in a post, questions 15, 18 and
/// 21–23). A heading's `#focus` still means its section's items, and front
/// matter is never read for it, since `tags: [focus]` would publish as a
/// Hugo tag. The same rule holds for any file, a `PLAN.md` included. The
/// one exception is the title: it's the post's top heading, so a `#focus`
/// in it makes the post the focus, as a heading's makes its section
/// (docs/design/posts.md, `#focus` in a post's title).
public enum FileFocus {
    /// The title's `#focus` line, else the first bare `#focus` line,
    /// zero-based; nil when the file isn't the focus.
    public static func line(in document: MarkdownDocument) -> Int? {
        titleTag(in: document)?.line ?? document.lines.first { $0.isBody && isMarker($0.text) }?.index
    }

    /// The title as shown: without its `#focus`.
    public static func displayTitle(_ title: String) -> String {
        guard let tag = TagExtractor.tags(in: title).first(where: { $0.role == .focus }) else { return title }
        return displayTitle(cutting(tag.range, from: title))
    }

    /// The `#focus` in the front matter's `title`, quoted or not: its line
    /// and its UTF-16 range in that line. Only the title counts.
    static func titleTag(in document: MarkdownDocument) -> (line: Int, range: Range<Int>)? {
        guard let frontMatter = FrontMatter(document), let field = frontMatter["title"], field.list == nil else { return nil }
        let text = document[field.line].text
        guard let split = text.firstIndex(of: frontMatter.format == .toml ? "=" : ":") else { return nil }
        var value = text[text.index(after: split)...].drop { $0 == " " || $0 == "\t" }
        while value.last?.isWhitespace == true { value = value.dropLast() }
        if value.count >= 2, let quote = value.first, quote == "\"" || quote == "'", value.last == quote {
            value = value.dropFirst().dropLast()
        }
        guard let tag = TagExtractor.tags(in: String(value)).first(where: { $0.role == .focus }) else { return nil }
        let start = text.utf16.distance(from: text.startIndex, to: value.startIndex)
        return (field.line, (start + tag.range.lowerBound)..<(start + tag.range.upperBound))
    }

    /// `text` without the tag at `range`, and one space beside it.
    static func cutting(_ range: Range<Int>, from text: String) -> String {
        var units = Array(text.utf16)
        var cut = range
        let space = UInt16(UInt8(ascii: " "))
        if cut.lowerBound > 0, units[cut.lowerBound - 1] == space {
            cut = (cut.lowerBound - 1)..<cut.upperBound
        } else if cut.upperBound < units.count, units[cut.upperBound] == space {
            cut = cut.lowerBound..<(cut.upperBound + 1)
        }
        units.removeSubrange(cut)
        return String(decoding: units, as: UTF16.self)
    }

    /// `#focus` alone, at the margin.
    static func isMarker(_ text: String) -> Bool {
        text.first == "#" && text.trimmingWhitespace() == "#focus"
    }

    /// The text with `#focus` on its own line at the top of the body, after
    /// the front matter, a blank line apart from what's around it. Nil when
    /// the file is the focus already.
    public static func adding(to text: String) -> String? {
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        guard line(in: document) == nil else { return nil }
        var at = document.frontMatterRange?.upperBound ?? 0
        var contents = ["#focus"]
        if at > 0 {
            if at < document.count, document[at].isBlank { at += 1 } else { contents.insert("", at: 0) }
        }
        if at < document.count, !document[at].isBlank { contents.append("") }
        lines.replace(at..<at, with: contents)
        return lines.text
    }

    /// The text without its `#focus` lines, each taking a blank line after
    /// it when one is already before it, so no gap is left, and without the
    /// title's `#focus`. Nil when there are none.
    public static func removing(from text: String) -> String? {
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        let markers = document.lines.filter { $0.isBody && isMarker($0.text) }.map(\.index)
        let title = titleTag(in: document)
        guard !markers.isEmpty || title != nil else { return nil }
        for index in markers.reversed() {
            var end = index + 1
            let spaced = index == 0 || document[index - 1].isBlank || document.frontMatterRange?.upperBound == index
            if spaced, end < document.count, document[end].isBlank { end += 1 }
            lines.replace(index..<end, with: [])
        }
        // The front matter is above every marker, so its lines haven't moved.
        if let title { lines[title.line] = cutting(title.range, from: lines[title.line]) }
        return lines.text
    }
}

extension NewTask {
    /// Where a task typed on a post goes: the top of the post's body, or
    /// the end of one of its `##` sections (docs/design/posts.md, Tasks in
    /// a post, question 14). Prose sections take it at their end, not
    /// under the heading, so it doesn't split the writing.
    public enum PostPlacement: Hashable, Sendable {
        case top
        case section(String)
    }

    /// The post's text with `line` added where `placement` says. The top is
    /// after the front matter, a `#focus` line and an opening HTML comment
    /// (the draft notes), joining a list of tasks already there. A section
    /// takes it after its last line, joining a list that ends it. Nil when
    /// the section isn't there any more.
    public static func appending(_ line: String, toPost text: String, at placement: PostPlacement) -> String? {
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        let count = document.count
        func skipBlanks(_ from: Int) -> Int {
            var at = from
            while at < count, document[at].isBlank { at += 1 }
            return at
        }
        func joinsList(_ at: Int) -> Bool { at > 0 && document[at - 1].isBody && document[at - 1].listItem != nil }
        switch placement {
        case .top:
            var at = document.frontMatterRange?.upperBound ?? 0
            var next = skipBlanks(at)
            if next < count, document[next].isBody, FileFocus.isMarker(document[next].text) {
                at = next + 1
                next = skipBlanks(at)
            }
            if next < count, document[next].isBody, document[next].text.trimmingWhitespace().hasPrefix("<!--"),
               let close = document.lines[next...].first(where: { $0.text.contains("-->") }) {
                at = close.index + 1
                next = skipBlanks(at)
            }
            // A list of tasks already at the top: this one joins its end.
            if next < count, document[next].isBody, document[next].listItem?.checkbox != nil {
                var end = next
                while end < count, !document[end].isBlank,
                      document[end].listItem != nil || document[end].text.first?.isWhitespace == true {
                    end += 1
                }
                lines.replace(end..<end, with: [line])
            } else {
                lines.replace(at..<at, with: spaced(line, at: at, in: document))
            }
        case .section(let name):
            guard let heading = document.lines.first(where: { $0.isBody && $0.heading?.level == 2 && $0.heading?.text == name })
            else { return nil }
            let end = document.lines[(heading.index + 1)...].first { $0.isBody && ($0.heading?.level ?? 7) <= 2 }?.index ?? count
            let last = document.lines[(heading.index + 1)..<end].last { !$0.isBlank }?.index ?? heading.index
            let at = last + 1
            lines.replace(at..<at, with: joinsList(at) ? [line] : spaced(line, at: at, in: document))
        }
        return lines.text
    }
}
