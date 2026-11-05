/// A root's `.spacecommand.toml`, as far as Core needs it: ignores, custom
/// task formats, promoted folders, folders that aren't sites, and the
/// editor its files open in.
///
/// Reads the TOML subset these files use: `key = value` with basic or
/// literal strings and string arrays (multi-line arrays too), `[[tasks]]`
/// tables, and comments. Anything else is skipped. A bad entry becomes a
/// problem to show in Settings, never a reason to read nothing.
public struct RootConfig: Sendable {
    public var ignore: [String] = []
    public var tasks: [TaskFormat] = []
    /// Folders marked as projects (`promote = ["books/novel"]`).
    public var promote: [String] = []
    /// Folders treated as plain Markdown blogs (`blogs = ["notes/news"]`),
    /// beside those Treat as Blog keeps app-side (question 150).
    public var blogs: [String] = []
    /// Symlinked folders the user chose to follow (`follow = ["shared/"]`).
    /// The target is watched as a granted folder of its own.
    public var follow: [String] = []
    /// Folders whose Hugo sites are fixtures, not microsites
    /// (`not_sites = ["demo/"]`), added to Settings › Folders' list.
    public var notSites: [String] = []
    /// The editor the root's files open in (`editor = "zed"`).
    public var editor: Editor?
    /// One line each, for Settings: "tasks #2: shape \"lists\" isn't a shape".
    public var problems: [String] = []
    /// The `[[tasks]]` tables as written, in order, good and bad, for
    /// Settings › Tasks › Your formats.
    public var taskEntries: [TaskEntry] = []

    /// One `[[tasks]]` table: what it says, where, and why it can't be
    /// used if it can't.
    public struct TaskEntry: Sendable {
        /// The `[[tasks]]` line, 0-based.
        public var line: Int
        public var glob: String?
        public var shape: String?
        public var kind: String?
        public var pattern: String?
        /// Each key's line, 0-based.
        public var lines: [String: Int] = [:]
        /// Why it's skipped ("unknown shape \"checklist\""); nil when it's read.
        public var problem: String?
        /// The format it reads as, when it's good.
        public var format: TaskFormat?

        /// A shape problem, which picking a shape fixes: none given, or one
        /// that isn't a shape.
        public var needsShape: Bool {
            problem != nil && glob != nil && pattern == nil && (shape == nil || TaskShape(rawValue: shape!) == nil
                || shape == TaskShape.pattern.rawValue)
        }

        /// The line the problem is on: the bad key's, else the table's.
        public var problemLine: Int {
            guard problem != nil else { return line }
            if glob == nil { return line }
            if let shape, TaskShape(rawValue: shape) == nil || shape == TaskShape.pattern.rawValue { return lines["shape"] ?? line }
            if let kind, ItemKind(rawValue: kind) == nil { return lines["kind"] ?? line }
            if pattern != nil { return lines["pattern"] ?? line }
            return line
        }
    }

    public init() {}

    public init(toml: String) {
        var table = ""
        var rawTasks: [[String: Value]] = []
        var taskLines: [(table: Int, keys: [String: Int])] = []
        var pending: (key: String, text: String)?

        for (number, raw) in TextLines(toml).contents.enumerated() {
            let line = Self.stripComment(raw).trimmingWhitespace()
            if var open = pending {
                open.text += " " + line
                if Self.bracketsClosed(open.text) {
                    pending = nil
                    store(open.key, Self.value(open.text), table: table, tasks: &rawTasks)
                } else {
                    pending = open
                }
                continue
            }
            if line.isEmpty { continue }
            if line.hasPrefix("[[") {
                table = line.trimmingCharacters(in: "[] ")
                if table == "tasks" {
                    rawTasks.append([:])
                    taskLines.append((number, [:]))
                }
                continue
            }
            if line.hasPrefix("[") {
                table = line.trimmingCharacters(in: "[] ")
                continue
            }
            guard let equals = line.firstIndex(of: "=") else { continue }
            let key = line[..<equals].trimmingWhitespace().trimmingCharacters(in: "\"'")
            let rest = line[line.index(after: equals)...].trimmingWhitespace()
            if table == "tasks", !taskLines.isEmpty { taskLines[taskLines.count - 1].keys[key] = number }
            if rest.hasPrefix("["), !Self.bracketsClosed(rest) {
                pending = (key, rest)
                continue
            }
            store(key, Self.value(rest), table: table, tasks: &rawTasks)
        }

        for (number, entry) in rawTasks.enumerated() {
            func string(_ key: String) -> String? {
                if case .string(let value)? = entry[key] { return value } else { return nil }
            }
            var written = TaskEntry(line: taskLines[number].table, glob: string("glob"), shape: string("shape"),
                                    kind: string("kind"), pattern: string("pattern"), lines: taskLines[number].keys)
            defer { taskEntries.append(written) }
            func problem(_ reason: String) {
                written.problem = reason
                problems.append("tasks #\(number + 1): \(reason)")
            }
            guard let glob = written.glob else {
                problem("needs a glob")
                continue
            }
            var kind = ItemKind.todo
            if let name = written.kind {
                guard let parsed = ItemKind(rawValue: name) else {
                    problem("unknown kind \"\(name)\"")
                    continue
                }
                kind = parsed
            }
            if let source = written.pattern {
                do {
                    written.format = TaskFormat(glob: Glob(glob), reader: .pattern(try LinePattern(source)), kind: kind)
                } catch .missingTextGroup {
                    problem("the pattern needs a (?<text>...) group")
                } catch {
                    problem("the pattern isn't a valid regex")
                }
            } else if let name = written.shape {
                guard let shape = TaskShape(rawValue: name), shape != .pattern else {
                    problem("unknown shape \"\(name)\"")
                    continue
                }
                written.format = TaskFormat(glob: Glob(glob), reader: .shape(shape), kind: kind)
            } else {
                problem("needs a shape or a pattern")
            }
            if let format = written.format { tasks.append(format) }
        }
    }

