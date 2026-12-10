import Foundation

/// The top-level keys of a file's front-matter, YAML (`---`) or TOML (`+++`).
///
/// Not a general YAML or TOML parser: it reads `key: value` and
/// `key = value` lines, quoted or bare scalars, inline lists (`[a, b]`) and
/// YAML block lists (`- a` lines under a key). Nested tables and multi-line
/// strings keep their raw text. That covers Hugo's front-matter and the
/// `reviewed:` / `updated:` dates health reads.
public struct FrontMatter: Sendable, Equatable {
    public enum Format: Sendable, Equatable {
        case yaml, toml
    }

    public struct Field: Sendable, Equatable {
        public var key: String
        /// The value with quotes removed, or the raw text for anything else.
        public var value: String
        /// Items, for a list.
        public var list: [String]?
        /// Zero-based line of the key.
        public var line: Int
    }

    public var format: Format
    /// Lines, delimiters included.
    public var range: Range<Int>
    public var fields: [Field]
    /// Where a new top-level key goes: the closing delimiter, or in TOML
    /// the first `[table]`, since a key after it belongs to that table.
    public var keysEnd: Int

    public init?(_ document: MarkdownDocument) {
        guard let range = document.frontMatterRange else { return nil }
        format = document[range.lowerBound].text.trimmingWhitespace() == "+++" ? .toml : .yaml
        self.range = range
        fields = []
        keysEnd = range.upperBound - 1

        let separator: Character = format == .toml ? "=" : ":"
        for index in (range.lowerBound + 1)..<(range.upperBound - 1) {
            let text = document[index].text
            // Everything after a TOML table header is that table's, not the
            // page's (`[params]`, `[cascade]`, `[[menu.main]]`).
            if format == .toml, text.trimmingWhitespace().hasPrefix("[") {
                keysEnd = index
                break
            }
            if format == .yaml, let last = fields.indices.last,
               let first = text.first, first == " " || first == "-" {
                let trimmed = text.trimmingWhitespace()
                if trimmed.hasPrefix("- "), fields[last].value.isEmpty || fields[last].list != nil {
                    fields[last].list = (fields[last].list ?? []) + [Self.unquote(String(trimmed.dropFirst(2)))]
                }
                continue
            }
            guard let first = text.first, !first.isWhitespace, first != "#", first != "[",
                  let split = text.firstIndex(of: separator) else { continue }
            let key = Self.unquote(text[..<split].trimmingWhitespace())
            let raw = text[text.index(after: split)...].trimmingWhitespace()
            fields.append(Field(key: key, value: Self.unquote(raw), list: Self.inlineList(raw), line: index))
        }
    }

    public subscript(key: String) -> Field? {
        fields.first { $0.key == key }
    }

    public func string(_ key: String) -> String? {
        self[key]?.value.nilIfEmpty
    }

    /// `true`/`false`, as YAML and TOML write them.
    public func bool(_ key: String) -> Bool? {
        switch self[key]?.value.lowercased() {
        case "true", "yes": true
        case "false", "no": false
        default: nil
        }
    }

    /// The calendar day of a date value (`2026-09-04`, or a full timestamp,
    /// whose time and zone are ignored).
    public func day(_ key: String) -> DateComponents? {
        guard let value = self[key]?.value,
              let match = value.prefixMatch(of: /(\d{4})-(\d{2})-(\d{2})/),
              let year = Int(match.1), let month = Int(match.2), let day = Int(match.3) else { return nil }
        return DateComponents(year: year, month: month, day: day)
    }

    public func list(_ key: String) -> [String]? {
        self[key]?.list
    }

    static func unquote(_ raw: String) -> String {
        let value = String(withoutComment(raw).value)
        guard value.count >= 2, let first = value.first, first == "\"" || first == "'", value.last == first else { return value }
        return String(value.dropFirst().dropLast())
    }

    /// A value and the trailing comment after it (` # …`, its space
    /// included), as YAML and TOML both write one; a `#` inside quotes, or
    /// with no space before it, is part of the value.
    public static func withoutComment(_ raw: some StringProtocol) -> (value: Substring, comment: Substring) {
        let text = Substring(raw)
        var quote: Character?
        var previous: Character = " "
        for at in text.indices {
            let character = text[at]
            if let open = quote {
                if character == open, previous != "\\" { quote = nil }
            } else if character == "\"" || character == "'" {
                quote = character
            } else if character == "#", previous == " " || previous == "\t" {
                let value = text[..<at]
                let trimmed = value.reversed().prefix { $0 == " " || $0 == "\t" }.count
                let cut = text.index(at, offsetBy: -trimmed)
                return (text[..<cut], text[cut...])
            }
            previous = character
        }
        return (text, text[text.endIndex...])
    }

    static func inlineList(_ raw: String) -> [String]? {
        guard raw.hasPrefix("["), raw.hasSuffix("]") else { return nil }
        let inner = raw.dropFirst().dropLast().trimmingWhitespace()
        guard !inner.isEmpty else { return [] }
        return inner.split(separator: ",").map { unquote($0.trimmingWhitespace()) }
    }
}
