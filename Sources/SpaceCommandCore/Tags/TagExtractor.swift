/// Finds `#tags` on a single line.
///
/// A tag starts at a `#` at the start of the line, after whitespace, or
/// right after `(` or `[`, so "(#todo find link)" in prose is a task (the
/// user, 2026-10-22, question 25), and
/// runs over letters, digits, `_`, `-` and `/`. It needs at least one
/// non-digit, so `#123` (an issue number) isn't a tag. Anything inside an
/// inline code span is skipped, however many backticks open it, as is an
/// image's alt text and a link's target: `![alt #todo](src)` and
/// `[text](url "title #todo")` hold no tags, though a link's text can, nor
/// does a wiki link, `[[#Setup]]`.
/// Fenced code blocks are the caller's job: lines inside one never reach
/// here.
public enum TagExtractor {
    public static func tags(in line: String) -> [Tag] {
        // Most lines have no `#`: skip the scalar arrays and the mask (CR-28).
        guard line.utf8.contains(UInt8(ascii: "#")) else { return [] }
        let scalars = Array(line.unicodeScalars)
        // UTF-16 offset of each scalar, plus one past the end.
        var offsets: [Int] = []
        offsets.reserveCapacity(scalars.count + 1)
        var offset = 0
        for scalar in scalars {
            offsets.append(offset)
            offset += scalar.utf16.count
        }
        offsets.append(offset)

        let masked = skipMask(scalars)
        var tags: [Tag] = []
        var index = 0
        while index < scalars.count {
            defer { index += 1 }
            guard scalars[index] == "#", !masked[index] else { continue }
            // At a line's start, after a space, or right after `(`, `[` or
            // `~` (struck through: `~~#todo fix~~`).
            if index > 0, !scalars[index - 1].properties.isWhitespace, !["(", "[", "~"].contains(scalars[index - 1]) { continue }

            var end = index + 1
            while end < scalars.count, !masked[end], isTagScalar(scalars[end]) { end += 1 }
            // A trailing `-` or `/` is punctuation, not the tag's
            // ("#todo-", "#todo/"), so `#todo` keeps its meaning.
            while end > index + 1, scalars[end - 1] == "-" || scalars[end - 1] == "/" { end -= 1 }
            let hasNonDigit = scalars[(index + 1)..<end].contains { !("0"..."9").contains($0) }
            guard end > index + 1, hasNonDigit else { continue }

            var view = String.UnicodeScalarView()
            view.append(contentsOf: scalars[(index + 1)..<end])
            tags.append(Tag(raw: String(view), range: offsets[index]..<offsets[end]))
            index = end - 1
        }
        return tags
    }

    static func isTagScalar(_ scalar: Unicode.Scalar) -> Bool {
        if scalar == "_" || scalar == "-" || scalar == "/" { return true }
        let properties = scalar.properties
        return properties.isAlphabetic || properties.numericType != nil
    }

    /// True for every scalar a tag or mention can't come from: inline code
    /// spans, images (alt text and source), and links' targets.
    static func skipMask(_ scalars: [Unicode.Scalar]) -> [Bool] {
        let code = codeSpanMask(scalars)
        let links = linkMask(scalars, code: code)
        let wiki = wikiLinkMask(scalars, code: code)
        return scalars.indices.map { code[$0] || links[$0] || wiki[$0] }
    }

    /// True for every scalar of a wiki link, `[[…]]`, or an embed, `![[…]]`,
    /// whole, from `[[` to the first `]]` with no nesting, so a link to a
    /// heading in the same note, `[[#Setup]]`, is never a tag (question 26).
    /// An unclosed `[[` is text, and one in a code span opens nothing, as in
    /// Space Command for Obsidian 1.1.3.
    static func wikiLinkMask(_ scalars: [Unicode.Scalar], code: [Bool]) -> [Bool] {
        var mask = Array(repeating: false, count: scalars.count)
        var index = 0
        while index + 1 < scalars.count {
            guard !code[index], scalars[index] == "[", scalars[index + 1] == "[" else { index += 1; continue }
            var end = index + 2
            while end + 1 < scalars.count, !(scalars[end] == "]" && scalars[end + 1] == "]") { end += 1 }
            guard end + 1 < scalars.count else { break }
            let from = index > 0 && scalars[index - 1] == "!" ? index - 1 : index
            for at in from...(end + 1) { mask[at] = true }
            index = end + 2
        }
        return mask
    }

