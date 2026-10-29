/// The default shape for any Markdown or text file: items come from tags.
///
/// - A heading tagged `#todo`, `#idea` or `#principle` is an item, and the
///   list items under it are its children, which need no tags. A child's own
///   kind tag wins (`#idea` under a `#todo` heading is an idea). The section
///   ends at the next heading of any level.
/// - Under a tagged heading, every checkbox item is a child, at any depth. A
///   plain bullet is a child only at the section's outer level; nested plain
///   bullets are notes on the item above.
/// - Elsewhere, any line with a kind tag is an item.
/// - Done is `[x]`, `#todone`, or a struck-through line (`~~text~~`).
///   `#todone` is a done task even without `#todo`.
/// - A tagged heading with items under it is done when they all are.
/// - Lines that are only markers and tags aren't items.
/// - A bare `#todo`, `#idea` or `#principle` line, or one at the end of the
///   `#` title heading, gives the file its kind: every checkbox line and
///   every line marked TODO is then an item of that kind, never a plain
///   bullet or prose (questions 90 and 110, at file level), except that a
///   `#triage` file also takes its outer plain bullets (question 34). The title isn't
///   an item then; a `##` or deeper heading's kind tag is still a block's.
///
/// Reading never writes. warped-command synced `[x]` and `#todone` on scan;
/// here a mismatch just reads as done.
public enum TaggedLinesParser {
    public static func parse(_ document: MarkdownDocument, path: String) -> [Item] {
        var items: [Item] = []
        var section: String?
        var tagged: (itemIndex: Int, kind: ItemKind, tags: [Tag], outerIndent: Int?)?
        let title = document.lines.first { $0.isBody && $0.heading?.level == 1 }?.index
        let fileKind = document.lines.lazy
            .filter { $0.isBody && ($0.index == title || $0.heading == nil && $0.listItem == nil && TagLevels.isBare($0)) }
            .compactMap { kind(of: $0.tags.map(\.role)) }.first
        func kindFromFile(_ line: MarkdownLine) -> ItemKind? {
            guard let fileKind, line.heading == nil else { return nil }
            if line.listItem?.checkbox != nil || TodoMarker.isMarked(line) { return fileKind }
            // Triage lists are mostly bullets: a triage file's outer plain
            // bullets are its items too (question 34).
            if fileKind == .triage, let listItem = line.listItem, listItem.indent == 0 { return fileKind }
            return nil
        }

        for line in document.lines where line.isBody {
            let roles = line.tags.map(\.role)

            if let heading = line.heading {
                tagged = nil
                section = ItemText.label(heading.text).nilIfEmpty
                guard line.index != title, let kind = kind(of: roles), ItemText.hasContent(line) else { continue }
                let item = makeItem(line, document: document, path: path, kind: kind,
                                    status: status(of: line, roles: roles),
                                    source: .taggedHeading, section: section)
                items.append(item)
                // A completed heading closes its section; its list items aren't tracked.
                if item.status == .open {
                    tagged = (items.count - 1, kind, line.tags, nil)
                }
                continue
            }

            if tagged == nil, line.listItem == nil, ItemText.isBoldSubheading(line.text) {
                section = ItemText.label(line.text).nilIfEmpty
                continue
            }

            if let parent = tagged, let listItem = line.listItem {
                let outer = parent.outerIndent ?? listItem.indent
                if tagged?.outerIndent == nil { tagged?.outerIndent = outer }
                let isChild = listItem.checkbox != nil || listItem.indent <= outer
                if isChild {
                    guard ItemText.hasContent(line) else { continue }
                    var item = makeItem(line, document: document, path: path,
                                        kind: kind(of: roles) ?? parent.kind,
                                        status: status(of: line, roles: roles),
                                        source: .sectionChild, section: items[parent.itemIndex].section)
                    item.inheritedTags = parent.tags
                    items[parent.itemIndex].childLines.append(line.index)
                    items.append(item)
                    continue
                }
            }

            guard let kind = kind(of: roles) ?? kindFromFile(line), ItemText.hasContent(line) else { continue }
            items.append(makeItem(line, document: document, path: path, kind: kind,
                                  status: status(of: line, roles: roles),
                                  source: .taggedLine, section: section))
        }

        // A triage line that's been sorted keeps where it went: decided.
        for index in items.indices where items[index].kind == .triage && items[index].source != .taggedHeading
            && TriageRecord.read(items[index].text) != nil {
            items[index].status = .done
        }
        // A tagged heading with items is done when all of them are.
        let statusByLine = Dictionary(items.map { ($0.line, $0.status) }, uniquingKeysWith: { first, _ in first })
        for index in items.indices where items[index].source == .taggedHeading && !items[index].childLines.isEmpty {
            if items[index].childLines.allSatisfy({ statusByLine[$0] == .done }) {
                items[index].status = .done
            }
        }
        return items
    }

    /// The item kind a line's tags give it. Idea wins over todo, as a line
    /// tagged both is an idea not yet made a task.
    static func kind(of roles: [TagRole]) -> ItemKind? {
        if roles.contains(.triage) { return .triage }
        if roles.contains(.idea) { return .idea }
        if roles.contains(.principle) { return .principle }
        if roles.contains(.todo) || roles.contains(.todone) { return .todo }
        return nil
    }

    static func status(of line: MarkdownLine, roles: [TagRole]) -> ItemStatus {
        if roles.contains(.todone) { return .done }
        if line.listItem?.checkbox?.isDone == true { return .done }
        if ItemText.isStruckThrough(content: line.content) { return .done }
        return .open
    }

    static func makeItem(_ line: MarkdownLine, document: MarkdownDocument, path: String,
                         kind: ItemKind, status: ItemStatus, source: ItemSource,
                         section: String?) -> Item {
        Item(path: path,
             line: line.index,
             text: line.text,
             kind: kind,
             status: status,
             source: source,
             form: form(of: line),
             tags: line.tags,
             inheritedTags: [],
             section: section,
             childLines: [],
             block: nil,
             anchor: Anchor.make(path: path, document: document, index: line.index, heading: section))
    }

    static func form(of line: MarkdownLine) -> ItemForm {
        guard let listItem = line.listItem else { return .line }
        return listItem.checkbox == nil ? .plainBullet : .checkbox
    }
}

/// A line marked TODO: its text starts with `TODO` in capitals, then a
/// colon, a space or nothing ("TODO: call the bank", "- TODO fix the
/// link"); not "todo", and not TODO later in the line (question 111).
public enum TodoMarker {
    public static func isMarked(_ line: MarkdownLine) -> Bool {
        // Struck through, it's still marked: done, not gone.
        var content = line.content.drop { $0 == " " || $0 == "\t" }
        if content.hasPrefix("~~") { content = content.dropFirst(2) }
        guard content.hasPrefix("TODO") else { return false }
        let next = content.dropFirst(4).first
        return next == nil || next == ":" || next == " " || next == "\t"
    }
}

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
