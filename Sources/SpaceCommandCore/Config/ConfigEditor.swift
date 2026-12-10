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

    /// A new file holding just these entries in the `key` array, one a line.
    public static func newFile(_ key: String, _ entries: [String]) -> String {
        multiline(key, entries.map(quoted), newline: "\n").joined(separator: "\n") + "\n"
    }

    /// `key = [`, an entry a line, then `]`: readable, and easy to edit in vim.
    private static func multiline(_ key: String, _ items: [String], newline: String, comment: String = "") -> [String] {
        ["\(key) = [" + comment] + items.map { "  \($0)," } + ["]"]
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
            let block = multiline(key, adding.map(quoted), newline: lines.newline).map { TextLines.Line($0, terminator: lines.newline) }
            let firstTable = contents.firstIndex { RootConfig.stripComment($0).trimmingWhitespace().hasPrefix("[") }
            if let firstTable {
                lines.lines.insert(contentsOf: block + [TextLines.Line("", terminator: lines.newline)], at: firstTable)
            } else {
                if let last = lines.lines.indices.last, lines.lines[last].terminator.isEmpty {
                    lines.lines[last].terminator = lines.newline
                }
                lines.lines.append(contentsOf: block)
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
        guard closing.contains("]") else { return .failure(.notApplicable("Couldn't read \(key).")) }
        if start == end {
            // One line becomes an entry a line, each entry as written, and a
            // comment after the array moves up to its first line.
            let code = RootConfig.stripComment(closing)
            let comment = String(closing.dropFirst(code.count))
            guard let open = code.firstIndex(of: "["), let shut = code.lastIndex(of: "]"), open < shut else {
                return .failure(.notApplicable("Couldn't read \(key)."))
            }
            let written = splitEntries(code[code.index(after: open)..<shut]).map { $0.trimmingWhitespace() }
            let head = String(code[..<open]).trimmingWhitespace()
            let block = [head + " [" + (comment.isEmpty ? "" : " " + comment.trimmingWhitespace())]
                + (written + adding.map(quoted)).map { "  \($0)," } + ["]"]
            lines.lines.replaceSubrange(end...end, with: block.map { TextLines.Line($0, terminator: lines.lines[end].terminator) })
        } else {
            // Several lines: one new line per entry, indented like the last.
            let previous = contents[end - 1]
            let indent = String(previous.prefix { $0 == " " || $0 == "\t" })
            // The last line with an entry on it, past commented-out ones,
            // gets its comma before any comment of its own.
            if let last = (0..<end).last(where: { !RootConfig.stripComment(contents[$0]).trimmingWhitespace().isEmpty }) {
                let line = contents[last]
                let code = RootConfig.stripComment(line)
                let trimmed = code.trimmingWhitespace()
                if !trimmed.hasSuffix(","), !trimmed.hasSuffix("[") {
                    let kept = code.reversed().drop { $0 == " " || $0 == "\t" }.count
                    let cut = line.index(line.startIndex, offsetBy: kept)
                    lines[last] = String(line[..<cut]) + "," + line[cut...]
                }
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
        return rewrite(key, in: text) { removing.contains($0) ? .some(nil) : nil }
    }

    /// Puts `new` in place of `old` in the top-level `key` array, where it
    /// stands (Settings › Folders, an ignore edited in place). One already
    /// there just loses `old`.
    public static func replace(_ old: String, with new: String, in key: String, text: String) -> Result<String, Refusal> {
        let existing = values(key, in: text)
        guard existing.contains(old), old != new else { return .failure(.notApplicable("Nothing to change.")) }
        if existing.contains(new) { return remove([old], from: key, in: text) }
        return rewrite(key, in: text) { $0 == old ? .some(new) : nil }
    }

    /// Rewrites the `key` array's entries: `change` returns nil to keep an
    /// entry, `.some(nil)` to take it out, or `.some(new)` to put `new` in
    /// its place.
    private static func rewrite(_ key: String, in text: String, _ change: (String) -> String??) -> Result<String, Refusal> {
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
                if case .string(let entry) = value, let replacement = change(entry) {
                    changed = true
                    if let replacement { kept.append(quoted(replacement)) }
                } else {
                    kept.append(item.trimmingWhitespace())
                }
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
            // The space before a comment that follows, as written.
            if !kept.isEmpty { rebuilt += String(body.reversed().prefix { $0 == " " || $0 == "\t" }.reversed()) }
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

// MARK: Task formats

extension ConfigEditor {
    /// One `[[tasks]]` table, as Settings › Tasks › Your formats adds it.
    public static func taskTable(glob: String, shape: TaskShape, kind: ItemKind) -> [String] {
        ["[[tasks]]", "glob = \(quoted(glob))", "shape = \(quoted(shape.rawValue))", "kind = \(quoted(kind.rawValue))"]
    }

    /// A new file holding just this format.
    public static func newFile(glob: String, shape: TaskShape, kind: ItemKind) -> String {
        taskTable(glob: glob, shape: shape, kind: kind).joined(separator: "\n") + "\n"
    }

    /// Adds a `[[tasks]]` table at the end, after a blank line; the rest of
    /// the file stays as written.
    public static func addTask(glob: String, shape: TaskShape, kind: ItemKind, to text: String) -> Result<String, Refusal> {
        var lines = TextLines(text)
        if let last = lines.lines.indices.last, lines.lines[last].terminator.isEmpty {
            lines.lines[last].terminator = lines.newline
        }
        if let last = lines.lines.last, !last.content.trimmingWhitespace().isEmpty {
            lines.lines.append(TextLines.Line("", terminator: lines.newline))
        }
        lines.lines += taskTable(glob: glob, shape: shape, kind: kind).map { TextLines.Line($0, terminator: lines.newline) }
        return .success(lines.text)
    }

    /// Takes out the `[[tasks]]` table at `line` (0-based), which must still
    /// be the one for `glob`: its lines up to the next table or the end.
    public static func removeTask(at line: Int, glob: String?, from text: String) -> Result<String, Refusal> {
        guard let range = taskRange(at: line, glob: glob, in: text) else { return .failure(gone) }
        var lines = TextLines(text)
        lines.lines.removeSubrange(range)
        // At the end, the blank line that set it off goes too.
        if range.lowerBound == lines.lines.count, range.lowerBound > 0,
           lines.lines[range.lowerBound - 1].content.trimmingWhitespace().isEmpty {
            lines.lines.removeLast()
        }
        return .success(lines.text)
    }

    /// Settings' Read as on a bad entry: sets its `shape`, rewriting only
    /// that line, or adding it after the glob when there's none.
    public static func setShape(_ shape: TaskShape, forTaskAt line: Int, glob: String?, in text: String) -> Result<String, Refusal> {
        guard let range = taskRange(at: line, glob: glob, in: text) else { return .failure(gone) }
        var lines = TextLines(text)
        let contents = lines.contents
        let written = "shape = \(quoted(shape.rawValue))"
        if let at = range.first(where: { key(of: contents[$0]) == "shape" }) {
            let raw = contents[at]
            let indent = String(raw.prefix { $0 == " " || $0 == "\t" })
            let comment = raw.dropFirst(RootConfig.stripComment(raw).count)
            lines[at] = indent + written + (comment.isEmpty ? "" : " " + comment.trimmingWhitespace())
        } else {
            let after = range.first(where: { key(of: contents[$0]) == "glob" }) ?? range.lowerBound
            let indent = String(contents[after].prefix { $0 == " " || $0 == "\t" })
            lines.lines.insert(TextLines.Line(indent + written, terminator: lines.newline), at: after + 1)
        }
        return .success(lines.text)
    }

    private static let gone = Refusal.notApplicable("That format has changed in the file. Nothing was changed.")

    /// The lines of the `[[tasks]]` table at `line`, up to the next table,
    /// or nil when that line isn't one, or isn't for `glob` any more.
    private static func taskRange(at line: Int, glob: String?, in text: String) -> Range<Int>? {
        let contents = TextLines(text).contents
        guard contents.indices.contains(line),
              RootConfig.stripComment(contents[line]).trimmingWhitespace() == "[[tasks]]",
              let entry = RootConfig(toml: text).taskEntries.first(where: { $0.line == line }),
              entry.glob == glob else { return nil }
        var end = line + 1
        while end < contents.count, !RootConfig.stripComment(contents[end]).trimmingWhitespace().hasPrefix("[") { end += 1 }
        return line..<end
    }

    /// A `key = value` line's key.
    private static func key(of line: String) -> String? {
        let code = RootConfig.stripComment(line)
        guard let equals = code.firstIndex(of: "=") else { return nil }
        return code[..<equals].trimmingWhitespace().trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
    }
}
