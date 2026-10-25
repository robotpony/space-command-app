/// How a file is read: by a built-in shape, or by a custom pattern.
///
/// Custom formats come from a root's `.spacecommand.toml`:
///
/// ```toml
/// [[tasks]]
/// glob  = "**/BUGS.md"
/// shape = "header-report"
///
/// [[tasks]]
/// glob    = "notes/*.txt"
/// pattern = '^\s*\[(?<done> |x)\] (?<text>.+)$'
/// ```
public struct TaskFormat: Sendable {
    public enum Reader: Sendable {
        case shape(TaskShape)
        case pattern(LinePattern)
    }

    public var glob: Glob
    public var reader: Reader
    /// The kind for items that don't say. Built-in names imply one
    /// (`BUGS.md` is bugs); otherwise todo.
    public var kind: ItemKind
    /// Built-in `checkbox-list` files read as a header report when they
    /// have `###` items. A custom format's shape is taken as written.
    public var detectsHeaderReport: Bool

    public init(glob: Glob, reader: Reader, kind: ItemKind = .todo) {
        self.glob = glob
        self.reader = reader
        self.kind = kind
        detectsHeaderReport = false
    }

    private static func named(_ name: String, kind: ItemKind) -> TaskFormat {
        var format = TaskFormat(glob: Glob(name), reader: .shape(.checkboxList), kind: kind)
        format.detectsHeaderReport = true
        return format
    }

    /// The well-known task files, matched by name in any folder, ignoring case.
    public static let builtIn: [TaskFormat] = [
        TaskFormat(glob: Glob("PLAN.md"), reader: .shape(.plan)),
        named("BUGS.md", kind: .bug),
        named("ISSUES.md", kind: .bug),
        named("TODO.md", kind: .todo),
        named("TODOS.md", kind: .todo),
        named("IDEAS.md", kind: .idea),
        named("TESTING.md", kind: .todo),
        named("TESTS.md", kind: .todo),
        named("TEST.md", kind: .todo),
    ]

    /// Changelogs describe tags in running prose ("Select a #todo goes to
    /// Tasks › Today") rather than track work, so their tagged lines aren't
    /// items unless a project turns them on (docs/design/tasks.md).
    public static let changelogNames = ["CHANGELOG.md", "CHANGES.md", "HISTORY.md"]

    /// A changelog read as tagged lines: by name in any folder, ignoring
    /// case, and not claimed by one of the root's own formats.
    public static func isChangelog(_ path: String, custom: [TaskFormat] = []) -> Bool {
        guard !custom.contains(where: { $0.glob.matches(path) }) else { return false }
        let name = path.split(separator: "/").last.map(String.init) ?? path
        return changelogNames.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
    }

    /// The format for a root-relative path: the root's own formats first, in
    /// order, then the built-in names that aren't turned `off`, then tagged lines.
    public static func resolve(path: String, custom: [TaskFormat] = [], off: Set<WellKnownFile> = []) -> TaskFormat {
        if let format = custom.first(where: { $0.glob.matches(path) }) {
            return format
        }
        let name = path.split(separator: "/").last.map(String.init) ?? path
        if !off.contains(where: { $0.matches(path) }),
           let format = builtIn.first(where: { $0.glob.pattern.caseInsensitiveCompare(name) == .orderedSame }) {
            return format
        }
        return TaskFormat(glob: Glob("**"), reader: .shape(.taggedLines))
    }
}

/// The well-known task files, as Settings › Tasks › Task files switches
/// them: one row each, aliases sharing it (docs/design/settings.md).
public enum WellKnownFile: String, CaseIterable, Sendable, Codable {
    case plan, bugs, todo, ideas, tests

    /// The row's name first, then its aliases.
    public var names: [String] {
        switch self {
        case .plan: ["PLAN.md"]
        case .bugs: ["BUGS.md", "ISSUES.md"]
        case .todo: ["TODO.md", "TODOS.md"]
        case .ideas: ["IDEAS.md"]
        case .tests: ["TESTING.md", "TESTS.md", "TEST.md"]
        }
    }

    /// How it's read, in words.
    public var shape: String {
        switch self {
        case .plan: "Plan: phases and their items"
        case .bugs: "Bugs"
        case .todo: "Tasks"
        case .ideas: "Ideas"
        case .tests: "Tests"
        }
    }

    /// By name in any folder, ignoring case.
    public func matches(_ path: String) -> Bool {
        Self.named(path, names)
    }

    /// Whether `path`'s file name is one of `names` (ASCII), ignoring case.
    /// Each list asks it of every item, so it compares bytes rather than
    /// splitting the path and comparing strings.
    public static func named(_ path: String, _ names: [String]) -> Bool {
        let name = path.utf8.lastIndex(of: UInt8(ascii: "/")).map { path.utf8[path.utf8.index(after: $0)...] } ?? path.utf8[...]
        return names.contains { candidate in
            guard candidate.utf8.count == name.count else { return false }
            return zip(candidate.utf8, name).allSatisfy { a, b in
                a == b || (b < 0x80 && a | 0x20 == b | 0x20 && (a | 0x20) >= UInt8(ascii: "a") && (a | 0x20) <= UInt8(ascii: "z"))
            }
        }
    }
}

/// A gitignore-style glob, matched against a root-relative path.
///
/// `*` matches within one path component, `**` across any number, and `?`
/// one character. A glob without a `/` matches the file name in any folder.
public struct Glob: Sendable, Equatable {
    public let pattern: String

    public init(_ pattern: String) {
        self.pattern = pattern
    }

    public func matches(_ path: String) -> Bool {
        let anchored = pattern.hasPrefix("/") ? String(pattern.dropFirst()) : pattern
        if !pattern.contains("/") {
            let name = path.split(separator: "/").last.map(String.init) ?? path
            return Self.match(Array(anchored), Array(name))
        }
        return Self.match(Array(anchored), Array(path))
    }

    private static func match(_ pattern: [Character], _ text: [Character]) -> Bool {
        var memo: [Int: Bool] = [:]
        func step(_ p: Int, _ t: Int) -> Bool {
            let key = p * (text.count + 1) + t
            if let known = memo[key] { return known }
            let result: Bool
            if p == pattern.count {
                result = t == text.count
            } else if pattern[p] == "*", p + 1 < pattern.count, pattern[p + 1] == "*" {
                // `**/` also matches no folders at all.
                var next = p + 2
                if next < pattern.count, pattern[next] == "/" {
                    if step(next + 1, t) { memo[key] = true; return true }
                    next += 1
                }
                result = (t...text.count).contains { step(next, $0) }
            } else if pattern[p] == "*" {
                var end = t
                var found = step(p + 1, t)
                while !found, end < text.count, text[end] != "/" {
                    end += 1
                    found = step(p + 1, end)
                }
                result = found
            } else if t < text.count, pattern[p] == "?" ? text[t] != "/" : pattern[p] == text[t] {
                result = step(p + 1, t + 1)
            } else {
                result = false
            }
            memo[key] = result
            return result
        }
        return step(0, 0)
    }
}
