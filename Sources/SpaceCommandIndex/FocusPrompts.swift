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

    public init() {}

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
        return Set(seen.filter { $0.value == day }.keys)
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
