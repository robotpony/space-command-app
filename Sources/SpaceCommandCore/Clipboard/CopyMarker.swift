import Foundation

/// The ␣⌘ marker line that leads a handoff copy (docs/design/clipboard.md,
/// Scope annotation): `␣⌘ <Kind>`, then fields separated by " · ": the
/// sender, the date (`YYYY-MM-DD`), and `in <scope>`, each optional, `in`
/// always last. "␣⌘ Questions · commander · 2026-10-23 · in w42".
public struct CopyMarker: Equatable, Sendable {
    public static let prefix = "␣⌘"
    /// Q&A on, with the dot.
    public static let questions = "Questions"
    /// Filing only: the line is hidden on the tile and left out of Copy.
    public static let copy = "Copy"
    /// The agent map: no scope, no dot, drawn as a grouped list (`AgentMap`).
    public static let agents = "Agents"

    public var kind: String
    public var sender: String?
    /// As written, `YYYY-MM-DD`.
    public var date: String?
    /// The scope it's filed under: a scope's name or a folder path.
    public var scope: String?

    /// A `␣⌘ Copy` line only says where the copy goes.
    public var isFilingOnly: Bool { kind == Self.copy }

    /// The marker on `text`'s first line that isn't blank, if it has one.
    public static func parse(_ text: String) -> CopyMarker? {
        guard let line = firstLine(of: text) else { return nil }
        return parse(line: String(text[line]))
    }

    /// `text` without its marker line when the marker only files, along with
    /// any blank lines after it; otherwise `text` as it is.
    public static func removingFilingLine(_ text: String) -> String {
        guard let line = firstLine(of: text), parse(line: String(text[line]))?.isFilingOnly == true else { return text }
        var rest = text[line.upperBound...]
        while let next = rest.firstIndex(where: \.isNewline), rest[..<next].allSatisfy(\.isWhitespace) {
            rest = rest[rest.index(after: next)...]
        }
        // A last line of only whitespace goes too, so a copy of just the marker is empty.
        return rest.allSatisfy(\.isWhitespace) ? "" : String(rest)
    }

    private static func parse(line: String) -> CopyMarker? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix(prefix + " ") else { return nil }
        var fields = trimmed.dropFirst(prefix.count + 1).components(separatedBy: " · ")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let kind = fields.removeFirst()
        guard !kind.isEmpty, !kind.contains(" ") else { return nil }
        var marker = CopyMarker(kind: kind)
        if let last = fields.last, last.hasPrefix("in "), !last.dropFirst(3).trimmingCharacters(in: .whitespaces).isEmpty {
            marker.scope = last.dropFirst(3).trimmingCharacters(in: .whitespaces)
            fields.removeLast()
        }
        for field in fields where !field.isEmpty {
            if marker.date == nil, isDate(field) { marker.date = field }
            else if marker.sender == nil { marker.sender = field }
        }
        return marker
    }

    /// The range of the first line that isn't blank, without its line break.
    private static func firstLine(of text: String) -> Range<String.Index>? {
        var start = text.startIndex
        while start < text.endIndex {
            let end = text[start...].firstIndex(where: \.isNewline) ?? text.endIndex
            if !text[start..<end].allSatisfy(\.isWhitespace) { return start..<end }
            guard end < text.endIndex else { return nil }
            start = text.index(after: end)
        }
        return nil
    }

    private static func isDate(_ field: String) -> Bool {
        field.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil
    }

    /// A scope that's a folder path rather than a name: absolute, or under `~/`.
    public static func isPath(_ scope: String) -> Bool {
        scope.hasPrefix("/") || scope == "~" || scope.hasPrefix("~/")
    }

    /// A path scope as an absolute path, `~` read as `home`, without a trailing slash.
    public static func expand(_ scope: String, home: String) -> String {
        var path = scope == "~" ? home : scope.hasPrefix("~/") ? home + scope.dropFirst(1) : scope
        while path.count > 1, path.hasSuffix("/") { path.removeLast() }
        return path
    }
}
