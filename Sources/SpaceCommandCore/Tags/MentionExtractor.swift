/// Finds `@handle` mentions on a single line: who a task is assigned to or
/// waiting on (docs/design/tasks.md, Mentions).
///
/// A mention starts at an `@` at the start of the line, after whitespace or
/// after `(`, so an email address or a URL's `/@user` isn't one. The handle
/// starts with a letter and runs over letters, digits, `_`, `-` and `.`,
/// with a trailing `.` or `-` left out as punctuation. Dates written as
/// `@2026-10-17` don't start with a letter, and the day words `@today`,
/// `@tomorrow` and `@yesterday` are dates too. As with tags, anything inside
/// an inline code span is skipped.
public enum MentionExtractor {
    static let dayWords: Set<String> = ["today", "tomorrow", "yesterday"]

    public static func mentions(in line: String) -> [String] {
        matches(in: line).map(\.handle)
    }

    /// Each mention with its UTF-16 range, `@` included, for drawing it in place.
    public static func matches(in line: String) -> [(handle: String, range: Range<Int>)] {
        let scalars = Array(line.unicodeScalars)
        var offsets: [Int] = []
        offsets.reserveCapacity(scalars.count + 1)
        var offset = 0
        for scalar in scalars {
            offsets.append(offset)
            offset += scalar.utf16.count
        }
        offsets.append(offset)
        let masked = TagExtractor.codeSpanMask(scalars)
        var mentions: [(handle: String, range: Range<Int>)] = []
        var index = 0
        while index < scalars.count {
            defer { index += 1 }
            guard scalars[index] == "@", !masked[index] else { continue }
            if index > 0, !scalars[index - 1].properties.isWhitespace, scalars[index - 1] != "(" { continue }
            guard index + 1 < scalars.count, scalars[index + 1].properties.isAlphabetic else { continue }
            var end = index + 1
            while end < scalars.count, !masked[end], isHandleScalar(scalars[end]) { end += 1 }
            while end > index + 1, scalars[end - 1] == "." || scalars[end - 1] == "-" { end -= 1 }
            var view = String.UnicodeScalarView()
            view.append(contentsOf: scalars[(index + 1)..<end])
            let handle = String(view)
            if !dayWords.contains(handle.lowercased()) { mentions.append((handle, offsets[index]..<offsets[end])) }
            index = end - 1
        }
        return mentions
    }

    static func isHandleScalar(_ scalar: Unicode.Scalar) -> Bool {
        if scalar == "_" || scalar == "-" || scalar == "." { return true }
        let properties = scalar.properties
        return properties.isAlphabetic || properties.numericType != nil
    }
}
