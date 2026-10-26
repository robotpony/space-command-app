/// A project's saved references (`REFERENCE.md` by default): each item is a
/// `##` section, its title then its text. Saved from the Clipboard tab, and
/// listed under Saved in the project's scope. Not a task source.
public enum ReferenceFile {
    public struct Item: Equatable, Sendable {
        public var title: String
        /// The text as saved, without the heading.
        public var text: String
        /// Zero-based line of the heading.
        public var line: Int
    }

    /// The `##` sections, in file order. Text before the first is a preamble,
    /// not an item; `##` inside fenced code isn't a heading.
    public static func items(in text: String) -> [Item] {
        var items: [Item] = []
        var body: [String] = []
        var fence = false
        func close() {
            guard !items.isEmpty else { return }
            items[items.count - 1].text = ClipTransform.trimTrailing(body.joined(separator: "\n"))
                .trimmingCharacters(in: .newlines)
        }
        for (index, line) in ClipTransform.lines(text).enumerated() {
            let trimmed = line.trimmingWhitespace()
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") { fence.toggle() }
            if !fence, line.hasPrefix("## ") {
                close()
                items.append(Item(title: String(line.dropFirst(3)).trimmingWhitespace(), text: "", line: index))
                body = []
            } else if !items.isEmpty {
                body.append(line)
            }
        }
        close()
        return items
    }

    /// A new file holding one item.
    public static func newFile(title: String, text: String) -> String {
        "# References\n\n" + section(title: title, text: text)
    }

    /// `text` with the item added at the end, after a blank line.
    public static func appending(title: String, text item: String, to text: String) -> String {
        var base = text
        while base.hasSuffix("\n\n") { base.removeLast() }
        if !base.isEmpty, !base.hasSuffix("\n") { base += "\n" }
        return base + (base.isEmpty ? "" : "\n") + section(title: title, text: item)
    }

    /// `text` with the first item `matching` replaces swapped for the new
    /// one, in its place; nil when none matches. A newer agent map takes the
    /// old map's place this way.
    public static func replacing(title: String, text item: String, in text: String,
                                 where matching: (Item) -> Bool) -> String? {
        let items = items(in: text)
        guard let index = items.firstIndex(where: matching) else { return nil }
        var lines = ClipTransform.lines(text)
        let start = items[index].line
        let end = index + 1 < items.count ? items[index + 1].line : lines.count
        var new = ClipTransform.lines(section(title: title, text: item))
        if new.last == "" { new.removeLast() }
        // A blank line before the next section, as `appending` leaves one.
        if end < lines.count { new.append("") }
        lines.replaceSubrange(start..<end, with: new)
        var result = lines.joined(separator: "\n")
        if !result.hasSuffix("\n") { result += "\n" }
        return result
    }

    /// `## Title`, a blank line, then the text. Text holding its own `#`
    /// headings goes in a fence, so it can't split into sections.
    static func section(title: String, text: String) -> String {
        let heading = title.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingWhitespace()
        var body = ClipTransform.trimTrailing(text).trimmingCharacters(in: .newlines)
        if ClipTransform.lines(body).contains(where: { $0.hasPrefix("#") }) {
            body = "````\n" + body + "\n````"
        }
        return "## \(heading.isEmpty ? "Saved" : heading)\n\n\(body)\n"
    }

    /// A title for a copy: its first line, without Markdown's marks.
    public static func defaultTitle(for text: String) -> String {
        let first = ClipTransform.lines(text).first { !$0.trimmingWhitespace().isEmpty } ?? ""
        let plain = ClipTransform.plain(first).trimmingWhitespace()
        return plain.count > 60 ? String(plain.prefix(60)).trimmingWhitespace() + "…" : plain
    }
}
