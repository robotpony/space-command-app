import Foundation

/// Dates as people say them (docs/design/README.md, Dates): relative inside a
/// window (`3 days ago`), absolute outside it (`Sep 4th, 2026`). A date is
/// shown one way at a time; `alternate` is the other form, for click to
/// reveal.
public struct FriendlyDate: Sendable, Equatable {
    public enum Style: String, Sendable, Codable, CaseIterable {
        /// `Sep 4th, 2026`, the default. English only: other languages get
        /// the system format, since ordinals don't carry over.
        case ordinal
        /// `4 September 2026`
        case dayMonthYear
        /// `2026-09-04`
        case iso
        /// The system's medium date.
        case system
    }

    public var style: Style
    /// Days either side of now that read as relative; nil is always absolute.
    public var relativeWithin: Int?
    public var calendar: Calendar
    public var locale: Locale

    public init(style: Style = .ordinal, relativeWithin: Int? = 30,
                calendar: Calendar = .autoupdatingCurrent, locale: Locale = .autoupdatingCurrent) {
        self.style = style
        self.relativeWithin = relativeWithin
        self.calendar = calendar
        self.locale = locale
    }

    /// The form to show. `withYear: false` is for dates under a year heading
    /// (`Mar 18th`).
    public func string(for date: Date, now: Date = .now, withYear: Bool = true) -> String {
        isRelative(date, now: now) ? relative(date, now: now) : absolute(date, withYear: withYear)
    }

    /// The form not shown, revealed by a click.
    public func alternate(for date: Date, now: Date = .now, withYear: Bool = true) -> String {
        isRelative(date, now: now) ? absolute(date, withYear: withYear) : relative(date, now: now)
    }

    public func isRelative(_ date: Date, now: Date = .now) -> Bool {
        guard let relativeWithin else { return false }
        return abs(days(from: now, to: date)) <= relativeWithin
    }

    /// `today`, `yesterday`, `3 days ago`, `2 weeks ago`, `in 4 months`.
    public func relative(_ date: Date, now: Date = .now) -> String {
        let days = days(from: now, to: date)
        switch days {
        case 0: return "today"
        case -1: return "yesterday"
        case 1: return "tomorrow"
        default: break
        }
        let span = abs(days)
        let (count, unit): (Int, String) =
            span < 7 ? (span, "day")
            : span < 30 ? (Int((Double(span) / 7).rounded()), "week")
            : span < 365 ? (max(1, Int((Double(span) / 30).rounded())), "month")
            : (Int((Double(span) / 365).rounded()), "year")
        let amount = "\(count) \(unit)\(count == 1 ? "" : "s")"
        return days < 0 ? "\(amount) ago" : "in \(amount)"
    }

    public func absolute(_ date: Date, withYear: Bool = true) -> String {
        // The written-out English and ISO forms are Gregorian, whatever the
        // system's calendar: a Hebrew year has a 13th month.
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return "" }
        switch style {
        case .ordinal where locale.language.languageCode == .english:
            let ordinal = Self.ordinals.string(from: day as NSNumber) ?? "\(day)"
            let name = Self.months[month - 1]
            return withYear ? "\(name) \(ordinal), \(year)" : "\(name) \(ordinal)"
        case .iso:
            return String(format: "%04d-%02d-%02d", year, month, day)
        case .dayMonthYear:
            return formatted(date, template: withYear ? "d MMMM y" : "d MMMM", fixed: true)
        case .ordinal, .system:
            return formatted(date, template: withYear ? "yMMMd" : "MMMd", fixed: false)
        }
    }

    private func days(from now: Date, to date: Date) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
    }

    /// A fixed format keeps its order (`4 September 2026`); a template takes
    /// the locale's.
    private func formatted(_ date: Date, template: String, fixed: Bool) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        if fixed {
            formatter.dateFormat = template
        } else {
            formatter.setLocalizedDateFormatFromTemplate(template)
        }
        return formatter.string(from: date)
    }

    /// Three-letter months whatever the English region: en_CA's own
    /// abbreviation is "Sept.", and the design is `Sep`.
    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    private static let ordinals: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en")
        formatter.numberStyle = .ordinal
        return formatter
    }()
}
