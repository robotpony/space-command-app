import Foundation

/// The day a dated snooze wakes, written `#snooze/2026-12-20`: snoozed
/// until the start of that day, local time (docs/design/tasks.md, Snooze
/// dates, round 1). A calendar day, with no time or zone of its own.
public struct SnoozeDay: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    /// `2026-12-20`, strictly: four digits, two, two, and a real date.
    public init?(_ text: some StringProtocol) {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              parts.allSatisfy({ $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }),
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              (1...12).contains(month), (1...31).contains(day) else { return nil }
        var components = DateComponents(year: year, month: month, day: day)
        components.calendar = Calendar(identifier: .gregorian)
        guard components.isValidDate else { return nil }
        self.year = year
        self.month = month
        self.day = day
    }

    /// The day `date` falls on, in `calendar`.
    public init(_ date: Date, calendar: Calendar = .current) {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        year = components.year ?? 1970
        month = components.month ?? 1
        day = components.day ?? 1
    }

    /// Midnight at the start of the day, in `calendar`'s zone.
    public func start(_ calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
    }

    /// The day `days` later (earlier when negative).
    public func adding(days: Int, calendar: Calendar = .current) -> SnoozeDay {
        SnoozeDay(calendar.date(byAdding: .day, value: days, to: start(calendar)) ?? start(calendar), calendar: calendar)
    }

    /// The day `months` later, clamped to the month's end (Jan 31 + 1 is Feb 28).
    public func adding(months: Int, calendar: Calendar = .current) -> SnoozeDay {
        SnoozeDay(calendar.date(byAdding: .month, value: months, to: start(calendar)) ?? start(calendar), calendar: calendar)
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// The tag as the app writes it: `snooze/2026-12-20`.
    public var tag: String { "snooze/\(description)" }

    public static func < (lhs: SnoozeDay, rhs: SnoozeDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

extension Tag {
    /// For a snooze tag with a date, the day it wakes; nil for a bare
    /// `#snooze`, a date that doesn't parse (`#snooze/someday`, which reads
    /// as a bare snooze), or any other tag.
    public var snoozeDay: SnoozeDay? {
        guard role == .snooze, let slash = raw.firstIndex(of: "/") else { return nil }
        return SnoozeDay(raw[raw.index(after: slash)...])
    }
}
