/// Which paths the scanner skips: the global list from Settings › Advanced,
/// a root's own `ignore` entries, and `.gitignore` files.
///
/// The global list and a root's entries are absolute: nothing re-includes
/// what they leave out. `.gitignore` rules follow git: each file applies to
/// its own folder and below, the last matching rule wins, `!` re-includes,
/// a trailing `/` matches folders only, and a pattern with a `/` in it is
/// anchored to the file's folder. Character classes (`[abc]`) aren't read.
public struct IgnoreRules: Sendable {
    public struct Rule: Sendable, Equatable {
        /// The folder the rule applies under, root-relative ("" for the root).
        public var base: String
        public var glob: Glob
        public var negated: Bool
        public var directoryOnly: Bool

        /// Reads one gitignore-style line, or nil for a blank or a comment.
        public init?(_ line: String, base: String) {
            var text = Substring(line)
            if text.hasSuffix("\r") { text = text.dropLast() }
            // Trailing spaces are dropped unless escaped.
            while text.hasSuffix(" "), !text.hasSuffix("\\ ") { text = text.dropLast() }
            guard !text.isEmpty, !text.hasPrefix("#") else { return nil }
            negated = text.hasPrefix("!")
            if negated { text = text.dropFirst() }
            if text.hasPrefix("\\") { text = text.dropFirst() }
            directoryOnly = text.hasSuffix("/")
            while text.hasSuffix("/") { text = text.dropLast() }
            guard !text.isEmpty else { return nil }
            // A slash anywhere but the end anchors the pattern to its folder;
            // Glob reads a pattern with a slash as a whole relative path.
            let anchored = text.contains("/")
            if text.hasPrefix("/") { text = text.dropFirst() }
            let pattern = anchored ? "/" + text : String(text)
            self.base = base
            glob = Glob(pattern.replacing("\\ ", with: " "))
        }

        /// True when the rule matches `path` itself (not its folders).
        func matches(_ path: String, isDirectory: Bool) -> Bool {
            if directoryOnly, !isDirectory { return false }
            let relative: String
            if base.isEmpty {
                relative = path
            } else if path.hasPrefix(base + "/") {
                relative = String(path.dropFirst(base.count + 1))
            } else {
                return false
            }
            return glob.matches(relative)
        }
    }

    /// The entry that ignores exactly the folder at `path` (root-relative):
    /// `path/`, with a leading `!` or `#` escaped, since a folder named
    /// `!!!archive` would otherwise read as a negation, or `#notes` as a comment.
    public static func entry(forFolder path: String) -> String {
        (path.hasPrefix("!") || path.hasPrefix("#") ? "\\" + path : path) + "/"
    }

    /// The folder an entry from `entry(forFolder:)` names.
    public static func folder(ofEntry entry: String) -> String {
        var path = Substring(entry)
        if path.hasPrefix("\\") { path = path.dropFirst() }
        while path.hasSuffix("/") { path = path.dropLast() }
        return String(path)
    }

    /// The default global list: dot folders (which covers `.git` and
    /// `.obsidian`), `node_modules`, `.build` and `DerivedData`.
    public static let defaultGlobal = [".*", "node_modules", ".build", "DerivedData"]

    public private(set) var absolute: [Rule] = []
    public private(set) var gitignore: [Rule] = []

    public init(global: [String] = defaultGlobal, root: [String] = []) {
        absolute = (global + root).compactMap { Rule($0, base: "") }
    }

    /// Adds the rules of the `.gitignore` in folder `base`. Add parents
    /// before children, so deeper files win.
    public mutating func addGitignore(_ text: String, base: String) {
        gitignore += TextLines(text).contents.compactMap { Rule($0, base: base) }
    }

    /// True when `path` itself is ignored, assuming its folders aren't.
    /// The scanner prunes as it walks, so this is all a walk needs.
    public func ignores(_ path: String, isDirectory: Bool) -> Bool {
        if absolute.contains(where: { $0.matches(path, isDirectory: isDirectory) }) { return true }
        for rule in gitignore.reversed() where rule.matches(path, isDirectory: isDirectory) {
            return !rule.negated
        }
        return false
    }

    /// True when `path` or any folder above it is ignored, for a path that
    /// arrives on its own (an FSEvents event) rather than from a walk.
    public func ignoresAnywhere(_ path: String, isDirectory: Bool) -> Bool {
        let parts = path.split(separator: "/")
        for end in parts.indices.dropLast() {
            if ignores(parts[...end].joined(separator: "/"), isDirectory: true) { return true }
        }
        return ignores(path, isDirectory: isDirectory)
    }
}
