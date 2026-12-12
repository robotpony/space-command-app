import Foundation
import SpaceCommandCore

/// The Tasks tab's content for a scope, from a snapshot: the focus item,
/// then groups by project, each in sections by file and heading
/// (docs/design/panel.md, Panel). Each group has its own focus; Today and All
/// tasks lead with the top-ranking one. Pure, so it's tested without the app.
public struct TaskList: Equatable, Sendable {
    public enum Scope: Hashable, Sendable {
        /// Focus, `#p0` and `#p1`, and items in files changed today or
        /// yesterday, across every project (docs/design/tasks.md, Today).
        case today
        case all
        /// A project's, vaults included.
        case project(RootPath)
    }

    /// Identifies an item across rescans: its file and its anchor's text
    /// and heading. The anchor's neighbours are left out, since finishing
    /// the item next door changes them.
    public struct Key: Hashable, Sendable, Codable {
        public var file: RootPath
        public var text: String
        public var heading: String?

        public init(file: RootPath, text: String, heading: String?) {
            self.file = file
            self.text = text
            self.heading = heading
        }

        public init(_ item: IndexedItem) {
            file = item.file
            text = item.item.anchor.text
            heading = item.item.anchor.heading
        }
    }

    /// A heading's or a file's `#snooze`, and the open tasks it keeps out.
    public struct Snoozed: Equatable, Sendable {
        /// The heading's name, or the file's, when the whole file is.
        public var title: String
        public var file: RootPath
        public var isFile: Bool
        public var count: Int

        /// Unique in a group's list: its file, then its heading.
        public var id: String { "\(file.root)/\(file.path)#\(isFile ? "" : title)" }
    }

    /// The open tasks snoozed from above, not by their own `#snooze`, as one
    /// line per file when all its open tasks are, else per section.
    static func snoozed(_ items: [IndexedItem]) -> [Snoozed] {
        func isOpen(_ item: Item) -> Bool { (item.kind == .todo || item.kind == .bug) && !item.isDone && item.source != .taggedHeading }
        let quiet = items.filter { isOpen($0.item) && $0.item.isSnoozed && !$0.item.tags.contains { $0.role == .snooze } }
        var lines: [Snoozed] = []
        for (file, here) in Dictionary(grouping: quiet, by: \.file).sorted(by: { $0.key < $1.key }) {
            let open = items.count { $0.file == file && isOpen($0.item) }
            if here.count == open {
                lines.append(Snoozed(title: (file.path as NSString).lastPathComponent, file: file, isFile: true, count: here.count))
                continue
            }
            var order: [String] = []
            var counts: [String: Int] = [:]
            for item in here.sorted(by: { $0.item.line < $1.item.line }) {
                let title = sectionTitle(item)
                if counts[title] == nil { order.append(title) }
                counts[title, default: 0] += 1
            }
            lines += order.map { Snoozed(title: $0, file: file, isFile: false, count: counts[$0] ?? 0) }
        }
        return lines
    }

    public struct Section: Equatable, Sendable, Identifiable {
        /// The heading's label, tags included, or the file's name.
        public var title: String
        public var file: RootPath
        /// The file, relative to the group's project.
        public var source: String
        /// For a tagged `###` section: its heading, which is a label, not a row.
        public var heading: IndexedItem?
        public var rows: [IndexedItem]
        /// A project's PLAN.md, in its own scope: every phase, as a line with
        /// its progress, with the current one's items as the rows.
        public var phases: [Plan.Phase]? = nil
        /// The phase that's under way, by index; nil once all are done.
        public var currentPhase: Int? = nil
        /// The phases open in place, listing their items as the rows; the
        /// current one unless folded, and any other opened
        /// (docs/design/tasks.md, Any phase opens in place).
        public var openPhases: Set<Int> = []
        /// The phases whose heading carries `#focus`, by index: Focus Phase's,
        /// drawn with the chip (docs/design/focus.md, Focus a group).
        public var focusedPhases: Set<Int> = []
        /// The folded phases' items: not listed, but still in the progress line.
        public var folded: [IndexedItem] = []
        /// Finished phases, by index, that keep their own row a while: one
        /// of their items is still shown, finished within the Squash done
        /// items delay. The rest fold into "✓ N phases done"
        /// (docs/design/tasks.md, Finished phases fold into one line).
        public var justFinished: Set<Int> = []
        /// "Tagged #tag": lines from elsewhere, each showing its file.
        public var showsSources = false
        /// A test file's section: its tests by state, every one of them,
        /// listed or not (docs/design/mocks/test-rounds.html, the tally).
        public var tally: TestTally? = nil
        /// The `##` or deeper heading it sits under, which Focus Section
        /// tags; nil under a bold label, a file's name or a `#` title
        /// (docs/design/focus.md, Focus a block).
        public var block: SectionFocus.Heading? = nil

        public var id: String {
            phases != nil ? "plan#\(file.root)/\(file.path)"
                : showsSources ? "tagged#\(title)" : "\(file.root)/\(file.path)#\(heading?.item.line ?? -1)#\(title)"
        }
        /// A tagged section strikes through once its items are all done.
        public var isDone: Bool { heading != nil && !rows.isEmpty && rows.allSatisfy(\.item.isDone) }
        /// Its finished rows, for Squash Done, those Today's budget held
        /// back included, so one squash clears the block.
        public var finished: [IndexedItem] { heldFinished + rows.filter(\.item.isDone) }
        /// Finished rows of this block the budget held back.
        public var heldFinished: [IndexedItem] = []

        /// The phase a plan's row sits in, by index.
        public func phase(of row: IndexedItem) -> Int? {
            guard let phases, row.file == file else { return nil }
            return phases.lastIndex { $0.line <= row.item.line }
        }
    }

    public struct Group: Equatable, Sendable, Identifiable {
        public var title: String
        /// nil for a group of items outside every project.
        public var project: RootPath?
        /// The root a group of loose items comes from. Loose items get no
        /// scope and no daily prompt.
        public var folder: RootPath?
        public var health: HealthSignal.Tone?
        /// The one on the group's card, from its open `#focus` items.
        public var focus: IndexedItem?
        public var sections: [Section]
        /// Today's rows the budget held back from this group: its "N more",
        /// or its Fewer while `opened` lists them.
        public var held = 0
        public var opened = false
        /// In a project's scope, the sections and files snoozed as a whole,
        /// whose tasks are out of the list: said, so the quiet is explained
        /// (question 92).
        public var snoozed: [Snoozed] = []
        /// The block of a list drawn in blocks that it sits in (Snoozed's
        /// No date, New's Unsnoozed today), so a project in two blocks is
        /// two groups, each with its own lines and rows; nil for most.
        public var block: String? = nil

        public var id: String {
            let ref = project ?? folder
            let base = ref.map(TaskList.id) ?? "other/\(title)"
            return block.map { "\(base)#\($0)" } ?? base
        }

        public var finished: [IndexedItem] { sections.flatMap(\.finished) + heldFinished }
        /// Finished rows the budget held back from blocks not shown at all.
        public var heldFinished: [IndexedItem] = []
    }

    /// What the card offers once its focus is finished: one candidate,
    /// written only if it's taken (docs/design/focus.md, Finishing a focus
    /// offers the next one), and after a block of tests with failures,
    /// those failed tests, leading (Focus the failed tests, question 22).
    public struct Offer: Equatable, Sendable {
        /// Nil when only the failed tests are offered.
        public var candidate: IndexedItem?
        public var failed: FailedTests? = nil
        /// The finished focus's group, whose prompt is put away with it.
        public var group: String
    }

    /// The card: the scope's group's focus, or for Today and All tasks the
    /// top-ranking one across groups. nil while there's an offer.
    public var focus: IndexedItem?
    /// Today's p0 card's rows, every open `#p0`, set by the app where the
    /// card shows. They also keep their rows in their groups; the card's come
    /// first in the keyboard's order, as the card draws above the groups.
    public var p0: [IndexedItem] = []
    /// The card as a group of its own, so a row on it is told apart from
    /// the same item's row in its project's group.
    public var p0Group: Group {
        Group(title: Self.p0GroupTitle, project: nil, folder: nil, health: nil, focus: nil, sections: [])
    }
    public static let p0GroupTitle = "\u{0}p0"
    public static var p0GroupID: String { "other/\(p0GroupTitle)" }
    /// How many open focus items the scope's queue holds, the card's
    /// included: the card's "1 of 5".
    public var queued = 0
    /// The scope's focus queue in order, the card's first: its groups as
    /// they rank for the card, each group's queue in turn, skipped items at
    /// the back. The card's ‹ › step through it (Peek and skip on the card).
    public var queue: [IndexedItem] = []
    /// Of `queue`, those skipped today.
    public var skipped: Set<Key> = []
    /// When the next finished row shown here clears, so the view can
    /// refresh then.
    public var nextClear: Date?
    /// Each row's date on a list from Today's filter bar.
    public var stamps: [Key: Stamp] = [:]
    /// Quiet Mode's groups at the end of All tasks: how many, and the
    /// first of them when they're shown. Set by the app.
    public var quietGroups = 0
    public var firstQuietGroup: String?
    /// The id of the group whose focus is on the card.
    public var focusGroup: String?
    public var offer: Offer?
    public var groups: [Group]
    /// The daily prompt the card shows when there's no focus: "today",
    /// "all", or the group's id. Loose items have none.
    public var promptID: String?
    /// Today's closing "N more in K projects" line: the groups the budget
    /// left no room for, by title, and the rows they hold. While it's open
    /// they end `groups`, from `firstFoldedGroup` on.
    public var foldedGroups: [String] = []
    /// Those groups' projects, in the same order, for the picker's Today.
    public var foldedProjects: [RootPath] = []
    public var foldedRows = 0
    public var firstFoldedGroup: String?
    /// Rows the budget let in, and those it held back, by key: a row that
    /// moves from one to the other was let in, and arrives tinted.
    public var budgeted: Set<Key> = []
    public var heldBack: Set<Key> = []
    /// Today had almost nothing new and filled from the most recently
    /// changed files, which the view says.
    public var filledFromRecent = false

