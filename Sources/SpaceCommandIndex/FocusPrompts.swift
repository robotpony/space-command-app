import Foundation

/// The daily "What is your focus today?" prompts and yesterday's focus: UI
/// state, kept app-side (docs/design/focus.md, No focus asks once a day). Days
/// are calendar days, like Today. Pure, so it's tested without the app,
/// which stores it as JSON.
public struct FocusPrompts: Codable, Equatable, Sendable {
    /// Prompts put away, by id, with the day they were.
    var done: [String: String] = [:]
    /// The focus that led Today or All tasks, and the day it last did.
    var lead: TaskList.Key?
    var leadDay: String?
    /// The lead from the last day before `leadDay`.
    var previous: TaskList.Key?
    /// The day each open focus was first seen. nil before the first look,
    /// when the focus items already there count as set earlier.
    var firstSeen: [TaskList.Key: String]?
    /// Where focus items were put in their group's queue, oldest first
    /// (docs/design/focus.md, Focusing adds to the queue).
    var placements: [Placement]?
    /// Focus items skipped from the card, oldest first, with the day each
    /// was: at the back of the queue until tomorrow (docs/design/focus.md,
    /// Peek and skip on the card).
    var skips: [Skip]?

    /// A focus put in the queue from the app: at the front (Focus Now), or
    /// right behind another (Focus Next, or the focus Focus Now moved back).
    /// The file only gets the tag; the place is kept here.
    public struct Placement: Codable, Equatable, Sendable {
        public var key: TaskList.Key
        public var behind: TaskList.Key?
        /// The day it was put there.
        var day: String
    }

    public struct Skip: Codable, Equatable, Sendable {
        public var key: TaskList.Key
        var day: String
    }

    public init() {}

    /// Skip: the item goes to the back of its queue for the day, behind any
    /// skipped before it. Nothing is written.
    public mutating func skip(_ key: TaskList.Key, on day: String) {
        var kept = (skips ?? []).filter { $0.key != key && $0.day == day }
        kept.append(Skip(key: key, day: day))
        skips = kept
    }

    /// Focus Now on a skipped item brings it back.
    public mutating func unskip(_ key: TaskList.Key) {
        skips = skips?.filter { $0.key != key }
    }

    /// The items skipped today, in the order they were.
    public func skipped(on day: String) -> [TaskList.Key] {
        (skips ?? []).filter { $0.day == day }.map(\.key)
    }

    /// The placements, oldest first, for ranking each group's queue.
    public var queue: [Placement] { placements ?? [] }

    /// Puts a focus at the front of its group's queue (`behind` nil), or
    /// right behind another, in place of where it was.
    public mutating func place(_ key: TaskList.Key, behind: TaskList.Key?, on day: String) {
        var kept = (placements ?? []).filter { $0.key != key }
        kept.append(Placement(key: key, behind: behind, day: day))
        placements = kept
    }

    public static func day(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Whether the prompt shows: not once it's been answered today, or
    /// once the day has had a focus.
    public func asks(_ id: String, on day: String) -> Bool {
        done[id] != day
    }

    /// Later, a pick, or a focus seen today: the prompt is done for the day.
    /// Old days are dropped.
    public mutating func putAway(_ id: String, on day: String) {
        done = done.filter { $0.value == day }
        done[id] = day
    }

    /// A file's focus ended with its last task: the prompt asks again today,
    /// once nothing else is the focus (question 183).
    public mutating func reopen(_ id: String) {
        done[id] = nil
    }

    /// Yesterday's focus, for ranking Today's: the last day's lead before
    /// today.
    public func carried(on day: String) -> TaskList.Key? {
        leadDay == day ? previous : lead
    }

    /// Notes the open focus items, and returns those set today: first seen
    /// today, whether from the app or typed in an editor.
    public mutating func saw(_ focus: Set<TaskList.Key>, on day: String) -> Set<TaskList.Key> {
        let earlier = firstSeen == nil
        var seen = (firstSeen ?? [:]).filter { focus.contains($0.key) }
        for key in focus where seen[key] == nil { seen[key] = earlier ? "" : day }
        firstSeen = seen
        // A placement goes once its item is no longer a focus: today's stay,
        // since the tag they're for may not have been read yet.
        placements = placements?.filter { focus.contains($0.key) || $0.day == day }
        // A skip lasts the day.
        if skips?.contains(where: { $0.day != day }) == true { skips = skips?.filter { $0.day == day } }
        return Set(seen.filter { $0.value == day }.keys)
    }

    /// The day a focus was first seen, `YYYY-MM-DD`; nil when it was there
    /// before the first look, or never seen.
    public func firstSeenDay(_ key: TaskList.Key) -> String? {
        firstSeen?[key].flatMap { $0.isEmpty ? nil : $0 }
    }

    /// A focus taken from the card's offer counts as set today, so it leads.
    public mutating func chose(_ key: TaskList.Key, on day: String) {
        firstSeen?[key] = day
    }

    /// The focus leading Today or All tasks now.
    public mutating func led(by key: TaskList.Key, on day: String) {
        if leadDay != day {
            previous = lead
            leadDay = day
        }
        lead = key
    }
}
