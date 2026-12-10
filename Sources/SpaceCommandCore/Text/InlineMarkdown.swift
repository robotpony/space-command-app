import Foundation


/// A row's inline Markdown: bold, italic and code spans, and links, with
/// their markers taken out (docs/design/tasks.md, Rows render inline
/// Markdown). A link is `[text](url)`, `<url>`, or a bare `https://` URL;
/// its span is the text, with the URL beside it. A wiki link, `[[note]]`,
/// shows as `note`, `[[note|alias]]` as `alias` and `[[note#heading]]` as
/// `note › heading`, its span carrying the note to resolve; an embed,
/// `![[note]]`, is left out. Strike-through is left as written, since `~~`
/// means done. Anything unclosed stays as typed.
public enum InlineMarkdown {
    public struct Span: Equatable, Sendable {
        public var text: String
        public var bold = false
        public var italic = false
        public var code = false
        /// Where a link goes.
        public var link: String?
        /// A wiki link's note, as written (`folder/note`), with no alias or
        /// heading: the app opens it only when it names one file
        /// (`WikiLink.resolve`).
        public var wiki: String?

        public init(_ text: String, bold: Bool = false, italic: Bool = false, code: Bool = false, link: String? = nil,
                    wiki: String? = nil) {
            self.text = text
            self.bold = bold
            self.italic = italic
            self.code = code
            self.link = link
            self.wiki = wiki
        }
    }

    /// The URL a row may open for a span's link: http and https with a
    /// host, or mailto, as `LinkCleaner` takes them; anything else (file,
    /// smb, an app's own scheme, a relative path) is `nil`, and the row shows
    /// the link's text plainly. Scanned files come from anywhere, a cloned
    /// repo included, so a link's text can't be trusted to say where it goes.
    public static func openable(_ link: String) -> URL? {
        LinkCleaner.link(in: link)
    }

    public static func spans(_ text: String) -> [Span] {
        var spans: [Span] = []
        parse(Array(text), bold: false, italic: false, link: nil, into: &spans)
        return spans
    }

    /// Where the next `]`, `)`, `>` and `` ` `` are at or after each index
    /// (`count` when there's none), so finding one is a lookup, not a scan
    /// to the line's end: a long line stays linear (CR-4).
    private struct Ahead {
        let bracket: [Int], paren: [Int], angle: [Int], tick: [Int]

        init(_ chars: [Character]) {
            let n = chars.count
            var bracket = [Int](repeating: n, count: n + 1), paren = bracket, angle = bracket, tick = bracket
            var i = n - 1
            while i >= 0 {
                bracket[i] = chars[i] == "]" ? i : bracket[i + 1]
                paren[i] = chars[i] == ")" ? i : paren[i + 1]
                angle[i] = chars[i] == ">" ? i : angle[i + 1]
                tick[i] = chars[i] == "`" ? i : tick[i + 1]
                i -= 1
            }
            (self.bracket, self.paren, self.angle, self.tick) = (bracket, paren, angle, tick)
        }
    }

