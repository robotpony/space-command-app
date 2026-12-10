/// One line of a Markdown file, classified.
///
/// The classification is line-local except for `region`, which comes from
/// the scan: lines inside front-matter or a fenced code block never carry
/// items or tags.
public struct MarkdownLine: Sendable {
    public enum Region: Sendable, Equatable {
        case body
        case frontMatter
        /// A fence line itself, or a line inside a fenced code block.
        case code
    }

    public let index: Int
    public let text: String
    public let region: Region
    public let heading: Heading?
    public let listItem: ListItem?
    /// Tags on the line, empty outside the body.
    public let tags: [Tag]

    public var isBlank: Bool { text.allSatisfy(\.isWhitespace) }
    public var isBody: Bool { region == .body }

    public struct Heading: Sendable, Equatable {
        public let level: Int
        /// Heading text after the `#`s, trimmed.
        public let text: String
    }

    public struct ListItem: Sendable, Equatable {
        /// Leading whitespace in columns (a tab counts as four).
        public let indent: Int
        public let ordered: Bool
        public let checkbox: Checkbox?
        /// UTF-16 offset in the line where the item's text starts, after the
        /// marker and any checkbox.
        public let contentOffset: Int
        /// UTF-16 offset of the checkbox's state character, if there is one.
        public let checkboxOffset: Int?
    }

    public enum Checkbox: Sendable, Equatable {
        case open
        case done
        /// Any other state character (`[/]`, `[>]`, ...): read as open.
        /// `[-]` (cancelled) reads as done.
        case other(Character)

        init(_ character: Character) {
            switch character {
            case " ": self = .open
            case "x", "X", "-": self = .done
            default: self = .other(character)
            }
        }

        public var isDone: Bool { self == .done }
    }

    /// The line's text after list marker and checkbox (or heading marker).
    public var content: String {
        if let heading { return heading.text }
        if let listItem {
            let utf16 = text.utf16
            let start = utf16.index(utf16.startIndex, offsetBy: listItem.contentOffset)
            return String(text[start...])
        }
        return text.trimmingWhitespace()
    }
}

extension MarkdownLine {
    init(index: Int, text: String, region: Region) {
        self.index = index
        self.text = text
        self.region = region
        if region == .body {
            heading = Self.parseHeading(text)
            listItem = heading == nil ? Self.parseListItem(text) : nil
            tags = TagExtractor.tags(in: text)
        } else {
            heading = nil
            listItem = nil
            tags = []
        }
    }

    static func parseHeading(_ text: String) -> Heading? {
        var scalars = Substring(text).unicodeScalars[...]
        var spaces = 0
        while scalars.first == " ", spaces < 4 { scalars = scalars.dropFirst(); spaces += 1 }
        guard spaces < 4 else { return nil }
        var level = 0
        while scalars.first == "#" { scalars = scalars.dropFirst(); level += 1 }
        guard (1...6).contains(level) else { return nil }
        if let next = scalars.first, next != " ", next != "\t" { return nil }
        var body = String(String.UnicodeScalarView(scalars)).trimmingWhitespace()
        // An optional closing sequence of #s (`## Title ##`).
        if let space = body.lastIndex(where: { $0 == " " || $0 == "\t" }),
           body[body.index(after: space)...].allSatisfy({ $0 == "#" }) {
            body = String(body[..<space]).trimmingWhitespace()
        } else if body.allSatisfy({ $0 == "#" }) {
            body = ""
        }
        return Heading(level: level, text: body)
    }

    static func parseListItem(_ text: String) -> ListItem? {
        let utf16 = Array(text.utf16)
        var index = 0
        var indent = 0
        // Behind quote markers (`> - [ ] Task` in a quote or callout), the
        // item starts after them; offsets stay the whole line's.
        var probe = 0
        while probe < utf16.count, utf16[probe] == 0x20 || utf16[probe] == 0x09 { probe += 1 }
        if probe < utf16.count, utf16[probe] == 0x3E {
            while probe < utf16.count, utf16[probe] == 0x3E {
                probe += 1
                if probe < utf16.count, utf16[probe] == 0x20 { probe += 1 }
            }
            index = probe
        }
        while index < utf16.count, utf16[index] == 0x20 || utf16[index] == 0x09 {
            indent += utf16[index] == 0x09 ? 4 : 1
            index += 1
        }
        guard index < utf16.count else { return nil }

        var ordered = false
        switch utf16[index] {
        case 0x2D, 0x2A, 0x2B: // - * +
            index += 1
        case 0x30...0x39:
            var digits = 0
            while index < utf16.count, (0x30...0x39).contains(utf16[index]), digits < 9 {
                index += 1
                digits += 1
            }
            guard index < utf16.count, utf16[index] == 0x2E || utf16[index] == 0x29 else { return nil }
            index += 1
            ordered = true
        default:
            return nil
        }
        // The marker needs whitespace after it, or the end of the line.
        if index < utf16.count {
            guard utf16[index] == 0x20 || utf16[index] == 0x09 else { return nil }
            while index < utf16.count, utf16[index] == 0x20 || utf16[index] == 0x09 { index += 1 }
        }

        var checkbox: Checkbox?
        var checkboxOffset: Int?
        if index + 2 < utf16.count, utf16[index] == 0x5B, utf16[index + 2] == 0x5D,
           index + 3 == utf16.count || utf16[index + 3] == 0x20 || utf16[index + 3] == 0x09,
           let scalar = Unicode.Scalar(utf16[index + 1]) {
            checkbox = Checkbox(Character(scalar))
            checkboxOffset = index + 1
            index += 3
            while index < utf16.count, utf16[index] == 0x20 || utf16[index] == 0x09 { index += 1 }
        }
        return ListItem(indent: indent, ordered: ordered, checkbox: checkbox,
                        contentOffset: index, checkboxOffset: checkboxOffset)
    }
}

extension StringProtocol {
    func trimmingWhitespace() -> String {
        guard let start = firstIndex(where: { !$0.isWhitespace }),
              let end = lastIndex(where: { !$0.isWhitespace }) else { return "" }
        return String(self[start...end])
    }
}