    /// How many of Today's rows show, past focus, `#p0`, `#p1` and ideas,
    /// which always do (docs/design/tasks.md, Today's budget, decided
    /// 2026-10-20). To be tuned in playtest.
    public struct Budget: Equatable, Sendable {
        public var perProject: Int
        public var total: Int

        public init(perProject: Int, total: Int) {
            self.perProject = perProject
            self.total = total
        }

        public static let today = Budget(perProject: 3, total: 12)
    }

    /// Fewer of Today's own rows than this (beside focus, `#p0` and `#p1`)
    /// and it fills from the most recently changed files.
    static let thinToday = 4

    static func id(_ ref: RootPath) -> String { "\(ref.root)/\(ref.path)" }

    /// The scope's finished rows, each once (an item tagged for two
    /// projects has a row in each group), for Squash Done in the header:
    /// those Today's budget held back, or folded into its closing line,
    /// included, so one squash is always enough.
    public var finished: [IndexedItem] {
        var seen = Set<Key>()
        return (groups.flatMap(\.finished) + foldedFinished).filter { seen.insert(Key($0)).inserted }
    }
    /// Finished rows in groups folded into the closing line while it's shut.
    public var foldedFinished: [IndexedItem] = []

    /// The scope's daily prompt, as `promptID`.
    public static func promptID(_ scope: Scope) -> String {
        switch scope {
        case .today: "today"
        case .all: "all"
        case .project(let ref): id(ref)
        }
    }

    /// The scope menu's projects, vaults among them, by name, a nested repo
    /// by its path from its parent ("not-a-chef/themes/fugu"), right after
    /// it. Names two share are
    /// told apart: a vault by "(vault)", and any still alike by
    /// where they are instead ("app (projects/work)").
    public static func scopes(in snapshot: IndexSnapshot) -> [(name: String, scope: Scope)] {
        // Someone else's repo is listed only while it has items.
        let listed = projects(in: snapshot).filter { $0.isYours || !snapshot.items(in: $0.ref).located.isEmpty }
        func name(_ project: ProjectInfo) -> String {
            guard let ref = project.parent, let parent = snapshot.project(ref) else { return project.project.name }
            return ProjectInfo.nestedName(project.project.name, at: project.ref.path,
                                          in: parent.project.name, at: parent.ref.path)
        }
        var entries: [(name: String, scope: Scope, ref: RootPath, plain: String, isVault: Bool)] =
            listed.map { (name($0), .project($0.ref), $0.ref, name($0), $0.project.isVaultOnly) }
        func clashes() -> [String: Int] { Dictionary(entries.map { ($0.name, 1) }, uniquingKeysWith: +) }
        var counts = clashes()
        for index in entries.indices where counts[entries[index].name, default: 0] > 1 && entries[index].isVault {
            entries[index].name += " (vault)"
        }
        counts = clashes()
        for index in entries.indices where counts[entries[index].name, default: 0] > 1 {
            let ref = entries[index].ref
            let root = snapshot.roots.first { $0.id == ref.root }?.name ?? ref.root
            let parent = (ref.path as NSString).deletingLastPathComponent
            entries[index].name = "\(entries[index].plain) (\(parent.isEmpty ? root : "\(root)/\(parent)"))"
        }
        return entries.map { ($0.name, $0.scope) }
    }

    /// The project a scope name meant under one of its other names (its
    /// folder's, or an earlier one), or a nested project's under its parent's,
    /// ignoring case: an older copy's "in <scope>" still files. Nil when none
    /// does, or when two could.
    public static func formerScope(_ name: String, in snapshot: IndexSnapshot) -> RootPath? {
        func matches(_ project: ProjectInfo) -> Bool {
            let names: [String]
            if let ref = project.parent, let parent = snapshot.project(ref) {
                let current = ProjectInfo.nestedName(project.project.name, at: project.ref.path, in: parent.project.name, at: parent.ref.path)
                names = project.project.allNames.flatMap { own in
                    parent.project.allNames.map { ProjectInfo.nestedName(own, at: project.ref.path, in: $0, at: parent.ref.path) }
                }.filter { $0 != current }
            } else {
                names = project.project.allNames.filter { $0 != project.project.name }
            }
            return names.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
        }
        let found = snapshot.projects.filter(matches)
        return found.count == 1 ? found[0].ref : nil
    }

    /// How active a group is, for ranking Today's focus: the newest change
    /// among its task files. It stands in for the measure the Projects
    /// tab's momentum board will use.
    static func activity(_ items: [IndexedItem], in snapshot: IndexSnapshot) -> Date? {
        Set(items.map(\.file)).compactMap { snapshot.changed[$0] }.max()
    }

    /// A file made the focus by its bare `#focus` line, as the item its card
    /// shows, standing at that line; nil once the file has no open tasks,
    /// its focus done (docs/design/posts.md, Tasks in a post, question 19).
    /// A post's focus is done when it's published or the user ends it, so a
    /// draft stays the focus with nothing open, and a published post is
    /// never the focus (question 42).
    public static func fileFocus(_ file: RootPath, line: Int, in snapshot: IndexSnapshot) -> IndexedItem? {
        let open = snapshot.items.filter { $0.file == file && SectionFocus.isOpenTask($0.item) }
            .sorted { $0.item.line < $1.item.line }
        let post = snapshot.sites.lazy.compactMap { site in site.posts.first { $0.file == file }.map { (site: site, post: $0) } }.first
        if let post, !post.post.isDraft { return nil }
        guard post != nil || !open.isEmpty else { return nil }
        let item = Item(path: file.path, line: line, text: "#focus", kind: .todo, status: .open, source: .taggedLine, form: .line,
                        tags: TagExtractor.tags(in: "#focus"), inheritedTags: [], section: nil, childLines: [], block: nil,
                        anchor: Anchor(path: file.path, text: "#focus", heading: nil, neighbours: 0))
        let place = post?.site.name ?? snapshot.project(containing: file).flatMap { snapshot.project($0)?.project.name }
            ?? snapshot.roots.first { $0.id == file.root }?.name ?? ""
        var focus = IndexedItem(root: file.root, item: item, project: open.first?.project ?? snapshot.project(containing: file))
        focus.fileFocus = FileFocusFacts(title: post?.post.title ?? (file.path as NSString).lastPathComponent, place: place,
                                         open: open.count, next: open.first?.item.displayText, nextLine: open.first?.item.lineNumber)
        if post == nil { focus.fileFocus?.source = source(file, project: focus.project) }
        return focus
    }

    /// A file's focus card key: its `#focus`, with no heading.
    public static func fileKey(_ file: RootPath) -> Key {
        Key(file: file, text: "#focus", heading: nil)
    }

    /// One of a project's own tasks, as its page and its Tasks view count
    /// them: a test file's lines are tests, which Show › Tests lists, not
    /// tasks, so a project's focus neither counts nor ticks them (T252: a
    /// TESTING.md's headings read as tests not run made thwarter's card say
    /// 43 open where its page said 39).
    public static func isProjectTask(_ item: Item) -> Bool {
        !ShowFile.tests.matches(item.path)
    }

    /// A project's focus card key: its folder's `#focus`.
    public static func projectKey(_ project: RootPath) -> Key {
        Key(file: project, text: "#focus", heading: nil)
    }

    /// A project made the focus from the app, as the item its card shows,
    /// standing at the project's folder: its name, its open tasks and the
    /// files they're in, and Next (question 77): `others`' first in the
    /// queue (the group's card focus), then its open tasks by priority,
    /// then the most recently changed file, then file order. It never ends
    /// on its own (question 78), so it's there with nothing open.
    public static func projectFocus(_ ref: RootPath, others: [IndexedItem], setToday: Set<Key> = [],
                                    queue: [FocusPrompts.Placement] = [], in snapshot: IndexSnapshot) -> IndexedItem? {
        guard let project = snapshot.project(ref) else { return nil }
        let (located, tagged) = snapshot.items(in: ref)
        var seen: Set<Key> = []
        let open = (located + tagged).filter { isProjectTask($0.item) && SectionFocus.isOpenTask($0.item) && seen.insert(Key($0)).inserted }
        let item = Item(path: ref.path, line: 1, text: "#focus", kind: .todo, status: .open, source: .taggedLine, form: .line,
                        tags: TagExtractor.tags(in: "#focus"), inheritedTags: [], section: nil, childLines: [], block: nil,
                        anchor: Anchor(path: ref.path, text: "#focus", heading: nil, neighbours: 0))
        var focus = IndexedItem(root: ref.root, item: item, project: ref)
        var facts = FileFocusFacts(title: project.project.name, place: "", open: open.count)
        facts.files = Set(open.map(\.file)).count
        let card = Self.queue(others, setToday: setToday, placements: queue, in: snapshot).lazy.compactMap { other -> (String, Int, RootPath)? in
            if let file = other.fileFocus {
                return file.next.flatMap { next in file.nextLine.map { (next, $0, file.nextFile ?? other.file) } }
            }
            return (other.item.displayText, other.item.lineNumber, other.file)
        }.first
        let top = open.min { a, b in
            let (pa, pb) = (a.item.priority?.rawValue ?? 5, b.item.priority?.rawValue ?? 5)
            if pa != pb { return pa < pb }
            let (ca, cb) = (snapshot.changed[a.file] ?? .distantPast, snapshot.changed[b.file] ?? .distantPast)
            if ca != cb { return ca > cb }
            return (a.file, a.item.line) < (b.file, b.item.line)
        }.map { ($0.item.displayText, $0.item.lineNumber, $0.file) }
        if let (next, line, file) = card ?? top {
            (facts.next, facts.nextLine, facts.nextFile) = (next, line, file)
        }
        focus.fileFocus = facts
        return focus
    }

