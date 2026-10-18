import Foundation

/// Changes to a `.spacecommand.toml`, made the way a person would: only the
/// arrays it's asked about change (`ignore`, `follow`), and comments and
/// layout stay as written.
public enum ConfigEditor {
    /// A new file holding just these ignores.
    public static func newFile(ignoring entries: [String]) -> String {
        newFile("ignore", entries)
    }

    /// Adds `entries` to the top-level `ignore` array, leaving any already
    /// there alone. A file without one gets it above its first table.
    public static func addIgnores(_ entries: [String], to text: String) -> Result<String, Refusal> {
        add(entries, to: "ignore", in: text)
    }

    /// Takes `entries` out of the top-level `ignore` array.
    public static func removeIgnores(_ entries: [String], from text: String) -> Result<String, Refusal> {
        remove(entries, from: "ignore", in: text)
    }

    /// A new file holding just these entries in the `key` array.
    public static func newFile(_ key: String, _ entries: [String]) -> String {
        "\(key) = [\(entries.map(quoted).joined(separator: ", "))]\n"
    }

    /// Adds `entries` to the top-level `key` array (`ignore`, `follow`),
    /// leaving any already there alone. A file without one gets it above
    /// its first table.
    public static func add(_ entries: [String], to key: String, in text: String) -> Result<String, Refusal> {
        let existing = Set(values(key, in: text))
        let adding = entries.filter { !existing.contains($0) }
        guard !adding.isEmpty else { return .failure(.notApplicable("Nothing to change.")) }
        var lines = TextLines(text)
        let contents = lines.contents

        let start = keyLine(key, contents)

        guard let start else {
            let line = TextLines.Line("\(key) = [\(adding.map(quoted).joined(separator: ", "))]", terminator: lines.newline)
            let firstTable = contents.firstIndex { RootConfig.stripComment($0).trimmingWhitespace().hasPrefix("[") }
            if let firstTable {
                lines.lines.insert(contentsOf: [line, TextLines.Line("", terminator: lines.newline)], at: firstTable)
            } else {
                if let last = lines.lines.indices.last, lines.lines[last].terminator.isEmpty {
                    lines.lines[last].terminator = lines.newline
                }
                lines.lines.append(line)
            }
            return .success(lines.text)
        }

        // The line that closes the array: the same one, or a later one.
        var end = start
        var joined = RootConfig.stripComment(contents[start])
        while !RootConfig.bracketsClosed(String(joined.drop { $0 != "[" })), end + 1 < contents.count {
            end += 1
            joined += " " + RootConfig.stripComment(contents[end])
        }
        let closing = contents[end]
        guard let bracket = closing.lastIndex(of: "]") else { return .failure(.notApplicable("Couldn't read \(key).")) }
        let before = closing[..<bracket]
        let inside = before.trimmingWhitespace()
        if start == end {
            // One line: `ignore = ["a"]` becomes `ignore = ["a", "b"]`.
            let empty = inside.hasSuffix("[")
            let separator = empty ? "" : inside.hasSuffix(",") ? " " : ", "
            let trimmed = String(before.reversed().drop { $0 == " " || $0 == "\t" }.reversed())
            lines[end] = trimmed + separator + adding.map(quoted).joined(separator: ", ")
                + closing[bracket...]
        } else {
            // Several lines: one new line per entry, indented like the last.
            let previous = contents[end - 1]
            let indent = String(previous.prefix { $0 == " " || $0 == "\t" })
            if !RootConfig.stripComment(previous).trimmingWhitespace().hasSuffix(","),
               !RootConfig.stripComment(previous).trimmingWhitespace().hasSuffix("[") {
                lines[end - 1] = previous + ","
            }
            let added = adding.map { TextLines.Line(indent + quoted($0) + ",", terminator: lines.newline) }
            lines.lines.insert(contentsOf: added, at: end)
        }
        return .success(lines.text)
    }

    /// Takes `entries` out of the top-level `key` array. An entry on a line
    /// of its own takes the line with it; one sharing a line leaves the rest
    /// of the line as written.
    public static func remove(_ entries: [String], from key: String, in text: String) -> Result<String, Refusal> {
        let removing = Set(entries).intersection(values(key, in: text))
        guard !removing.isEmpty else { return .failure(.notApplicable("Nothing to change.")) }
        var lines = TextLines(text)
        let contents = lines.contents
        guard let start = keyLine(key, contents) else { return .failure(.notApplicable("Couldn't read \(key).")) }
        var end = start
        var joined = RootConfig.stripComment(contents[start])
        while !RootConfig.bracketsClosed(String(joined.drop { $0 != "[" })), end + 1 < contents.count {
            end += 1
            joined += " " + RootConfig.stripComment(contents[end])
        }
        var dropped: [Int] = []
        for index in start...end {
            let line = contents[index]
            let code = RootConfig.stripComment(line)
            let comment = line.dropFirst(code.count)
            // Where the array's entries start on this line.
            let from = index == start ? (code.firstIndex(of: "[").map { code.index(after: $0) } ?? code.endIndex) : code.startIndex
            let to = index == end ? (code.lastIndex(of: "]") ?? code.endIndex) : code.endIndex
            guard from <= to else { continue }
            let body = code[from..<to]
            var kept: [String] = []
            var changed = false
            for item in splitEntries(body) {
                let value = RootConfig.value(item.trimmingWhitespace())
                if case .string(let entry) = value, removing.contains(entry) { changed = true } else { kept.append(item.trimmingWhitespace()) }
            }
            guard changed else { continue }
            let trailingComma = body.trimmingWhitespace().hasSuffix(",") && index != end
            if kept.isEmpty, index != start, index != end {
                dropped.append(index)
                continue
            }
            let indent = index == start ? "" : String(body.prefix { $0 == " " || $0 == "\t" })
            var rebuilt = kept.joined(separator: ", ")
            if trailingComma, !kept.isEmpty { rebuilt += "," }
            lines[index] = String(code[..<from]) + indent + rebuilt + String(code[to...]) + comment
        }
        for index in dropped.reversed() { lines.lines.remove(at: index) }
        return .success(lines.text)
    }

    /// The arrays this editor changes, as the file has them.
    private static func values(_ key: String, in text: String) -> [String] {
        let config = RootConfig(toml: text)
        return key == "follow" ? config.follow : key == "promote" ? config.promote : config.ignore
    }

    /// The top-level `key = [` line, before any table.
    private static func keyLine(_ key: String, _ contents: [String]) -> Int? {
        for (index, raw) in contents.enumerated() {
            let line = RootConfig.stripComment(raw).trimmingWhitespace()
            if line.hasPrefix("[") { return nil }
            if let equals = line.firstIndex(of: "="),
               line[..<equals].trimmingWhitespace().trimmingCharacters(in: CharacterSet(charactersIn: "\"'")) == key {
                return index
            }
        }
        return nil
    }

    /// A line's array entries, split at commas outside quotes. Empty
    /// pieces (around a trailing comma) are left out.
    private static func splitEntries(_ text: Substring) -> [String] {
        var pieces: [String] = []
        var current = ""
        var quote: Character?
        var escaped = false
        for character in text {
            if let open = quote {
                current.append(character)
                if escaped { escaped = false } else if character == "\\", open == "\"" { escaped = true } else if character == open { quote = nil }
            } else if character == "\"" || character == "'" {
                quote = character
                current.append(character)
            } else if character == "," {
                pieces.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        pieces.append(current)
        return pieces.filter { !$0.trimmingWhitespace().isEmpty }
    }

    static func quoted(_ entry: String) -> String {
        "\"" + entry.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}