    enum Value {
        case string(String)
        case array([String])
        case other
    }

    private mutating func store(_ key: String, _ value: Value, table: String, tasks: inout [[String: Value]]) {
        switch (table, key, value) {
        case ("tasks", _, _):
            if !tasks.isEmpty { tasks[tasks.count - 1][key] = value }
        case ("", "ignore", .array(let items)):
            ignore = items
        case ("", "promote", .array(let items)):
            promote = items
        case ("", "blogs", .array(let items)):
            blogs = items
        case ("", "follow", .array(let items)):
            follow = items
        case ("", "not_sites", .array(let items)):
            notSites = items
        case ("", "editor", .string(let name)):
            if let known = Editor(rawValue: name) {
                editor = known
            } else {
                problems.append("editor \"\(name)\" isn't one of \(Editor.allCases.map(\.rawValue).joined(separator: ", "))")
            }
        default:
            break
        }
    }

    static func value(_ text: String) -> Value {
        if text.hasPrefix("[") {
            var items: [String] = []
            var rest = Substring(text.dropFirst())
            while let (string, after) = scanString(rest) {
                items.append(string)
                rest = after
            }
            return .array(items)
        }
        if let (string, _) = scanString(Substring(text)) { return .string(string) }
        return .other
    }

    /// The first TOML string in `text`, and what follows it.
    static func scanString(_ text: Substring) -> (String, Substring)? {
        guard let start = text.firstIndex(where: { $0 == "\"" || $0 == "'" }) else { return nil }
        let quote = text[start]
        var result = ""
        var index = text.index(after: start)
        while index < text.endIndex {
            let character = text[index]
            if character == quote { return (result, text[text.index(after: index)...]) }
            if character == "\\", quote == "\"", text.index(after: index) < text.endIndex {
                index = text.index(after: index)
                switch text[index] {
                case "n": result.append("\n")
                case "t": result.append("\t")
                default: result.append(text[index])
                }
            } else {
                result.append(character)
            }
            index = text.index(after: index)
        }
        return nil
    }

    /// Drops a `#` comment that isn't inside a string.
    static func stripComment(_ line: String) -> String {
        var quote: Character?
        var escaped = false
        for (offset, character) in line.enumerated() {
            if escaped { escaped = false; continue }
            if let open = quote {
                if character == "\\", open == "\"" { escaped = true }
                else if character == open { quote = nil }
            } else if character == "\"" || character == "'" {
                quote = character
            } else if character == "#" {
                return String(line.prefix(offset))
            }
        }
        return line
    }

    static func bracketsClosed(_ text: String) -> Bool {
        var depth = 0
        var quote: Character?
        for character in text {
            if let open = quote {
                if character == open { quote = nil }
            } else if character == "\"" || character == "'" {
                quote = character
            } else if character == "[" {
                depth += 1
            } else if character == "]" {
                depth -= 1
            }
        }
        return depth <= 0
    }
}

private extension StringProtocol {
    func trimmingCharacters(in set: String) -> String {
        String(drop { set.contains($0) }.reversed().drop { set.contains($0) }.reversed())
    }
}
