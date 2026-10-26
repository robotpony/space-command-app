/// Tags at the block and file levels, handed down to the items under them
/// (CLAUDE.md › Tag system, questions 85 and 90–92).
///
/// - File level: the `#` title heading's tags, and the tags on a bare tag
///   line (a line of nothing but tags). A project tag there puts every item
///   in the file under that project; `#p0`–`#p4` and `#snooze` cover every
///   item that has no tag of its own for them.
/// - Block level: a project tag, `#p0`–`#p4` and `#snooze` on a `##` or
///   deeper heading cover the items in its section, its subsections
///   included (project tags, the user, 2026-10-26). A nearer heading's
///   priority wins over a farther one's, and the file's.
/// - `#focus` is read where it's written (a block, a file), and kind tags
///   keep their own rules, so neither is handed down here.
public struct TagLevels: Sendable {
    /// The file's own: from its title heading and bare tag lines.
    public private(set) var file: [Tag] = []
    /// Headings below the title that carry a project tag, a priority or `#snooze`.
    private var blocks: [(line: Int, level: Int, end: Int, tags: [Tag])] = []

    public init(_ document: MarkdownDocument) {
        var title = false
        var open: [(line: Int, level: Int, tags: [Tag])] = []
        func close(through level: Int, at line: Int) {
            while let last = open.last, last.level >= level {
                open.removeLast()
                if !last.tags.isEmpty { blocks.append((last.line, last.level, line, last.tags)) }
            }
        }
        for line in document.lines where line.isBody {
            if let heading = line.heading {
                close(through: heading.level, at: line.index)
                if heading.level == 1, !title {
                    title = true
                    file += line.tags.filter { Self.isFileLevel($0.role) }
                    continue
                }
                open.append((line.index, heading.level, line.tags.filter { Self.isBlockLevel($0.role) }))
            } else if line.listItem == nil, Self.isBare(line) {
                file += line.tags.filter { Self.isFileLevel($0.role) }
            }
        }
        close(through: 1, at: document.count)
    }

    /// What `item` takes from the levels above it, nearest first, leaving
    /// out a role it has already (its own priority wins).
    public func inherited(by item: Item) -> [Tag] {
        let enclosing = blocks.filter { $0.line < item.line && item.line < $0.end }.sorted { $0.level > $1.level }
        var tags = item.tags + item.inheritedTags
        var added: [Tag] = []
        for tag in enclosing.flatMap(\.tags) + file where !Self.covers(tags, tag) {
            tags.append(tag)
            added.append(tag)
        }
        return added
    }

    /// Every item with what it inherits added.
    public func apply(to items: [Item]) -> [Item] {
        guard !file.isEmpty || !blocks.isEmpty else { return items }
        return items.map { item in
            var item = item
            item.inheritedTags += inherited(by: item)
            return item
        }
    }

    static func isFileLevel(_ role: TagRole) -> Bool {
        switch role {
        case .priority, .snooze, .category: true
        default: false
        }
    }

    static func isBlockLevel(_ role: TagRole) -> Bool {
        switch role {
        case .priority, .snooze, .category: true
        default: false
        }
    }

    /// Whether `tags` already settle what `tag` says: any priority for a
    /// priority, `#snooze` for `#snooze`, the same project tag.
    static func covers(_ tags: [Tag], _ tag: Tag) -> Bool {
        tags.contains { have in
            switch (have.role, tag.role) {
            case (.priority, .priority), (.snooze, .snooze): true
            case (.category, .category): have.raw.lowercased() == tag.raw.lowercased()
            default: false
            }
        }
    }

    /// A line of nothing but tags, at the margin: `#scorekeep #p1`.
    static func isBare(_ line: MarkdownLine) -> Bool {
        guard !line.tags.isEmpty, line.text.first == "#" else { return false }
        var units = Array(line.text.utf16)
        for tag in line.tags.sorted(by: { $0.range.lowerBound > $1.range.lowerBound }) where tag.range.upperBound <= units.count {
            units.removeSubrange(tag.range)
        }
        return String(decoding: units, as: UTF16.self).allSatisfy(\.isWhitespace)
    }
}