    /// A section made the focus by its heading's `#focus`, as the item its
    /// card shows, standing at the heading; nil once nothing in it is open,
    /// its focus done (docs/design/focus.md, Focus a block, question 51).
    /// Its key is the file, `#focus` and the heading's name, so a queue
    /// place keeps while the file moves.
    public static func sectionFocus(_ file: RootPath, heading: SectionFocus.Heading, in snapshot: IndexSnapshot) -> IndexedItem? {
        let open = snapshot.items.filter { $0.file == file && heading.contains($0.item.line) && SectionFocus.isOpenTask($0.item) }
            .sorted { $0.item.line < $1.item.line }
        guard let first = open.first else { return nil }
        let item = Item(path: file.path, line: heading.line, text: "#focus", kind: .todo, status: .open, source: .taggedLine,
                        form: .line, tags: TagExtractor.tags(in: "#focus"), inheritedTags: [], section: heading.title,
                        childLines: [], block: nil,
                        anchor: Anchor(path: file.path, text: "#focus", heading: heading.title, neighbours: 0))
        let project = first.project ?? snapshot.project(containing: file)
        let place = project.flatMap { snapshot.project($0)?.project.name } ?? snapshot.roots.first { $0.id == file.root }?.name ?? ""
        var focus = IndexedItem(root: file.root, item: item, project: project)
        focus.fileFocus = FileFocusFacts(title: heading.title, place: place, open: open.count,
                                         next: first.item.displayText, nextLine: first.item.lineNumber)
        focus.fileFocus?.source = source(file, project: project)
        focus.fileFocus?.heading = heading
        return focus
    }

    /// The tasks a focus covers, done or open, in file order: a task
    /// itself; a section's, a file's or a project's every task, for its
    /// detail and for its box, which ticks the open ones (docs/design/
    /// focus.md, Focus blocks, simpler). Snoozed ones and headings aren't.
    /// The #p0s' are those open, and those ticked `since` they became the focus.
    public static func blockTasks(_ focus: IndexedItem, since: Date? = nil, in snapshot: IndexSnapshot) -> [IndexedItem] {
        func isTask(_ item: Item) -> Bool {
            (item.kind == .todo || item.kind == .bug) && !item.isSnoozed && item.source != .taggedHeading
        }
        guard let facts = focus.fileFocus else {
            return snapshot.items.filter { Key($0) == Key(focus) }
        }
        if facts.p0s { return p0Tasks(in: snapshot, since: since) }
        var seen: Set<Key> = []
        let items: [IndexedItem]
        if facts.isProject, let project = focus.project {
            let (located, tagged) = snapshot.items(in: project)
            items = (located + tagged).filter { isProjectTask($0.item) }
        } else if let heading = facts.heading {
            items = snapshot.items.filter { $0.file == focus.file && heading.contains($0.item.line) }
        } else {
            items = snapshot.items.filter { $0.file == focus.file }
        }
        return items.filter { isTask($0.item) && seen.insert(Key($0)).inserted }
            .sorted { ($0.file, $0.item.line) < ($1.file, $1.item.line) }
    }

    /// The key of a section's focus, as `sectionFocus` makes it.
    public static func sectionKey(_ file: RootPath, heading: String) -> Key {
        Key(file: file, text: "#focus", heading: heading)
    }

    /// The card's pick from a group's focus items: the front of its queue.
    static func card(_ candidates: [IndexedItem], setToday: Set<Key> = [], queue: [FocusPrompts.Placement] = [],
                     skipped: [Key] = [], in snapshot: IndexSnapshot) -> IndexedItem? {
        Self.queue(candidates, setToday: setToday, placements: queue, skipped: skipped, in: snapshot).first
    }

    /// A group's focus items in queue order. Those the app has no place for
    /// (a `#focus` typed in an editor) rank as Today ranks: a focus set
    /// today (`setToday`), then the highest priority, then the most recently
    /// changed file, then the first in the list. Then each placement, oldest
    /// first, puts its item at the front or right behind another; one whose
    /// other has left the queue (finished, or untagged) goes to the front,
    /// so the rest keep their order (docs/design/focus.md, Focusing adds to
    /// the queue). Last, those `skipped` today go to the back, in the order
    /// they were skipped (Peek and skip on the card).
    static func queue(_ candidates: [IndexedItem], setToday: Set<Key> = [], placements: [FocusPrompts.Placement] = [],
                      skipped: [Key] = [], in snapshot: IndexSnapshot) -> [IndexedItem] {
        let placed = placements.filter { placement in candidates.contains { Key($0) == placement.key } }
        let keys = Set(placed.map(\.key))
        var order = candidates.filter { !keys.contains(Key($0)) }.sorted { a, b in
            // A project that's the focus leads its own focuses (question 105).
            let (ga, gb) = (a.fileFocus?.isProject == true, b.fileFocus?.isProject == true)
            if ga != gb { return ga }
            let (ta, tb) = (setToday.contains(Key(a)), setToday.contains(Key(b)))
            if ta != tb { return ta }
            let (pa, pb) = (a.item.priority?.rawValue ?? 5, b.item.priority?.rawValue ?? 5)
            if pa != pb { return pa < pb }
            let (ca, cb) = (snapshot.changed[a.file] ?? .distantPast, snapshot.changed[b.file] ?? .distantPast)
            if ca != cb { return ca > cb }
            return (a.file, a.item.line) < (b.file, b.item.line)
        }
        for placement in placed {
            guard let item = candidates.first(where: { Key($0) == placement.key }) else { continue }
            let at = placement.behind.flatMap { behind in order.firstIndex { Key($0) == behind } }.map { $0 + 1 } ?? 0
            order.insert(item, at: at)
        }
        return Self.skipping(order, skipped)
    }

    /// `order` with the `skipped` items moved to its back, in skip order.
    static func skipping(_ order: [IndexedItem], _ skipped: [Key]) -> [IndexedItem] {
        guard !skipped.isEmpty else { return order }
        let set = Set(skipped)
        let back = skipped.compactMap { key in order.first { Key($0) == key } }
        return order.filter { !set.contains(Key($0)) } + back
    }

    /// The scope menu's projects, by name, each nested repo right after its
    /// parent.
    public static func projects(in snapshot: IndexSnapshot) -> [ProjectInfo] {
        snapshot.ordered.value { ordered(snapshot.projects) }
    }

    static func ordered(_ projects: [ProjectInfo]) -> [ProjectInfo] {
        let byName = projects.sorted { a, b in
            let order = a.project.name.localizedStandardCompare(b.project.name)
            return order == .orderedSame ? a.ref < b.ref : order == .orderedAscending
        }
        let children = Dictionary(grouping: byName.filter { $0.parent != nil }) { $0.parent! }
        var ordered: [ProjectInfo] = []
        func add(_ project: ProjectInfo) {
            ordered.append(project)
            for child in children[project.ref] ?? [] { add(child) }
        }
        for project in byName where project.parent == nil { add(project) }
        return ordered
    }

    /// Finished items roll off: each list keeps them, struck through, until
    /// `clearFinished` says they go, counted from when the app first saw them
    /// done; by default, through the day after (docs/design/tasks.md,
    /// Roll-off). `keep` holds items finished while the view has been open:
    /// with a delay in days they stay until you leave it, and with one in
    /// minutes only until the app has seen them done, so the delay counts. For Today and All tasks, a focus
    /// in `setToday` leads, then `carried`, yesterday's, while it's open.
    /// `finished` is a focus checked off on the card, as it was before:
    /// once it reads as done, the card offers the next one. `fromRow` is a
    /// focus checked off as a row instead, while the card showed another,
    /// so the next-ranked focus elsewhere (that one) isn't offered. Focus
    /// items in `notNow` were turned down, and stay off the cards. `tasks`
    /// and `ideas` are the scope menu's filters: ideas sit in their groups
    /// beside tasks, and Today's are `#p0`/`#p1` or first seen in the last
    /// two days. The focus card stays a task's either way. A `search`
    /// reaches the scope's items at any age: it passes over Today's window,
    /// roll-off, Squash Done and snooze, and lists only the items it
    /// matches, by their text, tags, handles, section heading or file name
    /// (docs/design/tasks.md, Search on Tasks). The filters still apply.
    /// A `budget` caps Today's other rows, per project and in all; `opened`
    /// are the groups whose "N more" is open, by id, and `foldOpen` opens
    /// the closing line. A search passes over it. `heldBefore` is what the
    /// budget held back last time: a finished row among them stays held,
    /// so a slot freed by Squash Done or a timed clear goes to an open row.
    /// `editing` is the files whose sections lead as being edited; nil
    /// reads them from the snapshot, and the app passes those it held while
    /// the pointer was over the list.
    public static func build(_ snapshot: IndexSnapshot, scope: Scope, tasks: Bool = true, ideas: Bool = false,
                             search: SearchQuery = SearchQuery(""), keep: Set<Key> = [],
                             budget: Budget? = nil, opened: Set<String> = [], foldOpen: Bool = false,
                             heldBefore: Set<Key> = [], setToday: Set<Key> = [], carried: Key? = nil, queue: [FocusPrompts.Placement] = [],
                             skipped: [Key] = [], finished: IndexedItem? = nil, fromRow: Bool = false, ended: EndedBlock? = nil,
                             notNow: Set<Key> = [],
                             clearFinished: ClearFinished = .nextDay, rolledBack: Set<Key> = [],
                             phaseStates: [RootPath: [String: Bool]] = [:],
                             files: ShowFile? = nil, kept: KeptFocus = KeptFocus(), pick: Pick? = nil,
                             within: RootPath? = nil, editing: [RootPath: Date]? = nil,
                             now: Date = Date(), calendar: Calendar = .current) -> TaskList {
        // A pick from Today's filter bar: All tasks' list, narrowed, in the
        // picked project, with each row's date.
        if let pick {
            let list = build(snapshot, scope: .all, tasks: true, ideas: pick.hasIdeas, search: search, keep: keep,
                             clearFinished: clearFinished, rolledBack: rolledBack, kept: kept,
                             only: pick, now: now, calendar: calendar)
            return list.picking(pick, within: within, in: snapshot, now: now)
        }
        return build(snapshot, scope: scope, tasks: tasks, ideas: ideas, search: search, keep: keep, budget: budget,
                     opened: opened, foldOpen: foldOpen, heldBefore: heldBefore, setToday: setToday, carried: carried,
                     queue: queue, skipped: skipped, finished: finished, fromRow: fromRow, ended: ended, notNow: notNow,
                     clearFinished: clearFinished, rolledBack: rolledBack, phaseStates: phaseStates, files: files, kept: kept,
                     only: nil, editing: editing ?? Self.editing(in: snapshot, now: now), now: now, calendar: calendar)
    }

