/// A whole file as the focus: a bare `#focus` line at the left margin of
/// its body (docs/design/posts.md, Tasks in a post, questions 15, 18 and
/// 21–23). A heading's `#focus` still means its section's items, and front
/// matter is never read for it, since `tags: [focus]` would publish as a
/// Hugo tag. The same rule holds for any file, a `PLAN.md` included.
public enum FileFocus {
    /// The first such line, zero-based; nil when the file isn't the focus.
    public static func line(in document: MarkdownDocument) -> Int? {
        document.lines.first { $0.isBody && isMarker($0.text) }?.index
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
    /// it when one is already before it, so no gap is left. Nil when there
    /// are none.
    public static func removing(from text: String) -> String? {
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        let markers = document.lines.filter { $0.isBody && isMarker($0.text) }.map(\.index)
        guard !markers.isEmpty else { return nil }
        for index in markers.reversed() {
            var end = index + 1
            let spaced = index == 0 || document[index - 1].isBlank || document.frontMatterRange?.upperBound == index
            if spaced, end < document.count, document[end].isBlank { end += 1 }
            lines.replace(index..<end, with: [])
        }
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
