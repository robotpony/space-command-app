import Foundation
import SpaceCommandCore

/// Every open `#p0` as the focus: not a block in a file but a set across
/// projects, as the failed tests are one from a file, kept by the app with
/// nothing written. It's live, so a new `#p0` joins it and one lowered or
/// snoozed leaves; it ends once the last is ticked, lowered or snoozed, and
/// there's no box. Test lines aren't in it (docs/design/focus.md, Focus the
/// #p0s, questions 48–51 and 54–57).
extension TaskList {
    /// The #p0s focus's card key: it stands in no file.
    public static let p0Key = Key(file: RootPath(root: "", path: ""), text: "#focus", heading: "\u{0}p0s")

    /// Whether `item` is one of the set: an open, unsnoozed `#p0` task or
    /// bug, a heading's `#p0` included, though not the tagged heading itself,
    /// nor a test file's line (question 57).
    static func isOpenP0(_ item: Item) -> Bool {
        (item.kind == .todo || item.kind == .bug) && item.priority == .p0 && !item.isDone && !item.isSnoozed
            && item.source != .taggedHeading && item.testState == nil
    }

    /// The set's tasks, open, by folder, then file and line, as Today's p0
    /// card lists them.
    public static func p0s(in snapshot: IndexSnapshot) -> [IndexedItem] {
        snapshot.items.filter { isOpenP0($0.item) }
            .sorted { ($0.root, $0.item.path, $0.item.lineNumber) < ($1.root, $1.item.path, $1.item.lineNumber) }
    }

    /// The #p0s as the item their card shows: "3 #p0 tasks", and Next the
    /// first of them. Nil while there are none.
    public static func p0sFocus(in snapshot: IndexSnapshot) -> IndexedItem? {
        let open = p0s(in: snapshot)
        guard let first = open.first else { return nil }
        let key = p0Key
        let item = Item(path: key.file.path, line: 1, text: key.text, kind: .todo, status: .open, source: .taggedLine,
                        form: .line, tags: TagExtractor.tags(in: "#focus"), inheritedTags: [], section: nil, childLines: [],
                        block: nil, anchor: Anchor(path: key.file.path, text: key.text, heading: key.heading, neighbours: 0))
        var focus = IndexedItem(root: key.file.root, item: item, project: nil)
        var facts = FileFocusFacts(title: "\(open.count) #p0 \(open.count == 1 ? "task" : "tasks")", place: "",
                                   open: open.count, next: first.item.displayText, nextLine: first.item.lineNumber)
        facts.nextFile = first.file
        facts.p0s = true
        focus.fileFocus = facts
        return focus
    }

    /// The set's tasks for its detail and its Tasks count: those open, and
    /// those ticked since it became the focus (`since`, nil for none), in
    /// file order.
    public static func p0Tasks(in snapshot: IndexSnapshot, since: Date?) -> [IndexedItem] {
        snapshot.items.filter { indexed in
            let item = indexed.item
            if isOpenP0(item) { return true }
            guard let since, item.isDone, item.priority == .p0, item.kind == .todo || item.kind == .bug,
                  item.source != .taggedHeading, item.testState == nil, !indexed.doneBeforeFirstRead,
                  let done = indexed.doneSince else { return false }
            return done >= since
        }
        .sorted { ($0.root, $0.item.path, $0.item.line) < ($1.root, $1.item.path, $1.item.line) }
    }

    /// The #p0s focus that ticking, lowering or snoozing `item` ends: it was
    /// the last open one (question 54). Read before the change is written.
    public static func endingP0s(_ item: IndexedItem, kept: KeptFocus, in snapshot: IndexSnapshot) -> EndedBlock? {
        guard kept.p0s, isOpenP0(item.item) else { return nil }
        let key = Key(item)
        guard !snapshot.items.contains(where: { Key($0) != key && isOpenP0($0.item) }) else { return nil }
        let group = id(item.project ?? snapshot.project(containing: item.file) ?? RootPath(root: item.root, path: ""))
        return EndedBlock(key: p0Key, group: group, file: item.file, line: item.item.line, failed: [])
    }
}
