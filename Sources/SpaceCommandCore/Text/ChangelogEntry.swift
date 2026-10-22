/// About's What's New, from a `CHANGELOG.md`: recent `### Added` items, or
/// the top entry's, as plain text (docs/design/settings.md, About).
public struct ChangelogEntry: Equatable, Sendable {
    public var version: String
    public var items: [String]
    /// Drawn from several entries' Added items, rather than the top entry.
    public var recentlyAdded = false

    public init(version: String, items: [String], recentlyAdded: Bool = false) {
        self.version = version
        self.items = items
        self.recentlyAdded = recentlyAdded
    }

    public var title: String {
        recentlyAdded ? "Recently added" : "What’s new in \(version)"
    }

    /// Features, not tweaks: up to `count` `### Added` items, newest first,
    /// reaching back through the last `reach` entries. With none, the top
    /// entry's items, as `latest(in:)` reads them.
    public static func whatsNew(in markdown: String, count: Int = 4, reach: Int = 10) -> ChangelogEntry? {
        guard let top = latest(in: markdown) else { return nil }
        var added: [String] = []
        var entries = 0
        var inAdded = false
        for line in TextLines(markdown).contents {
            if line.hasPrefix("## ") {
                entries += 1
                if entries > reach { break }
                inAdded = false
            } else if line.hasPrefix("### ") {
                inAdded = line.dropFirst(4).trimmingCharacters(in: .whitespaces) == "Added"
            } else if inAdded, entries > 0, line.hasPrefix("- "), !isDebug(line) {
                added.append(gist(String(line.dropFirst(2))))
                if added.count == count { break }
            }
        }
        return added.isEmpty ? top : ChangelogEntry(version: top.version, items: added, recentlyAdded: true)
    }

    /// Reads the first `## <version> — <date>` section. Each `- ` item
    /// becomes one line: its first sentence, with Markdown's backticks and
    /// emphasis taken out, since About shows the gist and links the rest.
    public static func latest(in markdown: String) -> ChangelogEntry? {
        var version: String?
        var items: [String] = []
        for line in TextLines(markdown).contents {
            if line.hasPrefix("## ") {
                if version != nil { break }
                version = line.dropFirst(3).split(separator: " ").first.map(String.init)
            } else if version != nil, line.hasPrefix("- ") {
                items.append(gist(String(line.dropFirst(2))))
            }
        }
        guard let version else { return nil }
        return ChangelogEntry(version: version, items: items)
    }

    /// A Debug build's flag ("- Debug: `--alpha <days>` …"), which isn't a
    /// feature to show in About.
    static func isDebug(_ line: String) -> Bool {
        line.dropFirst(2).hasPrefix("Debug")
    }

    static func gist(_ item: String) -> String {
        var text = item.replacing("`", with: "").replacing("**", with: "")
        // The first sentence: up to a full stop or colon followed by a space.
        let characters = Array(text)
        if let end = characters.indices.dropLast().first(where: { (characters[$0] == "." || characters[$0] == ":") && characters[$0 + 1] == " " }) {
            text = String(characters[..<end]) + (characters[end] == "." ? "." : "")
        }
        return text.trimmingCharacters(in: .whitespaces)
    }
}