    static func build(_ snapshot: IndexSnapshot, scope: Scope, tasks: Bool = true, ideas: Bool = false,
                      search: SearchQuery = SearchQuery(""), keep: Set<Key> = [],
                      budget: Budget? = nil, opened: Set<String> = [], foldOpen: Bool = false,
                      heldBefore: Set<Key> = [], setToday: Set<Key> = [], carried: Key? = nil, queue: [FocusPrompts.Placement] = [],
                      skipped: [Key] = [], finished: IndexedItem? = nil, fromRow: Bool = false, ended: EndedBlock? = nil,
                      notNow: Set<Key> = [],
                      clearFinished: ClearFinished = .nextDay, rolledBack: Set<Key> = [],
                      phaseStates: [RootPath: [String: Bool]] = [:],
                      files: ShowFile? = nil, kept: KeptFocus = KeptFocus(), only: Pick?,
                      editing: [RootPath: Date] = [:],
                      now: Date = Date(), calendar: Calendar = .current) -> TaskList {
        // Today's window: the last two days.
        let since = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)) ?? now
        var nextClear: Date?
        func isTask(_ item: Item) -> Bool { item.kind == .todo || item.kind == .bug }
        func isListed(_ item: Item) -> Bool { isTask(item) || item.kind == .idea || item.kind == .triage }
        func isOpenFocus(_ item: Item) -> Bool { isTask(item) && item.isFocus && !item.isDone && !item.isSnoozed }
        // Roll-off: finished items stay, struck through, until their time
        // to clear. Those already done when the app first read them have no
        // real finish time, so they're gone at once.
        func isRecentlyDone(_ indexed: IndexedItem) -> Bool {
            guard !indexed.doneBeforeFirstRead, let done = indexed.doneSince else { return false }
            // Brought back by the squash notice's Undo: they stay.
            if rolledBack.contains(Key(indexed)) { return true }
            let clears = clearFinished.clears(doneAt: done, calendar: calendar)
            guard clears > now else { return false }
            nextClear = min(nextClear ?? clears, clears)
            return true
        }
        func isKept(_ indexed: IndexedItem) -> Bool {
            keep.contains(Key(indexed)) && (clearFinished.delay == nil || indexed.doneSince == nil)
        }
        // A search lists only the items it matched: each group's are picked
        // out of its placed items by their index in the snapshot, with no
        // hashing, and the sections are built from those alone (question 147).
        let hits = search.isEmpty ? [] : Self.matching(snapshot, search)
        // A test file's items are a checklist, not work to plan: they show
        // under All and Tests, never Tasks or Ideas (docs/design/panel.md,
        // Tests stay out of Tasks).
        let testsShown = files == .tests || files == nil && tasks && ideas
        func shown(_ indexed: IndexedItem) -> Bool {
            guard listable(indexed) else { return false }
            if !search.isEmpty || scope != .today { return true }
            // Squash Stale took it out of Today until its line changes.
            if indexed.staleSquashed, !indexed.item.isDone { return false }
            return isToday(indexed) || filled.contains(Key(indexed))
        }
        /// Every filter but Today's window.
        func listable(_ indexed: IndexedItem) -> Bool {
            let item = indexed.item
            // Triage lines list with tasks, but not on Today or its filters:
            // they're sorted where they're kept (docs/design/clipboard.md, Triage lists).
            if item.kind == .triage {
                guard tasks, scope != .today, only == nil else { return false }
            } else {
                guard isTask(item) ? tasks : item.kind == .idea && ideas else { return false }
            }
            if let only, !admits(indexed, only) { return false }
            switch only {
            case .stale?, .waking?, .undated?, .unsnoozed?, .failed?:
                // Only matches reach here while searching; a tagged heading never matches.
                if !search.isEmpty { return item.source != .taggedHeading }
                return true
            default: break
            }
            if let files, !files.matches(item.path) { return false }
            if !testsShown, ShowFile.tests.matches(item.path) { return false }
            if !search.isEmpty { return item.source != .taggedHeading }
            guard !item.isSnoozed(at: now, calendar: calendar) else { return false }
            // Squash Done rolls it off now, even one finished in this view.
            guard !item.isDone || !indexed.squashed && (isRecentlyDone(indexed) || isKept(indexed))
            else { return false }
            return true
        }
        // Today's filter bar's picks (Today's filters).
        func admits(_ indexed: IndexedItem, _ pick: Pick) -> Bool {
            let item = indexed.item
            let test = item.testState != nil
            switch pick {
            case .top:
                return isTask(item) && !test && item.priority.map { $0 <= .p1 } == true
            case .new(let since):
                // Those that woke today are in Unsnoozed today, above.
                return !test && Self.firstSeen(indexed).map { $0 >= since } == true
                    && !(!item.isDone && item.wakesToday(now, calendar: calendar))
            case .stale(let before):
                return isTask(item) && !test && !item.isDone && !item.isSnoozed(at: now, calendar: calendar) && !indexed.staleSquashed
                    && Self.lineChanged(indexed, in: snapshot).map { $0 < before } == true
            case .waking(let before):
                guard (isTask(item) || item.kind == .idea), !test, !item.isDone, item.source != .taggedHeading,
                      item.isSnoozed(at: now, calendar: calendar), let day = item.snoozeDay else { return false }
                return before.map { day.start(calendar) < $0 } ?? true
            case .undated(let stale, let sample):
                guard isTask(item) || !sample && item.kind == .idea, !test, !item.isDone, item.source != .taggedHeading,
                      item.isSnoozed(at: now, calendar: calendar), item.snoozeDay == nil else { return false }
                // Today's sample: Snoozed long, as it was, Squash Stale and all.
                guard sample else { return true }
                return !indexed.staleSquashed && Self.lineChanged(indexed, in: snapshot).map { $0 < stale } == true
            case .unsnoozed:
                return (isTask(item) || item.kind == .idea) && !test && !item.isDone && item.source != .taggedHeading
                    && item.wakesToday(now, calendar: calendar)
            case .failed:
                return item.testState == .fail
            }
        }
        func isToday(_ indexed: IndexedItem) -> Bool {
            let item = indexed.item
            // Focus items stay rows, whatever their age, the one on the card
            // included, for context (docs/design/focus.md, Queued focus
            // items stay in the list).
            if isOpenFocus(item) { return true }
            if item.priority.map({ $0 <= .p1 }) == true { return true }
            // A finished task got this far by its roll-off: it stays until it clears.
            if item.isDone, isTask(item) { return true }
            // Tasks and ideas alike are judged by their own line, first seen
            // or changed in the window, not by their file: one edit to a busy
            // PLAN.md no longer brings in all of it. A line already there when
            // the app first read its file stays old.
            return indexed.openSince.map { $0 >= since } == true || keep.contains(Key(indexed))
        }
        // A Today with almost nothing in it on a first run (every line was
        // there when the app first read it) fills from the open lines in the
        // most recently changed files, newest first; the budget caps them
        // (BUGS.md, Today nearly empty after a first run).
        var filled: Set<Key> = []
        if scope == .today, search.isEmpty {
            func plain(_ indexed: IndexedItem) -> Bool {
                !indexed.item.isDone && !isOpenFocus(indexed.item) && indexed.item.priority.map { $0 <= .p1 } != true
            }
            // Only before anything's been seen new: on a later quiet day,
            // Today is quiet, and says what it lists.
            let listed = snapshot.items.filter { shown($0) && plain($0) }
            if listed.count < Self.thinToday, !snapshot.items.contains(where: { $0.openSince != nil }) {
                let changed = { (indexed: IndexedItem) in snapshot.changed[indexed.file] ?? .distantPast }
                let older = snapshot.items.filter { indexed in
                    indexed.openSince == nil && plain(indexed) && indexed.item.source != .taggedHeading
                        && listable(indexed) && !isToday(indexed)
                }
                .sorted { a, b in
                    let (ca, cb) = (changed(a), changed(b))
                    return ca != cb ? ca > cb : (a.file, a.item.line) < (b.file, b.item.line)
                }
                filled = Set(older.prefix((budget?.total ?? Budget.today.total) * 2).map(Key.init))
            }
        }

        let base = Self.placed(snapshot, scope: scope)
        let placed = base.map { (title: $0.title, project: $0.project, folder: $0.folder, items: $0.items) }
        // What each group's sections are built from: a search's matches
        // (with the tagged headings they sit under), else every item.
        let listed: [[IndexedItem]] = search.isEmpty ? placed.map(\.items) : base.map { entry in
            var here: [IndexedItem] = []
            for (at, index) in entry.indices.enumerated() where hits[index] || entry.items[at].item.source == .taggedHeading {
                here.append(entry.items[at])
            }
            return here
        }

        // Each group's card, then the scope's: for Today and All tasks, a
        // focus set today, then yesterday's while it's open, then priority,
        // then the group's activity, then the groups' order.
        // A focus tagged for another project is that project's: it leaves
        // the card where its line lives (docs/architecture.md, Projects).
        var candidates = base.map { entry in entry.focusable.filter { !notNow.contains(Key($0)) } }
        // A file made the focus is its own group's candidate while it has
        // open tasks, queued and ranked like any focus.
        if tasks {
            var focusFiles = snapshot.focusFiles
            for file in kept.files where focusFiles[file] == nil { focusFiles[file] = 1 }
            for (file, line) in focusFiles {
                guard let focus = Self.fileFocus(file, line: line, in: snapshot), !notNow.contains(Key(focus)) else { continue }
                let owner = snapshot.project(containing: file)
                let at = placed.firstIndex { entry in
                    owner.map { entry.project == $0 }
                        ?? (entry.project == nil && entry.folder?.root == file.root && entry.items.contains { $0.file == file })
                }
                if let at { candidates[at].append(focus) }
            }
            // So is a section made the focus by its heading's `#focus`.
            for (file, headings) in snapshot.headings {
                for heading in headings where heading.focus {
                    guard let focus = Self.sectionFocus(file, heading: heading, in: snapshot),
                          !notNow.contains(Key(focus)) else { continue }
                    let at = placed.firstIndex { $0.items.contains { $0.file == file && heading.contains($0.item.line) } }
                    if let at { candidates[at].append(focus) }
                }
            }
            // Failed tests made the focus, on their file's group's card.
            for set in kept.tests {
                guard let focus = Self.testsFocus(set, in: snapshot), !notNow.contains(Key(focus)) else { continue }
                let owner = snapshot.project(containing: set.file)
                let at = placed.firstIndex { entry in
                    owner.map { entry.project == $0 } ?? (entry.project == nil && entry.items.contains { $0.file == set.file })
                }
                if let at { candidates[at].append(focus) }
            }
            // Then a project made the focus, on its own group's card, with
            // the rest of the group's focuses to take Next from.
            for ref in kept.projects {
                guard let at = placed.firstIndex(where: { $0.project == ref }),
                      let focus = Self.projectFocus(ref, others: candidates[at], setToday: setToday, queue: queue, in: snapshot),
                      !notNow.contains(Key(focus)) else { continue }
                candidates[at].append(focus)
            }
        }
        let ranked = placed.enumerated().compactMap { index, entry -> (focus: IndexedItem, activity: Date?, index: Int)? in
            Self.card(candidates[index], setToday: setToday, queue: queue, skipped: skipped, in: snapshot)
                .map { ($0, base[index].activity, index) }
        }
        let cards = Dictionary(ranked.map { ($0.index, $0.focus) }, uniquingKeysWith: { a, _ in a })
        let skipOrder = Dictionary(skipped.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        let order = ranked.sorted { a, b in
            // A group whose card was skipped today ranks after the rest,
            // in the order they were skipped.
            let (sa, sb) = (skipOrder[Key(a.focus)] ?? -1, skipOrder[Key(b.focus)] ?? -1)
            if sa != sb { return sa < sb }
            let (ta, tb) = (setToday.contains(Key(a.focus)), setToday.contains(Key(b.focus)))
            if ta != tb { return ta }
            // A project that's the focus leads until another is set today
            // (docs/design/focus.md, Focus a group).
            let (ga, gb) = (a.focus.fileFocus?.isProject == true, b.focus.fileFocus?.isProject == true)
            if ga != gb { return ga }
            let (ya, yb) = (carried == Key(a.focus), carried == Key(b.focus))
            if ya != yb { return ya }
            let (pa, pb) = (a.focus.item.priority?.rawValue ?? 5, b.focus.item.priority?.rawValue ?? 5)
            if pa != pb { return pa < pb }
            let (aa, ab) = (a.activity ?? .distantPast, b.activity ?? .distantPast)
            if aa != ab { return aa > ab }
            return a.index < b.index
        }
        var top = order.first
        var focus = top?.focus
        func groupID(_ index: Int) -> String {
            let entry = placed[index]
            return (entry.project ?? entry.folder).map(Self.id) ?? "other/\(entry.title)"
        }
        // The scope's queue: each group's in turn, as the groups rank.
        var seenInQueue: Set<Key> = []
        var scopeQueue = order.flatMap { Self.queue(candidates[$0.index], setToday: setToday, placements: queue, skipped: skipped, in: snapshot) }
            .filter { seenInQueue.insert(Key($0)).inserted }
        // The #p0s made the focus: a set across projects, so it's on Today's
        // and All tasks' card only, placed in the scope's queue rather than
        // a group's (Focus the #p0s). Its home group is its first #p0's.
        var p0s: IndexedItem?
        var p0Group: Int?
        if tasks, kept.p0s, scope == .today || scope == .all, let made = Self.p0sFocus(in: snapshot), !notNow.contains(Key(made)) {
            p0s = made
            p0Group = made.fileFocus?.nextFile.flatMap { file in
                placed.firstIndex { $0.items.contains { $0.file == file && $0.item.lineNumber == made.fileFocus?.nextLine } }
            }
            // At the front (Focus Now, or set with nothing else the focus),
            // or right behind the focus it was put behind while that's queued.
            let placement = queue.last { $0.key == Key(made) }
            let at = placement?.behind.flatMap { behind in scopeQueue.firstIndex { Key($0) == behind } }.map { $0 + 1 } ?? 0
            scopeQueue.insert(made, at: at)
            scopeQueue = Self.skipping(scopeQueue, skipped)
            if Key(scopeQueue[0]) == Key(made) {
                focus = made
                top = p0Group.map { (made, nil, $0) }
            }
        }

        // The offer: another focus in the finished one's group, then for
        // Today and All tasks the next-ranked focus elsewhere, then the
        // next open item after it, on down its file and then from the top.
        var offer: Offer?
        if let finished, snapshot.items.contains(where: { Key($0) == Key(finished) && $0.item.isDone }),
           let at = placed.firstIndex(where: { $0.items.contains { Key($0) == Key(finished) } }) {
            let open = snapshot.items.filter {
                $0.file == finished.file && Key($0) != Key(finished) && !$0.item.isDone
                    && !$0.item.isSnoozed && isTask($0.item)
                    && $0.item.source != .taggedHeading && !notNow.contains(Key($0))
            }
            let next = cards[at] ?? ((scope == .today || scope == .all) && !fromRow ? focus : nil)
                ?? open.min { a, b in
                    let (wa, wb) = (a.item.line < finished.item.line, b.item.line < finished.item.line)
                    return wa != wb ? wb : a.item.line < b.item.line
                }
            offer = next.map { Offer(candidate: $0, group: groupID(at)) }
        }
        // A section, file or failed-tests focus ended through its rows
        // (question 21): the same offer, from where the block was, led by
        // its failed tests when it had any and they aren't the focus already.
        if offer == nil, let ended, !candidates.joined().contains(where: { Key($0) == ended.key }), p0s.map(Key.init) != ended.key,
           let at = placed.indices.first(where: { groupID($0) == ended.group }) {
            let open = snapshot.items.filter {
                $0.file == ended.file && !$0.item.isDone && !$0.item.isSnoozed && isTask($0.item)
                    && SectionFocus.isOpenTask($0.item) && $0.item.source != .taggedHeading && !notNow.contains(Key($0))
            }
            // A file's focus offers no next (question 183): the card moves
            // on to the next focus, or back to the ask; only a test file's
            // failed tests are still offered.
            let next = ended.key == Self.fileKey(ended.file) ? nil
                : cards[at] ?? ((scope == .today || scope == .all) && !fromRow ? focus : nil)
                ?? open.min { a, b in
                    let (wa, wb) = (a.item.line < ended.line, b.item.line < ended.line)
                    return wa != wb ? wb : a.item.line < b.item.line
                }
            let taken = kept.tests.contains { $0.file == ended.file && Set(ended.failed).isSubset(of: $0.tests) }
            let failed = ended.failed.isEmpty || taken ? nil : FailedTests(file: ended.file, tests: ended.failed)
            if next != nil || failed != nil { offer = Offer(candidate: next, failed: failed, group: groupID(at)) }
        }

        // Today's budget: focus, `#p0`, `#p1` and ideas always show. The
        // other rows fill, finished ones first, since they keep their slots
        // until Squash Done, then the newest lines, in file order, while
        // their project and Today both have room.
        let budget = scope == .today && search.isEmpty ? budget : nil
        func spends(_ indexed: IndexedItem) -> Bool {
            let item = indexed.item
            return isTask(item) && !isOpenFocus(item) && item.priority.map { $0 <= .p1 } != true
        }
        var allowed: [Int: Set<Key>] = [:]
        var held: [Int: Int] = [:]
        var heldBack: Set<Key> = []
        if let budget {
            var pool: [(index: Int, item: IndexedItem)] = []
            for (index, entry) in placed.enumerated() {
                for indexed in entry.items where indexed.item.source != .taggedHeading && spends(indexed) && shown(indexed) {
                    pool.append((index, indexed))
                }
            }
            // A line filled in from a recent file goes by its file's change.
            func newness(_ indexed: IndexedItem) -> Date {
                indexed.openSince ?? (filled.contains(Key(indexed)) ? snapshot.changed[indexed.file] : nil) ?? .distantPast
            }
            pool.sort { a, b in
                if a.item.item.isDone != b.item.item.isDone { return a.item.item.isDone }
                let (na, nb) = (newness(a.item), newness(b.item))
                if na != nb { return na > nb }
                return (a.item.file, a.item.item.line) < (b.item.file, b.item.item.line)
            }
            var used: [Int: Int] = [:]
            var spent = 0
            for (index, indexed) in pool {
                let stillHeld = indexed.item.isDone && heldBefore.contains(Key(indexed))
                if !stillHeld, used[index, default: 0] < budget.perProject, spent < budget.total {
                    allowed[index, default: []].insert(Key(indexed))
                    used[index, default: 0] += 1
                    spent += 1
                } else {
                    held[index, default: 0] += 1
                    heldBack.insert(Key(indexed))
                }
            }
        }

        // The candidate stays in its list while it's offered, since it
        // hasn't moved. Each group's focus raises its section to the top of
        // the group (docs/design/focus.md, Focus raises its block).
        var groups: [Group] = []
        var folded: [Group] = []
        for (index, entry) in placed.enumerated() {
            var layout = Layout()
            if case .project(let ref) = scope, tasks {
                layout = Layout(project: ref, in: snapshot)
                layout.phaseStates = layout.planFile.flatMap { phaseStates[$0] } ?? [:]
                // Showing another file's items, the plan's phases aren't listed.
                if let files, files != .plan { (layout.planFile, layout.plan) = (nil, nil) }
                // A search lists the plan's matches under their phase's
                // heading, as any file's, since its other phases are folded.
                if !search.isEmpty { (layout.planFile, layout.plan) = (nil, nil) }
            }
            layout.headings = snapshot.headings
            if search.isEmpty { layout.editing = editing }
            let health = entry.project.flatMap { snapshot.health[$0] }.map(Self.tone)
            func group(_ fits: (IndexedItem) -> Bool) -> Group? {
                let sections = Self.sections(listed[index], all: entry.items, project: entry.project ?? entry.folder,
                                             raising: cards[index], layout: layout, shown: fits)
                return sections.isEmpty ? nil : Group(title: entry.title, project: entry.project, folder: entry.folder,
                                                      health: health, focus: cards[index], sections: sections)
            }
            let opens = opened.contains(groupID(index))
            let fits = { (indexed: IndexedItem) in
                shown(indexed) && (budget == nil || opens || !spends(indexed) || allowed[index]?.contains(Key(indexed)) == true)
            }
            // A project's own scope says what's snoozed as a whole, even
            // when that's everything in it.
            var snoozed: [Snoozed] = []
            if case .project = scope, tasks, search.isEmpty { snoozed = Self.snoozed(entry.items) }
            if var built = group(fits) ?? (snoozed.isEmpty ? nil : Group(title: entry.title, project: entry.project,
                                                                         folder: entry.folder, health: health,
                                                                         focus: cards[index], sections: [])) {
                built.snoozed = snoozed
                built.held = held[index] ?? 0
                built.opened = opens && built.held > 0
                // Squash Done reaches the finished rows held back too.
                if built.held > 0, let all = group(shown) {
                    for at in built.sections.indices {
                        let full = all.sections.first { $0.id == built.sections[at].id }
                        let shownKeys = Set(built.sections[at].rows.map(Key.init))
                        built.sections[at].heldFinished = full?.rows.filter { $0.item.isDone && !shownKeys.contains(Key($0)) } ?? []
                    }
                    built.heldFinished = all.sections.filter { full in !built.sections.contains { $0.id == full.id } }
                        .flatMap { $0.rows.filter(\.item.isDone) }
                }
                groups.append(built)
            } else if held[index] != nil, let all = group(shown) {
                // No room at all: it folds into the closing line.
                folded.append(all)
            }
        }
        // In Today and All tasks, the card's group leads the list, until
        // the focus goes.
        if scope == .today || scope == .all, offer == nil, let top,
           let at = groups.firstIndex(where: { $0.id == groupID(top.index) }) {
            groups.insert(groups.remove(at: at), at: 0)
        }
        var list = TaskList(focus: offer == nil ? focus : nil, focusGroup: offer == nil ? top.map { groupID($0.index) } : nil,
                            offer: offer, groups: groups + (foldOpen ? folded : []), promptID: Self.promptID(scope))
        list.foldedGroups = folded.map(\.title)
        list.foldedProjects = folded.compactMap(\.project)
        if !foldOpen { list.foldedFinished = folded.flatMap(\.finished) }
        list.filledFromRecent = !filled.isEmpty && list.groups.contains { $0.sections.contains { $0.rows.contains { filled.contains(Key($0)) } } }
        list.foldedRows = folded.reduce(0) { $0 + $1.sections.reduce(0) { $0 + $1.rows.count } }
        list.firstFoldedGroup = foldOpen ? folded.first?.id : nil
        list.budgeted = Set(allowed.values.joined())
        list.heldBack = heldBack
        list.queued = Set(candidates.joined().map(Key.init)).count + (p0s == nil ? 0 : 1)
        if list.focus != nil {
            list.queue = Self.skipping(scopeQueue, skipped)
            list.skipped = Set(skipped).intersection(list.queue.map(Key.init))
        }
        // A file being edited drops back when it's been quiet long enough.
        let settles = editing.values.map { $0.addingTimeInterval(Self.settlingTime) }.min()
        list.nextClear = [nextClear, settles].compactMap(\.self).min()
        return list
    }

    /// A group as placing makes it, before any filter: every listed item
    /// (with its index in the snapshot's items), the open focuses it can
    /// put on its card before Not Now, and when its files last changed.
    struct Placed: Sendable {
        var title: String
        var project: RootPath?
        var folder: RootPath?
        var items: [IndexedItem]
        var indices: [Int]
        var focusable: [IndexedItem]
        var activity: Date?
    }

    /// Each project's items (those in its folder, then those tagged for
    /// it), then for Today and All tasks a group per tag no project claims,
    /// then the loose items by root. Today's and All tasks' are kept with
    /// the snapshot.
    static func placed(_ snapshot: IndexSnapshot, scope: Scope) -> [Placed] {
        switch scope {
        case .today, .all: snapshot.placement.value { place(snapshot, projects: projects(in: snapshot), rest: true) }
        case .project(let ref): place(snapshot, projects: snapshot.project(ref).map { [$0] } ?? [], rest: false)
        }
    }

    private static func place(_ snapshot: IndexSnapshot, projects: [ProjectInfo], rest: Bool) -> [Placed] {
        let all = snapshot.items
        func isListed(_ item: Item) -> Bool { item.kind == .todo || item.kind == .bug || item.kind == .idea || item.kind == .triage }
        func trackedElsewhere(_ indexed: IndexedItem, from project: RootPath?) -> Bool {
            let linked = indexed.item.categoryTags.compactMap { snapshot.tagLinks[$0]?.project }
            guard !linked.isEmpty else { return false }
            return project.map { !linked.contains($0) } ?? true
        }
        func entry(_ title: String, _ project: RootPath?, _ folder: RootPath?, _ indices: [Int]) -> Placed {
            let items = indices.map { all[$0] }
            let focusable = items.filter {
                let item = $0.item
                return (item.kind == .todo || item.kind == .bug) && item.isFocus && !item.isDone && !item.isSnoozed
                    && item.source != .taggedHeading && !trackedElsewhere($0, from: project)
                    // Under a `#focus` heading, the block is the focus, not each of its tasks.
                    && item.tags.contains { $0.role == .focus }
            }
            return Placed(title: title, project: project, folder: folder, items: items, indices: indices,
                          focusable: focusable, activity: activity(items, in: snapshot))
        }
        // `IndexSnapshot.items(in:)`, by index: each project's own, then those tagged for it.
        let wanted = Set(projects.map(\.ref))
        var located: [RootPath: [Int]] = [:]
        var tagged: [RootPath: [Int]] = [:]
        for (index, indexed) in all.enumerated() where isListed(indexed.item) {
            if let project = indexed.project, wanted.contains(project) { located[project, default: []].append(index) }
            var linked: Set<RootPath> = []
            for tag in indexed.item.categoryTags {
                if let project = snapshot.tagLinks[tag]?.project, project != indexed.project, wanted.contains(project),
                   linked.insert(project).inserted {
                    tagged[project, default: []].append(index)
                }
            }
        }
        var placed: [Placed] = []
        var claimed = [Bool](repeating: false, count: all.count)
        for project in projects {
            let indices = (located[project.ref] ?? []) + (tagged[project.ref] ?? [])
            for index in indices { claimed[index] = true }
            placed.append(entry(project.project.name, project.ref, nil, indices))
        }
        guard rest else { return placed }
        // A tag no project claims is its own group, for tasks and ideas
        // alike, named by the tag: by its first such tag.
        let unclaimed = Set(snapshot.tagLinks.compactMap { tag, link -> String? in
            switch link {
            case .unmatched, .unlinked: tag
            default: nil
            }
        })
        let left = all.indices.filter { !claimed[$0] && isListed(all[$0].item) }
        let byTag = Dictionary(grouping: left) { all[$0].item.categoryTags.first(where: unclaimed.contains) }
        for tag in byTag.keys.compactMap(\.self).sorted(by: { $0.localizedStandardCompare($1) == .orderedAscending }) {
            placed.append(entry("#" + tag, nil, nil, byTag[tag] ?? []))
        }
        // The rest are loose items, by the root they're in.
        for root in snapshot.roots {
            let here = (byTag[nil] ?? []).filter { all[$0].root == root.id }
            if !here.isEmpty { placed.append(entry(root.name, nil, RootPath(root: root.id, path: ""), here)) }
        }
        return placed
    }

    /// How long a file stays "being edited" after it last changed: its
    /// sections lead for that long (docs/design/tasks.md, A file being
    /// edited leads; question 104 asks whether it becomes a setting).
    public static let settlingTime: TimeInterval = 60 * 60

    /// The files changed within the settling time, with when they changed.
    public static func editing(in snapshot: IndexSnapshot, now: Date = Date()) -> [RootPath: Date] {
        snapshot.changed.filter { now.timeIntervalSince($0.value) < settlingTime && $0.value <= now.addingTimeInterval(60) }
    }

    /// The items `search` finds, by key: every word turns up in the item's
    /// text, tags or handles, its tagged heading's, its section's name, or
    /// its file's name. A heading or file that matches brings in all it holds.
    /// Each item's fields are read and folded once per snapshot
    /// (`IndexSnapshot.searchFields`), so a keystroke only compares.
    /// By the item's index in `snapshot.items`; a narrowing keystroke
    /// looks only at the last one's matches (`SearchMemo`).
    static func matching(_ snapshot: IndexSnapshot, _ search: SearchQuery) -> [Bool] {
        let entries = snapshot.searchFields()
        var found = [Bool](repeating: false, count: snapshot.items.count)
        for hit in snapshot.searchMemo.hits(search, in: entries) { found[entries[hit].index] = true }
        return found
    }

    /// An item by its file and line: one snapshot's items told apart
    /// without hashing their text, as a `Key` does, for every item a
    /// keystroke matches.
    struct Place: Hashable, Sendable {
        var file: RootPath
        var line: Int

        init(_ indexed: IndexedItem) {
            file = indexed.file
            line = indexed.item.line
        }
    }

    /// What `matching` reads of every item but tagged headings, folded.
    static func searchFields(_ items: [IndexedItem]) -> [SearchEntry] {
        // Each tagged heading by the lines it holds, looked up rather than searched for.
        var headings: [RootPath: [Int: IndexedItem]] = [:]
        for heading in items where heading.item.source == .taggedHeading {
            for line in heading.item.childLines where headings[heading.file]?[line] == nil {
                headings[heading.file, default: [:]][line] = heading
            }
        }
        return items.enumerated().compactMap { index, indexed in
            guard indexed.item.source != .taggedHeading else { return nil }
            var fields = SearchQuery.fields(of: indexed.item.displayText)
            if indexed.item.source == .sectionChild, let heading = headings[indexed.file]?[indexed.item.line] {
                fields += SearchQuery.fields(of: heading.item.displayText)
            } else if let section = indexed.item.section {
                fields += SearchQuery.fields(of: section)
            }
            fields.append((indexed.item.path as NSString).lastPathComponent)
            return SearchEntry(place: Place(indexed), index: index, haystack: SearchQuery.haystack(fields))
        }
    }

    struct SearchEntry: Sendable {
        var place: Place
        /// The item's index in the snapshot's items.
        var index: Int
        var haystack: SearchQuery.Haystack
    }

    /// Tasks first, then ideas (Principles › Tasks before ideas): sections
    /// with tasks lead, by their top task's priority, then those holding
    /// only ideas, by theirs; each keeps its order in the file otherwise.
    /// In a section, tasks come before ideas, each by priority, then newest
    /// first, then their place in the file.
    /// How a project's own scope lays out its rows (docs/design/projects.md,
    /// Project detail): its PLAN.md as one Plan section, phase by phase, and
    /// the lines tagged for it from elsewhere as "Tagged #tag", and the
    /// sections a heading's tag brings here under that heading, "Footer ·
    /// w42" (focus.md, question 10). Other lists go by file and heading only.
    struct Layout {
        var planFile: RootPath?
        var plan: Plan?
        /// A line from elsewhere, by its key: the tag that brings it here.
        var tagged: [Key: String] = [:]
        /// An item from elsewhere that a heading's tag brings here, by its
        /// key: the name of the repo or folder it's in.
        var claimed: [Key: String] = [:]
        /// The plan's phases opened (true) or folded (false) by name; the
        /// rest go by default, the current one open.
        var phaseStates: [String: Bool] = [:]
        /// Each file's headings, for a section's `block`.
        var headings: [RootPath: [SectionFocus.Heading]] = [:]
        /// Files being edited, with when each last changed: their sections
        /// lead, below the focus, the Plan and `#p0` (`editing(in:now:)`).
        var editing: [RootPath: Date] = [:]

        init() {}

        init(project ref: RootPath, in snapshot: IndexSnapshot) {
            let file = RootPath(root: ref.root, path: ref.path.isEmpty ? "PLAN.md" : ref.path + "/PLAN.md")
            if let plan = snapshot.plans[file], !plan.phases.isEmpty {
                (planFile, self.plan) = (file, plan)
            }
            for indexed in snapshot.items(in: ref).tagged {
                guard let tag = indexed.item.categoryTags.first(where: { snapshot.tagLinks[$0]?.project == ref }) else { continue }
                // Its own line's tag gathers it under Tagged; one handed down keeps its heading.
                if indexed.item.tags.contains(where: { $0.role == .category && $0.name == tag }) {
                    tagged[Key(indexed)] = tag
                } else {
                    let home = snapshot.project(containing: indexed.file).flatMap { snapshot.project($0) }?.project.name
                    claimed[Key(indexed)] = home ?? snapshot.roots.first { $0.id == indexed.file.root }?.name ?? indexed.file.root
                }
            }
        }

        /// The phase an item of the plan file sits in, by index; nil above the first.
        func phase(of indexed: IndexedItem) -> Int? {
            guard let plan, indexed.file == planFile else { return nil }
            return plan.phases.lastIndex { $0.line <= indexed.item.line }
        }

        var currentPhase: Int? {
            plan.flatMap { plan in plan.phases.firstIndex { !$0.isComplete } }
        }

        /// The current phase and a focused one open, unless folded by hand
        /// (question 80: a focused phase opens beside the current one).
        var openPhases: Set<Int> {
            guard let plan else { return [] }
            let current = currentPhase
            let focused = focusedPhases
            return Set(plan.phases.indices.filter { phaseStates[plan.phases[$0].name] ?? ($0 == current || focused.contains($0)) })
        }

        var focusedPhases: Set<Int> {
            guard let plan, let planFile, let headings = headings[planFile] else { return [] }
            let lines = Set(headings.filter(\.focus).map(\.line))
            return Set(plan.phases.indices.filter { lines.contains(plan.phases[$0].line) })
        }
    }

    /// The section holding `raising`, the group's focus, leads the rest,
    /// then a project's Plan. The card's item stays a row in its section,
    /// with its `#focus` chip, so you see it in context (2026-10-19).
    /// `all` is every item of the group, for a test file's tally, when
    /// `items` holds only a search's matches.
    private static func sections(_ items: [IndexedItem], all: [IndexedItem]? = nil, project: RootPath?,
                                 raising: IndexedItem? = nil, layout: Layout = Layout(),
                                 shown: (IndexedItem) -> Bool) -> [Section] {
        let headings = items.filter { $0.item.source == .taggedHeading }
        let raised = raising.map { sectionID($0, headings: headings, layout: layout) }
        var built = sections(items, all: all ?? items, headings: headings, project: project, layout: layout, shown: shown)
        for index in built.indices {
            built[index].rows.sort(by: rowOrder)
            // A plan's rows go phase by phase, under each open phase's line.
            if built[index].phases != nil {
                let section = built[index]
                built[index].rows = section.rows.enumerated().sorted { a, b in
                    let (pa, pb) = (section.phase(of: a.element) ?? 0, section.phase(of: b.element) ?? 0)
                    return pa != pb ? pa < pb : a.offset < b.offset
                }.map(\.element)
            }
        }
        let ranked = built.enumerated().map { at, section in
            let tasks = section.rows.filter { $0.item.kind != .idea }
            return (section: section, ideasOnly: tasks.isEmpty, best: (tasks.isEmpty ? section.rows : tasks).map(rank).min() ?? 5, at: at)
        }
        return ranked.sorted { a, b in
            let (ra, rb) = (a.section.id == raised, b.section.id == raised)
            if ra != rb { return ra }
            let (pa, pb) = (a.section.phases != nil, b.section.phases != nil)
            if pa != pb { return pa }
            // A section with a #p0, then one whose file is being edited,
            // newest first (docs/design/tasks.md, A file being edited leads).
            let (za, zb) = (!a.ideasOnly && a.best == 0, !b.ideasOnly && b.best == 0)
            if za != zb { return za }
            if !za {
                let (ea, eb) = (layout.editing[a.section.file], layout.editing[b.section.file])
                if (ea != nil) != (eb != nil) { return ea != nil }
                if let ea, let eb, ea != eb { return ea > eb }
            }
            if a.ideasOnly != b.ideasOnly { return !a.ideasOnly }
            return a.best != b.best ? a.best < b.best : a.at < b.at
        }.map(\.section)
    }

    private static func rank(_ indexed: IndexedItem) -> Int {
        indexed.item.priority?.rawValue ?? 5
    }

    /// Tasks, then ideas; by priority, then the file's order, which is the
    /// user's (tasks.md, 2026-10-21). Today too: newness picks its rows,
    /// not their order.
    private static func rowOrder(_ a: IndexedItem, _ b: IndexedItem) -> Bool {
        let (ia, ib) = (a.item.kind == .idea, b.item.kind == .idea)
        if ia != ib { return ib }
        if rank(a) != rank(b) { return rank(a) < rank(b) }
        return (a.file, a.item.line) < (b.file, b.item.line)
    }

    private static func sections(_ items: [IndexedItem], all: [IndexedItem], headings: [IndexedItem], project: RootPath?,
                                 layout: Layout, shown: (IndexedItem) -> Bool) -> [Section] {
        var sections: [Section] = []
        var index: [String: Int] = [:]
        // The plan shows its phases even with nothing to list.
        if let planFile = layout.planFile, let plan = layout.plan {
            index["plan#\(planFile.root)/\(planFile.path)"] = 0
            sections.append(Section(title: "Plan", file: planFile, source: source(planFile, project: project),
                                    rows: [], phases: plan.phases, currentPhase: layout.currentPhase,
                                    openPhases: layout.openPhases, focusedPhases: layout.focusedPhases))
        }
        // Only the rows shown are sorted: a search shows few of every project's items.
        let ordered = items.filter { $0.item.source != .taggedHeading && shown($0) }
            .sorted { ($0.file, $0.item.line) < ($1.file, $1.item.line) }
        for indexed in ordered {
            let key = sectionID(indexed, headings: headings, layout: layout)
            if let phase = layout.phase(of: indexed), let at = index[key] {
                if sections[at].openPhases.contains(phase) { sections[at].rows.append(indexed) } else { sections[at].folded.append(indexed) }
                continue
            }
            if let at = index[key] {
                sections[at].rows.append(indexed)
                continue
            }
            index[key] = sections.count
            if let tag = layout.tagged[Key(indexed)] {
                sections.append(Section(title: "Tagged #\(tag)", file: indexed.file, source: "", rows: [indexed],
                                        showsSources: true))
            } else {
                let heading = heading(of: indexed, among: headings, layout: layout)
                var title = sectionTitle(indexed, heading: heading)
                if let home = layout.claimed[Key(indexed)] { title += " · " + home }
                var section = Section(title: title, file: indexed.file, source: source(indexed.file, project: project),
                                      heading: heading, rows: [indexed])
                section.block = block(of: indexed, heading: heading, in: layout)
                sections.append(section)
            }
        }
        // A test file's sections count every test they hold, shown or not.
        for at in sections.indices where !sections[at].showsSources && sections[at].phases == nil
            && WellKnownFile.tests.matches(sections[at].file.path) {
            let tests = all.filter {
                $0.item.source != .taggedHeading && $0.file == sections[at].file
                    && sectionID($0, headings: headings, layout: layout) == sections[at].id
            }.compactMap(\.item.testState)
            if !tests.isEmpty { sections[at].tally = TestTally(tests) }
        }
        // A finished phase whose items haven't all rolled off just finished.
        if let at = layout.planFile.flatMap({ index["plan#\($0.root)/\($0.path)"] }), let plan = layout.plan {
            for indexed in sections[at].rows + sections[at].folded {
                if let phase = layout.phase(of: indexed), plan.phases[phase].isComplete {
                    sections[at].justFinished.insert(phase)
                }
            }
        }
        return sections
    }

    /// The heading a section's first row sits under, when it's `##` or
    /// deeper: a tagged heading's own, else the nearest above it with the
    /// section's name.
    private static func block(of indexed: IndexedItem, heading: IndexedItem?, in layout: Layout) -> SectionFocus.Heading? {
        guard let headings = layout.headings[indexed.file] else { return nil }
        let found = if let heading {
            headings.first { $0.line == heading.item.line }
        } else {
            headings.last { $0.line < indexed.item.line }.flatMap { $0.title == indexed.item.section ? $0 : nil }
        }
        return found.flatMap { $0.level >= 2 ? $0 : nil }
    }

    /// The tagged heading an item sits under: a section child's own, or,
    /// for a line tagged itself, the tagged heading it's written under, so
    /// a heading's checkboxes and its tagged lines are one section (T284).
    /// The heading must be the nearest above the line: its section name
    /// says so, and the file's headings, when known, confirm no other
    /// heading of the same name comes between.
    private static func heading(of indexed: IndexedItem, among headings: [IndexedItem], layout: Layout) -> IndexedItem? {
        if indexed.item.source == .sectionChild {
            return headings.first { $0.file == indexed.file && $0.item.childLines.contains(indexed.item.line) }
        }
        guard indexed.item.source == .taggedLine, let section = indexed.item.section,
              let heading = headings.filter({ $0.file == indexed.file && $0.item.line < indexed.item.line }).max(by: { $0.item.line < $1.item.line }),
              heading.item.section == section else { return nil }
        if let all = layout.headings[indexed.file],
           let nearest = all.last(where: { $0.line < indexed.item.line }), nearest.line != heading.item.line {
            return nil
        }
        return heading
    }

    /// A section's name: its heading's, else the item's section, else the
    /// file's. A bugs file's `## Open` reads as the file's name, as a test
    /// file's sections do, since "Open" says nothing about which file it is
    /// (tasks.md › A bugs file's section is named by its file, 2026-11-25).
    public static func sectionTitle(_ indexed: IndexedItem, heading: IndexedItem? = nil) -> String {
        let name = (indexed.item.path as NSString).lastPathComponent
        if let heading { return heading.item.displayText }
        guard let section = indexed.item.section else { return name }
        if section.caseInsensitiveCompare("Open") == .orderedSame, WellKnownFile.bugs.matches(indexed.item.path) { return name }
        return section
    }

    /// The id of the section an item lands in, as `Section.id`.
    private static func sectionID(_ indexed: IndexedItem, headings: [IndexedItem], layout: Layout = Layout()) -> String {
        if layout.phase(of: indexed) != nil, let file = layout.planFile { return "plan#\(file.root)/\(file.path)" }
        if let tag = layout.tagged[Key(indexed)] { return "tagged#Tagged #\(tag)" }
        let heading = heading(of: indexed, among: headings, layout: layout)
        var title = sectionTitle(indexed, heading: heading)
        if let home = layout.claimed[Key(indexed)] { title += " · " + home }
        return "\(indexed.file.root)/\(indexed.file.path)#\(heading?.item.line ?? -1)#\(title)"
    }

    /// The file's path from the project's folder, or from the root when
    /// it's outside the project (a tagged note elsewhere).
    public static func source(_ file: RootPath, project: RootPath?) -> String {
        guard let project, project.contains(file), !project.path.isEmpty else { return file.path }
        return String(file.path.dropFirst(project.path.count + 1))
    }

    /// Amber when anything needs a look, otherwise Moss.
    public static func tone(_ health: ProjectHealth) -> HealthSignal.Tone {
        health.signals.contains { $0.tone == .attention } ? .attention : .healthy
    }
}

