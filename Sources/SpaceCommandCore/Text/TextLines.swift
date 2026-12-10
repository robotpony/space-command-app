/// A text split into lines that joins back to exactly the same string.
///
/// Each line keeps its own terminator (`\n`, `\r\n`, `\r`, or none on a last
/// line without a trailing newline), and a leading byte-order mark is held
/// apart so the first line parses like any other. Mutations edit `content`
/// and leave terminators alone, which is how line endings, the BOM and the
/// trailing newline survive a write unchanged.
public struct TextLines: Equatable, Sendable {
    public struct Line: Equatable, Sendable {
        public var content: String
        public var terminator: String

        public init(_ content: String, terminator: String = "\n") {
            self.content = content
            self.terminator = terminator
        }
    }

    public var lines: [Line]
    public var hasBOM: Bool

    public init(_ text: String) {
        var scalars = Substring(text).unicodeScalars[...]
        hasBOM = scalars.first == "\u{FEFF}"
        if hasBOM { scalars = scalars.dropFirst() }

        var lines: [Line] = []
        var current = String.UnicodeScalarView()
        var iterator = scalars.makeIterator()
        var pending = iterator.next()
        while let scalar = pending {
            pending = iterator.next()
            switch scalar {
            case "\n":
                lines.append(Line(String(current), terminator: "\n"))
                current = String.UnicodeScalarView()
            case "\r":
                if pending == "\n" {
                    pending = iterator.next()
                    lines.append(Line(String(current), terminator: "\r\n"))
                } else {
                    lines.append(Line(String(current), terminator: "\r"))
                }
                current = String.UnicodeScalarView()
            default:
                current.append(scalar)
            }
        }
        if !current.isEmpty {
            lines.append(Line(String(current), terminator: ""))
        }
        self.lines = lines
    }

    public var text: String {
        var result = hasBOM ? "\u{FEFF}" : ""
        for line in lines {
            result += line.content
            result += line.terminator
        }
        return result
    }

    public var count: Int { lines.count }

    public subscript(index: Int) -> String {
        get { lines[index].content }
        set { lines[index].content = newValue }
    }

    /// Line contents only, for parsers.
    public var contents: [String] { lines.map(\.content) }

    /// The most common terminator, used for lines the app inserts.
    public var newline: String {
        var counts: [String: Int] = [:]
        for line in lines where !line.terminator.isEmpty {
            counts[line.terminator, default: 0] += 1
        }
        return counts.max { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }?.key ?? "\n"
    }

    /// True when the text ends with a line terminator (or is empty).
    public var endsWithNewline: Bool {
        lines.last.map { !$0.terminator.isEmpty } ?? true
    }

    /// Replaces `range` with new line contents, all ended with the file's
    /// usual newline. Keeps a missing final newline missing.
    public mutating func replace(_ range: Range<Int>, with contents: [String]) {
        let wasUnterminated = !endsWithNewline
        let eol = newline
        let replacement = contents.map { Line($0, terminator: eol) }
        lines.replaceSubrange(range, with: replacement)
        normalizeEnding(unterminated: wasUnterminated, eol: eol)
    }

    /// Changes every line's contents to `contents`, replacing only the run
    /// between the lines both have in common at the start and the end, so
    /// every other line keeps its own terminator.
    public mutating func setContents(_ contents: [String]) {
        let old = self.contents
        var start = 0
        while start < old.count, start < contents.count, old[start] == contents[start] { start += 1 }
        var oldEnd = old.count, newEnd = contents.count
        while oldEnd > start, newEnd > start, old[oldEnd - 1] == contents[newEnd - 1] { oldEnd -= 1; newEnd -= 1 }
        guard start < oldEnd || start < newEnd else { return }
        replace(start..<oldEnd, with: Array(contents[start..<newEnd]))
    }

    /// Moves the lines in `range` so they start at `destination`, an index in
    /// the array as it was before the move. Terminators travel with lines,
    /// except at the end of the file, which keeps its original ending.
    public mutating func move(_ range: Range<Int>, to destination: Int) {
        precondition(destination <= range.lowerBound || destination >= range.upperBound)
        let wasUnterminated = !endsWithNewline
        let eol = newline
        var block = Array(lines[range])
        for index in block.indices where block[index].terminator.isEmpty {
            block[index].terminator = eol
        }
        if let last = lines.indices.last, range.contains(last) == false, lines[last].terminator.isEmpty {
            lines[last].terminator = eol
        }
        lines.removeSubrange(range)
        let target = destination > range.lowerBound ? destination - range.count : destination
        lines.insert(contentsOf: block, at: target)
        normalizeEnding(unterminated: wasUnterminated, eol: eol)
    }

    private mutating func normalizeEnding(unterminated: Bool, eol: String) {
        for index in lines.indices.dropLast() where lines[index].terminator.isEmpty {
            lines[index].terminator = eol
        }
        if let last = lines.indices.last {
            if unterminated {
                lines[last].terminator = ""
            } else if lines[last].terminator.isEmpty {
                lines[last].terminator = eol
            }
        }
    }
}
