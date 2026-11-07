import Foundation
import SpaceCommandCore

/// Today's filter bar past All: Top, New and Stale's blocks of tasks, built
/// as All tasks is and narrowed (docs/design/tasks.md, Today's filters,
/// questions 23–36). Drafts and Finished aren't tasks; the app lists those.
extension TaskList {
    /// What a narrowed list keeps.
    public enum Pick: Equatable, Sendable {
        /// `#p0` and `#p1` tasks, at any age.
        case top
        /// Tasks and ideas whose line was first seen or changed since this.
        case new(since: Date)
        /// Open tasks whose line hasn't changed since this.
        case stale(before: Date)
        /// Snoozed tasks whose line hasn't changed since this.
        case snoozedLong(before: Date)
        /// Failed tests.
        case failed
    }

    /// The date a row shows beside it: its age, the time it was first
    /// seen, or a stale age, in Amber.
    public enum Stamp: Equatable, Sendable {
        case age(Date), time(Date), stale(Date)
    }

    /// When an item's line last changed, as near as the app can tell: when
    /// it was first seen reading as it does now. A line already there when
    /// the app first read its file is no newer than that, nor than the
    /// file's last change.
    public static func lineChanged(_ indexed: IndexedItem, in snapshot: IndexSnapshot) -> Date? {
        if let open = indexed.openSince { return open }
        let seen = indexed.seenSince ?? (indexed.doneBeforeFirstRead ? nil : indexed.doneSince)
        let file = snapshot.changed[indexed.file]
        guard let seen else { return file }
        return file.map { min($0, seen) } ?? seen
    }

    /// When a line counts as new for New: first seen open since the start
    /// of the day, or, finished, first seen done then.
    static func firstSeen(_ indexed: IndexedItem) -> Date? {
        if indexed.item.isDone { return indexed.doneBeforeFirstRead ? nil : indexed.doneSince }
        return indexed.openSince
    }

    func picking(_ pick: Pick, within project: RootPath?, in snapshot: IndexSnapshot, now: Date) -> TaskList {
        var list = self
        if let project { list.groups = groups.filter { $0.project == project } }
        let day: TimeInterval = 86_400
        for (g, group) in list.groups.enumerated() {
            for (s, section) in group.sections.enumerated() {
                var rows = section.rows
                switch pick {
                // Ties keep file order.
                case .new:
                    rows.sort { a, b in
                        let (da, db) = (Self.firstSeen(a) ?? .distantPast, Self.firstSeen(b) ?? .distantPast)
                        return da != db ? da > db : a.item.line < b.item.line
                    }
                case .stale, .snoozedLong:
                    rows.sort { a, b in
                        let (da, db) = (Self.lineChanged(a, in: snapshot) ?? .distantPast, Self.lineChanged(b, in: snapshot) ?? .distantPast)
                        return da != db ? da < db : a.item.line < b.item.line
                    }
                case .top, .failed:
                    break
                }
                list.groups[g].sections[s].rows = rows
                for row in rows {
                    let key = Key(row)
                    switch pick {
                    case .top:
                        // Older than two days, it says how old.
                        if let changed = Self.lineChanged(row, in: snapshot), now.timeIntervalSince(changed) > 2 * day {
                            list.stamps[key] = .age(changed)
                        }
                    case .new:
                        if let seen = Self.firstSeen(row) { list.stamps[key] = .time(seen) }
                    case .stale, .snoozedLong:
                        if let changed = Self.lineChanged(row, in: snapshot) { list.stamps[key] = .stale(changed) }
                    case .failed:
                        break
                    }
                }
            }
            if pick != .top { list.groups[g].focus = nil }
        }
        list.foldedGroups = []
        list.foldedProjects = []
        list.foldedRows = 0
        list.firstFoldedGroup = nil
        return list
    }
}

extension TaskList.Pick {
    /// New lists ideas beside tasks; the rest are tasks.
    var hasIdeas: Bool {
        if case .new = self { return true }
        return false
    }
}
