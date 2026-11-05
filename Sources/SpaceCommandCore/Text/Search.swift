import Foundation
import Synchronization

/// What's typed in search, as words (docs/design/tasks.md, Search on Tasks).
/// Each word must turn up somewhere, ignoring case and accents, as Finder's
/// search does; together they needn't be next to each other.
public struct SearchQuery: Equatable, Sendable {
    public let terms: [String]

    /// The words without case or accents, for `matches`.
    private let folded: [String]
    /// The same, as `matches(haystack:)` looks for them.
    private let needles: [ContiguousArray<UInt8>]

    public init(_ text: String) {
        terms = text.split(whereSeparator: \.isWhitespace).map(String.init)
        folded = terms.map(Self.fold)
        needles = folded.map { ContiguousArray(Self.canonical($0).utf8) }
    }

    public static func == (a: SearchQuery, b: SearchQuery) -> Bool { a.terms == b.terms }

    public var isEmpty: Bool { terms.isEmpty }

    /// Whatever this finds, `other` finds too: each of `other`'s words is
    /// inside one of these, as when a word is typed on or one is added.
    public func narrows(_ other: SearchQuery) -> Bool {
        other.needles.allSatisfy { word in
            needles.contains { mine in
                word.isEmpty || mine.withUnsafeBytes { m in word.withUnsafeBytes { memmem(m.baseAddress, m.count, $0.baseAddress, $0.count) != nil } }
            }
        }
    }

    private static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// Every word is in one of `fields`. Both sides are compared folded,
    /// each field folded once and kept: a compare that ignored case and
    /// accents itself cost most of a keystroke's search.
    public func matches(_ fields: [String]) -> Bool {
        let fields = fields.map(Self.foldedField)
        return folded.allSatisfy { term in fields.contains { $0.contains(term) } }
    }

    /// `matches` for fields already joined by `haystack(_:)`, as a
    /// snapshot keeps them, so a keystroke only compares bytes.
    public func matches(haystack: Haystack) -> Bool {
        haystack.bytes.withUnsafeBytes { hay in
            needles.allSatisfy { needle in
                needle.withUnsafeBytes { memmem(hay.baseAddress, hay.count, $0.baseAddress, $0.count) != nil }
            }
        }
    }

    /// Fields without case or accents, in one canonical form, joined by a
    /// NUL no word holds, so a word is found within a field, never across two.
    public struct Haystack: Sendable {
        let bytes: ContiguousArray<UInt8>
    }

    public static func haystack(_ fields: [String]) -> Haystack {
        Haystack(bytes: ContiguousArray(fields.map { canonical(fold($0)) }.joined(separator: "\u{0}").utf8))
    }


    private static func canonical(_ text: String) -> String { text.precomposedStringWithCanonicalMapping }

    private static func fold(_ text: String) -> String {
        text.folding(options: options, locale: .current)
    }

    private static func foldedField(_ text: String) -> String {
        if let known = foldedFields.withLock({ $0[text] }) { return known }
        let found = fold(text)
        foldedFields.withLock { cache in
            if cache.count >= 40_000 { cache.removeAll(keepingCapacity: true) }
            cache[text] = found
        }
        return found
    }

    private static let foldedFields = Mutex<[String: String]>([:])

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
        if let known = known.withLock({ $0[text] }) { return known }
        let found = readFields(of: text)
        known.withLock { cache in
            // A bound, so edits over a long run don't keep every old line.
            if cache.count >= 20_000 { cache.removeAll(keepingCapacity: true) }
            cache[text] = found
        }
        return found
    }

    /// Fields by text, read once: each keystroke searches every item, and
    /// reading a line's tags and Markdown again each time was most of it.
    private static let known = Mutex<[String: [String]]>([:])

    private static func readFields(of text: String) -> [String] {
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