/// A test file section's tests by state: passed, failed and still to run.
public struct TestTally: Equatable, Sendable {
    public var passed = 0
    public var failed = 0
    public var notRun = 0

    public init(passed: Int = 0, failed: Int = 0, notRun: Int = 0) {
        (self.passed, self.failed, self.notRun) = (passed, failed, notRun)
    }

    init(_ states: [TestState]) {
        for state in states {
            switch state {
            case .pass: passed += 1
            case .fail: failed += 1
            case .notRun: notRun += 1
            }
        }
    }

    public var total: Int { passed + failed + notRun }
}

/// The Tasks Show submenu's second group: the items from one kind of
/// well-known file, tasks and ideas alike (docs/design/panel.md, Show by
/// kind or by file).
public enum ShowFile: String, CaseIterable, Sendable {
    case plan, tests, bugs

    public var title: String {
        switch self {
        case .plan: "Plan"
        case .tests: "Tests"
        case .bugs: "Bugs"
        }
    }

    /// The file names it takes, matched in any folder, ignoring case.
    public var names: [String] {
        switch self {
        case .plan: ["PLAN.md"]
        case .tests: WellKnownFile.tests.names
        case .bugs: WellKnownFile.bugs.names
        }
    }

    public func matches(_ path: String) -> Bool {
        WellKnownFile.named(path, names)
    }
}

