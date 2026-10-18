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
        case project(RootPath)
        /// A vault's items outside every project, as its group in All tasks.
        case vault(RootPath)
    }

    /// Identifies an item across rescans: its file and its anchor's text
    /// and heading. The anchor's neighbours are left out, since finishing
    /// the item next door changes them.
    public struct Key: Hashable, Sendable, Codable {
        public var file: RootPath
        public var text: String
        public var heading: String?

        init(file: RootPath, text: String, heading: String?) {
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

    public struct Section: Equatable, Sendable, Identifiable {
        /// The heading's label, tags included, or the file's name.
        public var title: String
        public var file: RootPath
        /// The file, relative to the group's project.
        public var source: String
        /// For a tagged `###` section: its heading, which is a label, not a row.
        public var heading: IndexedItem?
        public var rows: [IndexedItem]

        public var id: String { "\(file.root)/\(file.path)#\(heading?.item.line ?? -1)#\(title)" }
        /// A tagged section strikes through once its items are all done.
        /// One shown only for the focus on the card has no rows, and isn't.
        public var isDone: Bool { heading != nil && !rows.isEmpty && rows.allSatisfy(\.item.isDone) }
        /// Its finished rows, for Squash Done.
        public var finished: [IndexedItem] { rows.filter(\.item.isDone) }
    }

    public struct Group: Equatable, Sendable, Identifiable {
        public var title: String
        /// nil for a group of items outside any project (a vault or a root).
        public var project: RootPath?
        /// The vault or root a group outside every project comes from.
        public var folder: RootPath?
        /// A vault's group gets a scope and the daily prompt; a folder's
        /// loose items get neither.
        public var isVault: Bool
        public var health: HealthSignal.Tone?
        /// The one on the group's card, from its open `#focus` items.
        public var focus: IndexedItem?
        public var sections: [Section]

        public var id: String {
            let ref = project ?? folder
            return ref.map(TaskList.id) ?? "other/\(title)"
        }

        public var finished: [IndexedItem] { sections.flatMap(\.finished) }
    }

    /// What the card offers once its focus is finished: one candidate,
    /// written only if it's taken (docs/design/focus.md, Finishing a focus
    /// offers the next one).
    public struct Offer: Equatable, Sendable {
        public var candidate: IndexedItem
        /// The finished focus's group, whose prompt is put away with it.
        public var group: String
    }

    /// The card: the scope's group's focus, or for Today and All tasks the
    /// top-ranking one across groups. nil while there's an offer.
    public var focus: IndexedItem?
    /// The id of the group whose focus is on the card.
    public var focusGroup: String?
    public var offer: Offer?
    public var groups: [Group]
    /// The daily prompt the card shows when there's no focus: "today",
    /// "all", or the group's id. Loose items have none.
    public var promptID: String?

    static func id(_ ref: RootPath) -> String { "\(ref.root)/\(ref.path)" }

    /// The finished rows in view, each once (an item tagged for two
    /// projects has a row in each group), for Squash Done in the header.
    public var finished: [IndexedItem] {
        var seen = Set<Key>()
        return groups.flatMap(\.finished).filter { seen.insert(Key($0)).inserted }
    }

    /// The scope's daily prompt, as `promptID`.
    public static func promptID(_ scope: Scope) -> String {
        switch scope {
        case .today: "today"
        case .all: "all"
        case .project(let ref), .vault(let ref): id(ref)
        }
    }

    /// The scope menu's vaults, by name: those outside every project. One
    /// at a root's top is named after the root, as its group is.
    public static func vaults(in snapshot: IndexSnapshot) -> [(name: String, ref: RootPath)] {
        snapshot.vaults.filter { snapshot.project(containing: $0) == nil }.map { vault in
            let name = vault.path.isEmpty
                ? snapshot.roots.first { $0.id == vault.root }?.name ?? vault.root
                : (vault.path as NSString).lastPathComponent
            return (name, vault)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// The scope menu's projects, then its vaults, by name, a nested repo
    /// named by its parent ("fugu (in not-a-chef)"). Names two share are
    /// told apart: a vault by "(vault)", and any still alike by
    /// where they are instead ("app (projects/work)").
    public static func scopes(in snapshot: IndexSnapshot) -> [(name: String, scope: Scope)] {
        // Someone else's repo is listed only while it has items.
        let listed = projects(in: snapshot).filter { $0.isYours || !snapshot.items(in: $0.ref).located.isEmpty }
        func name(_ project: ProjectInfo) -> String {
            guard let ref = project.parent, let parent = snapshot.project(ref) else { return project.project.name }
            return "\(project.project.name) (in \(parent.project.name))"
        }
        var entries: [(name: String, scope: Scope, ref: RootPath, plain: String)] =
            listed.map { (name($0), .project($0.ref), $0.ref, name($0)) }
            + vaults(in: snapshot).map { ($0.name, .vault($0.ref), $0.ref, $0.name) }
        func clashes() -> [String: Int] { Dictionary(entries.map { ($0.name, 1) }, uniquingKeysWith: +) }
        var counts = clashes()
        for index in entries.indices where counts[entries[index].name, default: 0] > 1 {
            if case .vault = entries[index].scope { entries[index].name += " (vault)" }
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

    /// How active a group is, for ranking Today's focus: the newest change
    /// among its task files. It stands in for the measure the Projects
    /// tab's momentum board will use.
    static func activity(_ items: [IndexedItem], in snapshot: IndexSnapshot) -> Date? {
        Set(items.map(\.file)).compactMap { snapshot.changed[$0] }.max()
    }

    /// The card's pick from a group's focus items, ranked as Today ranks:
    /// a focus set today (`setToday`), then the highest priority, then the
    /// most recently changed file, then the first in the list.
    static func card(_ candidates: [IndexedItem], setToday: Set<Key> = [], in snapshot: IndexSnapshot) -> IndexedItem? {
        candidates.min { a, b in
            let (ta, tb) = (setToday.contains(Key(a)), setToday.contains(Key(b)))
            if ta != tb { return ta }
            let (pa, pb) = (a.item.priority?.rawValue ?? 5, b.item.priority?.rawValue ?? 5)
            if pa != pb { return pa < pb }
            let (ca, cb) = (snapshot.changed[a.file] ?? .distantPast, snapshot.changed[b.file] ?? .distantPast)
            if ca != cb { return ca > cb }
            return (a.file, a.item.line) < (b.file, b.item.line)
        }
    }

    /// The scope menu's projects, by name, each nested repo right after its
    /// parent.
    public static func projects(in snapshot: IndexSnapshot) -> [ProjectInfo] {
        let byName = snapshot.projects.sorted { $0.project.name.localizedStandardCompare($1.project.name) == .orderedAscending }
        let children = Dictionary(grouping: byName.filter { $0.parent != nil }) { $0.parent! }
        var ordered: [ProjectInfo] = []
        func add(_ project: ProjectInfo) {
            ordered.append(project)
            for child in children[project.ref] ?? [] { add(child) }
        }
        for project in byName where project.parent == nil { add(project) }
        return ordered
    }

    /// Finished items roll off: each list keeps those first seen done today
    /// or yesterday, struck through (docs/design/tasks.md, Roll-off).
    /// `keep` holds items finished while the view has been open: they stay,
    /// struck through, until you leave it. For Today and All tasks, a focus
    /// in `setToday` leads, then `carried`, yesterday's, while it's open.
    /// `finished` is a focus checked off on the card, as it was before:
    /// once it reads as done, the card offers the next one. `fromRow` is a
    /// focus checked off as a row instead, while the card showed another,
    /// so the next-ranked focus elsewhere (that one) isn't offered. Focus
    /// items in `notNow` were turned down, and stay off the cards. `tasks`
    /// and `ideas` are the scope menu's filters: ideas sit in their groups
    /// beside tasks, and Today's are `#p0`/`#p1` or first seen in the last
    /// two days. The focus card stays a task's either way.
    public static func build(_ snapshot: IndexSnapshot, scope: Scope, tasks: Bool = true, ideas: Bool = false,
                             keep: Set<Key> = [],
                             setToday: Set<Key> = [], carried: Key? = nil,
                             finished: IndexedItem? = nil, fromRow: Bool = false, notNow: Set<Key> = [],
                             now: Date = Date(), calendar: Calendar = .current) -> TaskList {
        let since = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)) ?? now
        func isTask(_ item: Item) -> Bool { item.kind == .todo || item.kind == .bug }
        func isListed(_ item: Item) -> Bool { isTask(item) || item.kind == .idea }
        func isOpenFocus(_ item: Item) -> Bool { isTask(item) && item.isFocus && !item.isDone && !item.isSnoozed }
        // Roll-off: finished items stay, struck through, through the day
        // after they're first seen done. Those already done when the app
        // first read them have no real finish time, so they're gone at once.
        func isRecentlyDone(_ indexed: IndexedItem) -> Bool {
            !indexed.doneBeforeFirstRead && indexed.doneSince.map { $0 >= since } == true
        }
        func shown(_ indexed: IndexedItem) -> Bool {
            let item = indexed.item
            guard isTask(item) ? tasks : item.kind == .idea && ideas, !item.isSnoozed else { return false }
            // Squash Done rolls it off now, even one finished in this view.
            guard !item.isDone || !indexed.squashed && (keep.contains(Key(indexed)) || isRecentlyDone(indexed))
            else { return false }
            guard scope == .today else { return true }
            // Today shows one focus, on the card, and no others as rows.
            guard !isOpenFocus(item) else { return false }
            if item.priority.map({ $0 <= .p1 }) == true { return true }
            // An idea is judged by its line, a task by its file.
            if item.kind == .idea { return indexed.ideaSince.map { $0 >= since } == true || keep.contains(Key(indexed)) }
            return snapshot.changed[indexed.file].map { $0 >= since } == true
        }

        var placed: [(title: String, project: RootPath?, folder: RootPath?, items: [IndexedItem])] = []
        var claimed: Set<Key> = []
        let projects: [ProjectInfo] = switch scope {
        case .today, .all, .vault: Self.projects(in: snapshot)
        case .project(let ref): snapshot.project(ref).map { [$0] } ?? []
        }
        for project in projects {
            let (located, tagged) = snapshot.items(in: project.ref)
            let items = (located + tagged).filter { isListed($0.item) }
            claimed.formUnion(items.map(Key.init))
            placed.append((project.project.name, project.ref, nil, items))
        }
        if case .project = scope {} else {
            var rest = snapshot.items.filter { !claimed.contains(Key($0)) && isListed($0.item) }
            if case .vault = scope {} else {
                // A tag no project claims is its own group, for tasks and
                // ideas alike, named by the tag: by its first such tag.
                let unclaimed = Set(snapshot.tagLinks.compactMap { tag, link -> String? in
                    switch link {
                    case .unmatched, .unlinked: tag
                    default: nil
                    }
                })
                let byTag = Dictionary(grouping: rest) { $0.item.categoryTags.first(where: unclaimed.contains) }
                for tag in byTag.keys.compactMap(\.self).sorted(by: { $0.localizedStandardCompare($1) == .orderedAscending }) {
                    placed.append(("#" + tag, nil, nil, byTag[tag] ?? []))
                }
                rest = byTag[nil] ?? []
            }
            // The rest by the vault they're in (named after its folder),
            // then by the root.
            for root in snapshot.roots {
                let here = rest.filter { $0.root == root.id }
                let vaults = snapshot.vaults.filter { $0.root == root.id && !$0.path.isEmpty }
                let byVault = Dictionary(grouping: here) { IndexSnapshot.deepest(vaults, containing: $0.file) }
                let named = vaults.map { ($0, ($0.path as NSString).lastPathComponent) }
                    .sorted { $0.1.localizedStandardCompare($1.1) == .orderedAscending }
                for (vault, name) in named {
                    if let items = byVault[vault] { placed.append((name, nil, vault, items)) }
                }
                if let items = byVault[nil] { placed.append((root.name, nil, RootPath(root: root.id, path: ""), items)) }
            }
        }
        if case .vault(let ref) = scope {
            placed = placed.filter { $0.project == nil && $0.folder == ref }
        }

        // Each group's card, then the scope's: for Today and All tasks, a
        // focus set today, then yesterday's while it's open, then priority,
        // then the group's activity, then the groups' order.
        // A focus tagged for another project is that project's: it leaves
        // the card where its line lives (docs/architecture.md, Projects).
        func trackedElsewhere(_ indexed: IndexedItem, from project: RootPath?) -> Bool {
            let linked = indexed.item.categoryTags.compactMap { snapshot.tagLinks[$0]?.project }
            guard !linked.isEmpty else { return false }
            return project.map { !linked.contains($0) } ?? true
        }
        let ranked = placed.enumerated().compactMap { index, entry -> (focus: IndexedItem, activity: Date?, index: Int)? in
            let candidates = entry.items.filter {
                isOpenFocus($0.item) && $0.item.source != .taggedHeading && !notNow.contains(Key($0))
                    && !trackedElsewhere($0, from: entry.project)
            }
            return Self.card(candidates, setToday: setToday, in: snapshot).map { ($0, Self.activity(entry.items, in: snapshot), index) }
        }
        let cards = Dictionary(ranked.map { ($0.index, $0.focus) }, uniquingKeysWith: { a, _ in a })
        let top = ranked.min { a, b in
            let (ta, tb) = (setToday.contains(Key(a.focus)), setToday.contains(Key(b.focus)))
            if ta != tb { return ta }
            let (ya, yb) = (carried == Key(a.focus), carried == Key(b.focus))
            if ya != yb { return ya }
            let (pa, pb) = (a.focus.item.priority?.rawValue ?? 5, b.focus.item.priority?.rawValue ?? 5)
            if pa != pb { return pa < pb }
            let (aa, ab) = (a.activity ?? .distantPast, b.activity ?? .distantPast)
            if aa != ab { return aa > ab }
            return a.index < b.index
        }
        let focus = top?.focus
        func groupID(_ index: Int) -> String {
            let entry = placed[index]
            return (entry.project ?? entry.folder).map(Self.id) ?? "other/\(entry.title)"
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

        // The candidate stays in its list while it's offered, since it
        // hasn't moved. Each group's focus raises its section to the top of
        // the group (docs/design/focus.md, Focus raises its block).
        var groups: [Group] = []
        for (index, entry) in placed.enumerated() {
            let sections = Self.sections(entry.items, project: entry.project ?? entry.folder,
                                         focus: offer == nil ? focus : nil, raising: cards[index],
                                         keepsHeading: tasks, shown: shown)
            guard !sections.isEmpty else { continue }
            let health = entry.project.flatMap { snapshot.health[$0] }.map(Self.tone)
            let isVault = entry.folder.map { snapshot.vaults.contains($0) } ?? false
            groups.append(Group(title: entry.title, project: entry.project, folder: entry.folder, isVault: isVault,
                                health: health, focus: cards[index], sections: sections))
        }
        // In Today and All tasks, the card's group leads the list, until
        // the focus goes.
        if scope == .today || scope == .all, offer == nil, let top,
           let at = groups.firstIndex(where: { $0.id == groupID(top.index) }) {
            groups.insert(groups.remove(at: at), at: 0)
        }
        return TaskList(focus: offer == nil ? focus : nil, focusGroup: offer == nil ? top.map { groupID($0.index) } : nil,
                        offer: offer, groups: groups, promptID: Self.promptID(scope))
    }

    /// Tasks first, then ideas (Principles › Tasks before ideas): sections
    /// with tasks lead, by their top task's priority, then those holding
    /// only ideas, by theirs; each keeps its order in the file otherwise.
    /// In a section, tasks come before ideas, each by priority, then newest
    /// first, then their place in the file.
    /// The section holding `raising`, the group's focus, leads the rest.
    /// When that focus is the one on the card and was its section's only
    /// open item, the section still shows (`keepsHeading`), so the set
    /// visibly rises.
    private static func sections(_ items: [IndexedItem], project: RootPath?, focus: IndexedItem?,
                                 raising: IndexedItem? = nil, keepsHeading: Bool = true,
                                 shown: (IndexedItem) -> Bool) -> [Section] {
        let headings = items.filter { $0.item.source == .taggedHeading }
        let raised = raising.map { sectionID($0, headings: headings) }
        var built = sections(items, headings: headings, project: project, focus: focus, shown: shown)
        if keepsHeading, let raising, let focus, Key(raising) == Key(focus), let raised,
           !built.contains(where: { $0.id == raised }) {
            let heading = heading(of: raising, among: headings)
            let title = heading?.item.displayText ?? raising.item.section ?? (raising.item.path as NSString).lastPathComponent
            built.append(Section(title: title, file: raising.file, source: source(raising.file, project: project),
                                 heading: heading, rows: []))
        }
        for index in built.indices {
            built[index].rows.sort(by: rowOrder)
        }
        let ranked = built.enumerated().map { at, section in
            let tasks = section.rows.filter { $0.item.kind != .idea }
            return (section: section, ideasOnly: tasks.isEmpty, best: (tasks.isEmpty ? section.rows : tasks).map(rank).min() ?? 5, at: at)
        }
        return ranked.sorted { a, b in
            let (ra, rb) = (a.section.id == raised, b.section.id == raised)
            if ra != rb { return ra }
            if a.ideasOnly != b.ideasOnly { return !a.ideasOnly }
            return a.best != b.best ? a.best < b.best : a.at < b.at
        }.map(\.section)
    }

    private static func rank(_ indexed: IndexedItem) -> Int {
        indexed.item.priority?.rawValue ?? 5
    }

    private static func rowOrder(_ a: IndexedItem, _ b: IndexedItem) -> Bool {
        let (ia, ib) = (a.item.kind == .idea, b.item.kind == .idea)
        if ia != ib { return ib }
        if rank(a) != rank(b) { return rank(a) < rank(b) }
        let (na, nb) = (a.openSince ?? .distantPast, b.openSince ?? .distantPast)
        if na != nb { return na > nb }
        return a.item.line < b.item.line
    }

    private static func sections(_ items: [IndexedItem], headings: [IndexedItem], project: RootPath?,
                                 focus: IndexedItem?, shown: (IndexedItem) -> Bool) -> [Section] {
        var sections: [Section] = []
        var index: [String: Int] = [:]
        let ordered = items.sorted { ($0.file, $0.item.line) < ($1.file, $1.item.line) }
        for indexed in ordered where indexed.item.source != .taggedHeading && shown(indexed) {
            if let focus, Key(indexed) == Key(focus) { continue }
            let heading = heading(of: indexed, among: headings)
            let title = heading?.item.displayText ?? indexed.item.section ?? (indexed.item.path as NSString).lastPathComponent
            let key = sectionID(indexed, headings: headings)
            if let at = index[key] {
                sections[at].rows.append(indexed)
            } else {
                index[key] = sections.count
                sections.append(Section(title: title, file: indexed.file, source: source(indexed.file, project: project),
                                        heading: heading, rows: [indexed]))
            }
        }
        return sections
    }

    /// A section child's tagged `###` heading.
    private static func heading(of indexed: IndexedItem, among headings: [IndexedItem]) -> IndexedItem? {
        guard indexed.item.source == .sectionChild else { return nil }
        return headings.first { $0.file == indexed.file && $0.item.childLines.contains(indexed.item.line) }
    }

    /// The id of the section an item lands in, as `Section.id`.
    private static func sectionID(_ indexed: IndexedItem, headings: [IndexedItem]) -> String {
        let heading = heading(of: indexed, among: headings)
        let title = heading?.item.displayText ?? indexed.item.section ?? (indexed.item.path as NSString).lastPathComponent
        return "\(indexed.file.root)/\(indexed.file.path)#\(heading?.item.line ?? -1)#\(title)"
    }

    /// The file's path from the project's folder, or from the root when
    /// it's outside the project (a tagged note elsewhere).
    static func source(_ file: RootPath, project: RootPath?) -> String {
        guard let project, project.contains(file), !project.path.isEmpty else { return file.path }
        return String(file.path.dropFirst(project.path.count + 1))
    }

    /// Amber when anything needs a look, otherwise Moss.
    public static func tone(_ health: ProjectHealth) -> HealthSignal.Tone {
        health.signals.contains { $0.tone == .attention } ? .attention : .healthy
    }
}
