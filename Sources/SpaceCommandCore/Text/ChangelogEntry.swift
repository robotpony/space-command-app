/// The top entry of a `CHANGELOG.md`, for About's What's New: its version
/// and its list items, as plain text (docs/design/settings.md, About).
public struct ChangelogEntry: Equatable, Sendable {
    public var version: String
    public var items: [String]

    public init(version: String, items: [String]) {
        self.version = version
        self.items = items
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