extension TaskList {
    /// Whether the scope has any item from `choice`'s files, so the Show
    /// submenu can offer it; otherwise it stays in the menu, disabled.
    public static func has(_ choice: ShowFile, in snapshot: IndexSnapshot, scope: Scope) -> Bool {
        let items: [IndexedItem] = switch scope {
        case .today, .all: snapshot.items
        case .project(let ref): snapshot.items(in: ref).located
        }
        return items.contains { choice.matches($0.item.path) }
    }
}

extension TaskList {
    /// How many open tasks a project's page lists (docs/design/projects.md,
    /// A project's page shows what's next). To be tuned in use.
    public static let nextCount = 5

    /// A row of a project's page, and the id of the group it's from.
    public struct NextRow: Sendable {
        public var item: IndexedItem
        public var group: String
        public var key: Key { Key(item) }
    }

    /// What a project's page lists from this list, its project's: the open
    /// tasks next up, highest priority first and otherwise in the list's
    /// order, with a plan's other phases after what's listed. Never the focus,
    /// which is on its card, nor ideas, snoozed lines or hand tests. A row in
    /// `keep`, just ticked, holds its place without using up the count.
    /// `open` is every open task in the scope, the focus and other phases
    /// included: what the page's link to Tasks counts.
    public func nextTasks(limit: Int = TaskList.nextCount, keep: Set<Key> = []) -> (rows: [NextRow], open: Int) {
        func isTask(_ item: IndexedItem) -> Bool {
            (item.item.kind == .todo || item.item.kind == .bug) && !item.item.isSnoozed && item.item.source != .taggedHeading
                && Self.isProjectTask(item.item)
        }
        let cards = Set(([focus] + groups.map(\.focus)).compactMap(\.self).map(Key.init))
        var seen = Set<Key>()
        var rows: [NextRow] = []
        for group in groups {
            for section in group.sections {
                for item in section.rows + section.folded where isTask(item) && seen.insert(Key(item)).inserted {
                    rows.append(NextRow(item: item, group: group.id))
                }
            }
        }
        let open = Set(rows.filter { !$0.item.item.isDone }.map { Key($0.item) })
            .union(([focus] + groups.map(\.focus)).compactMap(\.self).filter { isTask($0) && !$0.item.isDone }.map(Key.init))
        func rank(_ item: IndexedItem) -> Int { item.item.priority?.rawValue ?? 5 }
        var left = limit
        var next: [NextRow] = []
        let ranked = rows.enumerated().sorted { (rank($0.element.item), $0.offset) < (rank($1.element.item), $1.offset) }
        for (_, row) in ranked where !cards.contains(Key(row.item)) {
            if row.item.item.isDone {
                if keep.contains(Key(row.item)) { next.append(row) }
            } else if left > 0 {
                left -= 1
                next.append(row)
            }
        }
        return (next, open.count)
    }

