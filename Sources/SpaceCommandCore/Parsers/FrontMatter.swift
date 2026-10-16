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

    public init?(_ document: MarkdownDocument) {
        guard let range = document.frontMatterRange else { return nil }
        format = document[range.lowerBound].text.trimmingWhitespace() == "+++" ? .toml : .yaml
        self.range = range
        fields = []

        let separator: Character = format == .toml ? "=" : ":"
        for index in (range.lowerBound + 1)..<(range.upperBound - 1) {
            let text = document[index].text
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
        guard raw.count >= 2, let first = raw.first, first == "\"" || first == "'", raw.last == first else {
            // A bare YAML value may carry a trailing comment.
            if let comment = raw.range(of: " #") { return raw[..<comment.lowerBound].trimmingWhitespace() }
            return raw
        }
        return String(raw.dropFirst().dropLast())
    }

    static func inlineList(_ raw: String) -> [String]? {
        guard raw.hasPrefix("["), raw.hasSuffix("]") else { return nil }
        let inner = raw.dropFirst().dropLast().trimmingWhitespace()
        guard !inner.isEmpty else { return [] }
        return inner.split(separator: ",").map { unquote($0.trimmingWhitespace()) }
    }
}
