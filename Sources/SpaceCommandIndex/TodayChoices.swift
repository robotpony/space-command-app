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
        /// Snoozed tasks and ideas with a date, waking before this (nil:
        /// any day), soonest first, each with its day (docs/design/tasks.md,
        /// Snooze dates, round 2).
        case waking(before: Date?)
        /// Snoozed tasks and ideas with no date, oldest first, each with its
        /// age, in Amber once its line is older than `stale`. Today's sample
        /// keeps only tasks past `stale` and not squashed: Stale's old
        /// Snoozed long.
        case undated(stale: Date, sample: Bool)
        /// Tasks and ideas whose dated snooze woke today: Today › New's
        /// Unsnoozed today block.
        case unsnoozed
        /// Failed tests.
        case failed
    }

    /// The date a row shows beside it: its age, the time it was first
    /// seen, or a stale age, in Amber.
    public enum Stamp: Equatable, Sendable {
        case age(Date), time(Date), stale(Date)
        /// The day a dated snooze wakes.
        case wakes(SnoozeDay)
        /// Woke from its snooze today.
        case unsnoozed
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
                case .stale, .undated:
                    rows.sort { a, b in
                        let (da, db) = (Self.lineChanged(a, in: snapshot) ?? .distantPast, Self.lineChanged(b, in: snapshot) ?? .distantPast)
                        return da != db ? da < db : a.item.line < b.item.line
                    }
                case .waking:
                    rows.sort { a, b in
                        let far = SnoozeDay("9999-12-31")!
                        let (da, db) = (a.item.snoozeDay ?? far, b.item.snoozeDay ?? far)
                        return da != db ? da < db : a.item.line < b.item.line
                    }
                case .top, .failed, .unsnoozed:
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
                    case .stale:
                        if let changed = Self.lineChanged(row, in: snapshot) { list.stamps[key] = .stale(changed) }
                    case .undated(let stale, _):
                        if let changed = Self.lineChanged(row, in: snapshot) {
                            list.stamps[key] = changed < stale ? .stale(changed) : .age(changed)
                        }
                    case .waking:
                        if let day = row.item.snoozeDay { list.stamps[key] = .wakes(day) }
                    case .unsnoozed:
                        list.stamps[key] = .unsnoozed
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
        switch self {
        case .new, .waking, .unsnoozed: true
        case .undated(_, let sample): !sample
        case .top, .stale, .failed: false
        }
    }
}

extension TaskList {
    /// Lists drawn as blocks under their own heads, one after another, as
    /// one list, so the keys step through every block's rows: each list's
    /// groups marked with its block (nil for the first's, unmarked), its
    /// stamps kept. Nil when none has a group.
    public static func blocks(_ lists: [(block: String?, list: TaskList?)]) -> TaskList? {
        var merged: TaskList?
        for (block, list) in lists {
            guard var list, !list.groups.isEmpty else { continue }
            if let block { for g in list.groups.indices { list.groups[g].block = block } }
            guard var into = merged else { merged = list; continue }
            into.groups += list.groups
            into.stamps.merge(list.stamps) { a, _ in a }
            merged = into
        }
        return merged
    }

    /// The part of a list of blocks in one block (nil, the unmarked one);
    /// nil when it has no group there.
    public func block(_ block: String?) -> TaskList? {
        var list = self
        list.groups = groups.filter { $0.block == block }
        return list.groups.isEmpty ? nil : list
    }
}

/// How long a snooze lasts: Settings › Tasks › Snooze for, what S writes,
/// and the lengths the Snooze menus offer (docs/design/tasks.md, Snooze
/// dates, round 2).
public enum SnoozeLength: String, CaseIterable, Sendable {
    case oneDay, twoDays, oneWeek, oneMonth, noDate

    /// In Settings: "1 Day".
    public var title: String {
        switch self {
        case .oneDay: "1 Day"
        case .twoDays: "2 Days"
        case .oneWeek: "1 Week"
        case .oneMonth: "1 Month"
        case .noDate: "No Date"
        }
    }

    /// In the Snooze menus: "Tomorrow".
    public var menuTitle: String {
        switch self {
        case .oneDay: "Tomorrow"
        case .twoDays: "In 2 Days"
        case .oneWeek: "In a Week"
        case .oneMonth: "In a Month"
        case .noDate: "No Date"
        }
    }

    /// The day it wakes, counted from the day `now` falls on; nil for No Date.
    public func day(from now: Date = Date(), calendar: Calendar = .current) -> SnoozeDay? {
        let today = SnoozeDay(now, calendar: calendar)
        switch self {
        case .oneDay: return today.adding(days: 1, calendar: calendar)
        case .twoDays: return today.adding(days: 2, calendar: calendar)
        case .oneWeek: return today.adding(days: 7, calendar: calendar)
        case .oneMonth: return today.adding(months: 1, calendar: calendar)
        case .noDate: return nil
        }
    }
}