    private static func parse(_ chars: [Character], bold: Bool, italic: Bool, link: String?, into spans: inout [Span]) {
        let ahead = Ahead(chars)
        // Where a search for each marker's closer found none. A later search
        // finds none either while no backtick lies between them (one would
        // pair code spans differently), so it isn't run again.
        var noCloser: [String: Int] = [:]
        var plain = ""
        func flush() {
            guard !plain.isEmpty else { return }
            if let last = spans.last, !last.code, last.wiki == nil, last.bold == bold, last.italic == italic, last.link == link {
                spans[spans.count - 1].text += plain
            } else {
                spans.append(Span(plain, bold: bold, italic: italic, link: link))
            }
            plain = ""
        }
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == "\\", i + 1 < chars.count, "*_`\\".contains(chars[i + 1]) {
                plain.append(chars[i + 1])
                i += 2
                continue
            }
            if link == nil, c == "[" || c == "!", let found = WikiLink(in: chars, at: i) {
                flush()
                if let note = found.note {
                    spans.append(Span(found.shown, bold: bold, italic: italic, wiki: note.isEmpty ? nil : note))
                }
                i = found.end
                continue
            }
            if link == nil, let found = Self.link(in: chars, at: i, ahead: ahead) {
                flush()
                if found.label.isEmpty {
                    spans.append(Span(found.url, bold: bold, italic: italic, link: found.url))
                } else {
                    parse(Array(found.label), bold: bold, italic: italic, link: found.url, into: &spans)
                }
                i = found.end
                continue
            }
            if c == "`", ahead.tick[i + 1] < chars.count, ahead.tick[i + 1] > i + 1 {
                let close = ahead.tick[i + 1]
                flush()
                spans.append(Span(String(chars[(i + 1)..<close]), bold: bold, italic: italic, code: true, link: link))
                i = close + 1
                continue
            }
            if c == "*" || c == "_" {
                let doubled = i + 1 < chars.count && chars[i + 1] == c
                let width = doubled ? 2 : 1
                let key = String(repeating: c, count: width)
                if !(doubled ? bold : italic), opens(chars, at: i, width: width),
                   noCloser[key].map({ $0 <= i + width && ahead.tick[$0] >= i + width }) != true {
                    if let close = closing(chars, from: i + width, marker: c, width: width, ahead: ahead) {
                        flush()
                        parse(Array(chars[(i + width)..<close]), bold: bold || doubled, italic: italic || !doubled, link: link,
                              into: &spans)
                        i = close + width
                        continue
                    }
                    noCloser[key] = i + width
                }
            }
            plain.append(c)
            i += 1
        }
        flush()
    }

    /// Whether `chars` holds `prefix` at `i`, compared in place.
    private static func has(_ prefix: String, in chars: [Character], at i: Int) -> Bool {
        var j = i
        for p in prefix {
            guard j < chars.count, chars[j] == p else { return false }
            j += 1
        }
        return true
    }

    /// A link starting at `i`: `[label](url)`, `<url>` (label empty), or a
    /// bare `http(s)://` URL at a word's start, which leaves out trailing
    /// punctuation. `end` is just past it.
    private static func link(in chars: [Character], at i: Int, ahead: Ahead) -> (label: String, url: String, end: Int)? {
        let c = chars[i]
        let n = chars.count
        if c == "[", ahead.bracket[i + 1] < n, ahead.bracket[i + 1] + 1 < n, chars[ahead.bracket[i + 1] + 1] == "(" {
            let close = ahead.bracket[i + 1]
            let end = ahead.paren[close + 2]
            guard end < n, end > close + 2 else { return nil }
            let url = String(chars[(close + 2)..<end])
            guard !url.contains(" "), close > i + 1 else { return nil }
            return (String(chars[(i + 1)..<close]), url, end + 1)
        }
        if c == "<", ahead.angle[i + 1] < n {
            let end = ahead.angle[i + 1]
            guard has("http://", in: chars, at: i + 1) || has("https://", in: chars, at: i + 1) || has("mailto:", in: chars, at: i + 1)
            else { return nil }
            let url = String(chars[(i + 1)..<end])
            guard !url.contains(" ") else { return nil }
            return ("", url, end + 1)
        }
        if c == "h", i == 0 || chars[i - 1].isWhitespace || chars[i - 1] == "(" {
            guard has("http://", in: chars, at: i) || has("https://", in: chars, at: i) else { return nil }
            var end = i
            while end < n, !chars[end].isWhitespace { end += 1 }
            while end > i, ".,;:!?)'\"".contains(chars[end - 1]) { end -= 1 }
            return ("", String(chars[i..<end]), end)
        }
        return nil
    }

    /// A marker opens before a non-space, and `_` only at a word's start,
    /// so `snake_case` stays as it is.
    private static func opens(_ chars: [Character], at i: Int, width: Int) -> Bool {
        guard i + width < chars.count, !chars[i + width].isWhitespace else { return false }
        return chars[i] == "*" || i == 0 || !(chars[i - 1].isLetter || chars[i - 1].isNumber)
    }

    /// The matching marker after a non-space, and for `_` at a word's end.
    /// Markers inside a code span don't count.
    private static func closing(_ chars: [Character], from start: Int, marker: Character, width: Int, ahead: Ahead) -> Int? {
        var j = start
        while j + width <= chars.count {
            if chars[j] == "`", ahead.tick[j + 1] < chars.count {
                j = ahead.tick[j + 1] + 1
                continue
            }
            if j > start, chars[j..<(j + width)].allSatisfy({ $0 == marker }),
               !(j + width < chars.count && chars[j + width] == marker),
               !chars[j - 1].isWhitespace, chars[j - 1] != marker {
                let after = j + width < chars.count ? chars[j + width] : " "
                if marker == "*" || !(after.isLetter || after.isNumber) { return j }
            }
            j += 1
        }
        return nil
    }
}