    /// This list with only `nextTasks`' rows, in that order, each group's in
    /// one plain section: what the arrow keys and a held tick work on, as the
    /// page draws it. `open` as `nextTasks`.
    public func narrowedToNext(limit: Int = TaskList.nextCount, keep: Set<Key> = []) -> (list: TaskList, open: Int) {
        let next = nextTasks(limit: limit, keep: keep)
        var list = self
        list.groups = groups.compactMap { group in
            let rows = next.rows.filter { $0.group == group.id }.map(\.item)
            guard !rows.isEmpty, var section = group.sections.first else { return nil }
            section.rows = rows
            section.folded = []
            section.phases = nil
            section.currentPhase = nil
            var group = group
            group.sections = [section]
            return group
        }
        return (list, next.open)
    }
}

/// Settings › General › Squash: how long a finished item (or a copy) stays,
/// struck through, counted from when the app first saw it done
/// (docs/design/tasks.md, Roll-off). After 5 minutes is the default.
public enum ClearFinished: String, CaseIterable, Sendable {
    case fiveMinutes, fifteenMinutes, nextDay

    /// A saved choice, a retired one moved to the nearest left
    /// (docs/design/tasks.md, Clear finished items: three choices).
    public init?(saved: String) {
        switch saved {
        case "oneMinute", "threeMinutes": self = .fiveMinutes
        case "oneHour": self = .fifteenMinutes
        case "endOfDay": self = .nextDay
        default: self.init(rawValue: saved)
        }
    }

    /// A delay in minutes, or nil for one counted in calendar days.
    public var delay: TimeInterval? {
        switch self {
        case .fiveMinutes: 5 * 60
        case .fifteenMinutes: 15 * 60
        case .nextDay: nil
        }
    }

    /// When an item first seen done at `done` clears.
    public func clears(doneAt done: Date, calendar: Calendar = .current) -> Date {
        if let delay { return done.addingTimeInterval(delay) }
        let day = calendar.startOfDay(for: done)
        return calendar.date(byAdding: .day, value: 2, to: day) ?? done
    }
}
