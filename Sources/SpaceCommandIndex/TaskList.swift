import Foundation
import SpaceCommandCore

/// The Tasks tab's content for a scope, from a snapshot: the focus item,
/// then groups by project, each in sections by file and heading
/// (design/README.md, Panel). Pure, so it's tested without the app.
public struct TaskList: Equatable, Sendable {
    public enum Scope: Hashable, Sendable {
        /// Focus, `#p0` and `#p1`, and items in files changed today or
        /// yesterday, across every project (design/README.md, Today).
        case today
        case all
        case project(RootPath)
    }

    /// Identifies an item across rescans: its file and its anchor's text
    /// and heading. The anchor's neighbours are left out, since finishing
    /// the item next door changes them.
    public struct Key: Hashable, Sendable {
        public var file: RootPath
        public var text: String
        public var heading: String?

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
        public var isDone: Bool { heading != nil && rows.allSatisfy(\.item.isDone) }
    }

    public struct Group: Equatable, Sendable, Identifiable {
        public var title: String
        /// nil for a group of items outside any project (a vault or a root).
        public var project: RootPath?
        /// The vault or root a group outside every project comes from.
        public var folder: RootPath?
        public var health: HealthSignal.Tone?
        public var sections: [Section]

        public var id: String {
            let ref = project ?? folder
            return ref.map { "\($0.root)/\($0.path)" } ?? "other/\(title)"
        }
    }

    public var focus: IndexedItem?
    public var groups: [Group]

    /// The scope menu's projects, by name.
    public static func projects(in snapshot: IndexSnapshot) -> [ProjectInfo] {
        snapshot.projects.sorted { $0.project.name.localizedStandardCompare($1.project.name) == .orderedAscending }
    }

    /// `keep` holds items finished while the view has been open: they stay,
    /// struck through, until you leave it.
    public static func build(_ snapshot: IndexSnapshot, scope: Scope, keep: Set<Key> = [],
                             now: Date = Date(), calendar: Calendar = .current) -> TaskList {
        let since = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)) ?? now
        func shown(_ indexed: IndexedItem) -> Bool {
            let item = indexed.item
            guard item.kind == .todo || item.kind == .bug, !item.isSnoozed else { return false }
            guard !item.isDone || keep.contains(Key(indexed)) else { return false }
            guard scope == .today else { return true }
            return item.isFocus || item.priority.map { $0 <= .p1 } == true
                || snapshot.changed[indexed.file].map { $0 >= since } == true
        }

        var placed: [(title: String, project: RootPath?, folder: RootPath?, items: [IndexedItem])] = []
        var claimed: Set<Key> = []
        let projects: [ProjectInfo] = switch scope {
        case .today, .all: Self.projects(in: snapshot)
        case .project(let ref): snapshot.project(ref).map { [$0] } ?? []
        }
        for project in projects {
            let (located, tagged) = snapshot.items(in: project.ref)
            let items = (located + tagged).filter { $0.item.kind == .todo || $0.item.kind == .bug }
            claimed.formUnion(items.map(Key.init))
            placed.append((project.project.name, project.ref, nil, items))
        }
        if scope == .all || scope == .today {
            // Items outside every project, by the vault they're in (named
            // after its folder), then by the root for the rest.
            let rest = snapshot.items.filter { !claimed.contains(Key($0)) && ($0.item.kind == .todo || $0.item.kind == .bug) }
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

        let all = placed.flatMap(\.items)
        let focus = all.filter { $0.item.isFocus && !$0.item.isDone && !$0.item.isSnoozed && $0.item.source != .taggedHeading }
            .min { ($0.file, $0.item.line) < ($1.file, $1.item.line) }

        var groups: [Group] = []
        for entry in placed {
            let sections = Self.sections(entry.items, project: entry.project ?? entry.folder, focus: focus, shown: shown)
            guard !sections.isEmpty else { continue }
            let health = entry.project.flatMap { snapshot.health[$0] }.map(Self.tone)
            groups.append(Group(title: entry.title, project: entry.project, folder: entry.folder, health: health,
                                sections: sections))
        }
        return TaskList(focus: focus, groups: groups)
    }

    private static func sections(_ items: [IndexedItem], project: RootPath?, focus: IndexedItem?,
                                 shown: (IndexedItem) -> Bool) -> [Section] {
        let headings = items.filter { $0.item.source == .taggedHeading }
        var sections: [Section] = []
        var index: [String: Int] = [:]
        let ordered = items.sorted { ($0.file, $0.item.line) < ($1.file, $1.item.line) }
        for indexed in ordered where indexed.item.source != .taggedHeading && shown(indexed) {
            if let focus, Key(indexed) == Key(focus) { continue }
            let heading = indexed.item.source == .sectionChild
                ? headings.first { $0.file == indexed.file && $0.item.childLines.contains(indexed.item.line) }
                : nil
            let title = heading?.item.displayText ?? indexed.item.section ?? (indexed.item.path as NSString).lastPathComponent
            let key = "\(indexed.file.root)/\(indexed.file.path)#\(heading?.item.line ?? -1)#\(title)"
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

    /// The file's path from the project's folder, or from the root when
    /// it's outside the project (a tagged note elsewhere).
    static func source(_ file: RootPath, project: RootPath?) -> String {
        guard let project, project.contains(file), !project.path.isEmpty else { return file.path }
        return String(file.path.dropFirst(project.path.count + 1))
    }

    /// Amber when anything needs a look, otherwise Moss.
    static func tone(_ health: ProjectHealth) -> HealthSignal.Tone {
        health.signals.contains { $0.tone == .attention } ? .attention : .healthy
    }
}
