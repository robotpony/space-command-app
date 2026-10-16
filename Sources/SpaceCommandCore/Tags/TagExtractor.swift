/// Finds `#tags` on a single line.
///
/// A tag starts at a `#` at the start of the line or after whitespace, and
/// runs over letters, digits, `_`, `-` and `/`. It needs at least one
/// non-digit, so `#123` (an issue number) isn't a tag. Anything inside an
/// inline code span is skipped, however many backticks open it. Fenced code
/// blocks are the caller's job: lines inside one never reach here.
public enum TagExtractor {
    public static func tags(in line: String) -> [Tag] {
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

        let masked = codeSpanMask(scalars)
        var tags: [Tag] = []
        var index = 0
        while index < scalars.count {
            defer { index += 1 }
            guard scalars[index] == "#", !masked[index] else { continue }
            if index > 0, !scalars[index - 1].properties.isWhitespace { continue }

            var end = index + 1
            var hasNonDigit = false
            while end < scalars.count, !masked[end], isTagScalar(scalars[end]) {
                if !("0"..."9").contains(scalars[end]) { hasNonDigit = true }
                end += 1
            }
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