    /// True for every scalar of an image, `![alt](src)` or `![alt][ref]`,
    /// and of a link's target, the `(url)` or `[ref]` after its text.
    /// Brackets nest; a `[` with no target after its `]` is plain text.
    /// Code spans are skipped, so a bracket in one doesn't count.
    static func linkMask(_ scalars: [Unicode.Scalar], code: [Bool]) -> [Bool] {
        var mask = Array(repeating: false, count: scalars.count)
        guard scalars.contains("[") else { return mask }
        /// Each opener's matching closer (-1 when unclosed), found in one
        /// pass, so a line of unclosed brackets isn't rescanned per bracket.
        /// Brackets in code and escaped ones are text.
        func closers(open: Unicode.Scalar, close: Unicode.Scalar) -> [Int] {
            var matched = Array(repeating: -1, count: scalars.count)
            var openers: [Int] = []
            var index = 0
            while index < scalars.count {
                defer { index += 1 }
                if code[index] { continue }
                if scalars[index] == "\\" { index += 1; continue }
                if scalars[index] == open { openers.append(index) }
                else if scalars[index] == close, let opener = openers.popLast() { matched[opener] = index }
            }
            return matched
        }
        let squares = closers(open: "[", close: "]")
        let parens = closers(open: "(", close: ")")
        func closer(from start: Int, open: Unicode.Scalar, close: Unicode.Scalar) -> Int? {
            let found = (open == "[" ? squares : parens)[start]
            return found < 0 ? nil : found
        }
        var index = 0
        while index < scalars.count {
            guard scalars[index] == "[", !code[index], index == 0 || scalars[index - 1] != "\\",
                  let text = closer(from: index, open: "[", close: "]"), text + 1 < scalars.count else { index += 1; continue }
            let target: Int? = switch scalars[text + 1] {
            case "(": closer(from: text + 1, open: "(", close: ")")
            case "[": closer(from: text + 1, open: "[", close: "]")
            default: nil
            }
            guard let target else { index += 1; continue }
            let isImage = index > 0 && scalars[index - 1] == "!" && !code[index - 1]
            for masked in (isImage ? index - 1 : text + 1)...target { mask[masked] = true }
            // A link's text is read on, for an image inside it.
            index = isImage ? target + 1 : index + 1
        }
        return mask
    }

    /// True for every scalar inside an inline code span, backticks included.
    /// A run of N backticks opens a span that closes at the next run of
    /// exactly N; an unclosed run is literal text.
    static func codeSpanMask(_ scalars: [Unicode.Scalar]) -> [Bool] {
        var mask = Array(repeating: false, count: scalars.count)
        var index = 0
        while index < scalars.count {
            guard scalars[index] == "`" else { index += 1; continue }
            let open = runLength(scalars, from: index)
            var search = index + open
            var closed = false
            while search < scalars.count {
                if scalars[search] == "`" {
                    let run = runLength(scalars, from: search)
                    if run == open {
                        for masked in index..<(search + run) { mask[masked] = true }
                        index = search + run
                        closed = true
                        break
                    }
                    search += run
                } else {
                    search += 1
                }
            }
            if !closed { index += open }
        }
        return mask
    }

    private static func runLength(_ scalars: [Unicode.Scalar], from start: Int) -> Int {
        var end = start
        while end < scalars.count, scalars[end] == "`" { end += 1 }
        return end - start
    }
}
