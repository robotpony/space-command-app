import Foundation

/// What's typed in search, as words (docs/design/tasks.md, Search on Tasks).
/// Each word must turn up somewhere, ignoring case and accents, as Finder's
/// search does; together they needn't be next to each other.
public struct SearchQuery: Equatable, Sendable {
    public let terms: [String]

    public init(_ text: String) {
        terms = text.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    public var isEmpty: Bool { terms.isEmpty }

    private static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// Every word is in one of `fields`.
    public func matches(_ fields: [String]) -> Bool {
        terms.allSatisfy { term in
            fields.contains { $0.range(of: term, options: Self.options, locale: .current) != nil }
        }
    }

    /// Where any word turns up in `text`, in order, with overlapping and
    /// touching runs joined: what the highlight marks.
    public func ranges(in text: String) -> [Range<String.Index>] {
        var found: [Range<String.Index>] = []
        for term in terms {
            var from = text.startIndex
            while from < text.endIndex,
                  let range = text.range(of: term, options: Self.options, range: from..<text.endIndex, locale: .current) {
                found.append(range)
                from = range.upperBound
            }
        }
        var joined: [Range<String.Index>] = []
        for range in found.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = joined.last, range.lowerBound <= last.upperBound {
                joined[joined.count - 1] = last.lowerBound..<max(last.upperBound, range.upperBound)
            } else {
                joined.append(range)
            }
        }
        return joined
    }

    /// The same runs as character offsets, for text drawn in pieces.
    public func offsets(in text: String) -> [Range<Int>] {
        ranges(in: text).map { range in
            let start = text.distance(from: text.startIndex, to: range.lowerBound)
            return start..<(start + text.distance(from: range.lowerBound, to: range.upperBound))
        }
    }

    /// `text` cut where the highlight starts and stops, each piece saying
    /// whether it's marked.
    public func pieces(of text: String) -> [(text: String, found: Bool)] {
        var pieces: [(text: String, found: Bool)] = []
        var position = text.startIndex
        for range in ranges(in: text) {
            if position < range.lowerBound { pieces.append((String(text[position..<range.lowerBound]), false)) }
            pieces.append((String(text[range]), true))
            position = range.upperBound
        }
        if position < text.endIndex || pieces.isEmpty { pieces.append((String(text[position...]), false)) }
        return pieces
    }

    /// What search reads of an item's text: the words as shown (inline
    /// Markdown without its markers, tags and handles taken out), each tag
    /// the row shows as a chip (`#p0`, `#api`), and each `@handle`. The
    /// tags a row never shows (`#todo`, `#todone`, `#idea`, said by the box
    /// or ring) aren't read, so "todo" doesn't find every task.
    public static func fields(of text: String) -> [String] {
        let tags = TagExtractor.tags(in: text)
        let mentions = MentionExtractor.matches(in: text)
        let chips = (tags.map(\.range) + mentions.map(\.range)).sorted { $0.lowerBound < $1.lowerBound }
        let utf16 = Array(text.utf16)
        var words = ""
        var position = 0
        for chip in chips where chip.lowerBound >= position {
            words += String(decoding: utf16[position..<chip.lowerBound], as: UTF16.self) + " "
            position = chip.upperBound
        }
        words += String(decoding: utf16[position...], as: UTF16.self)
        let shown = InlineMarkdown.spans(words).map(\.text).joined()
        let chipped = tags.filter { ![.todo, .todone, .idea].contains($0.role) }.map(\.description)
        return [shown] + chipped + mentions.map { "@" + $0.handle }
    }
}
