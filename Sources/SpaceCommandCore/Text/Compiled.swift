import Foundation

/// Regexes and date formatters made once and kept, by what they were made
/// from: building one per call cost more than the work (CR-30). Both are
/// safe to use from any thread once made; the lock guards the tables.
enum Compiled {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var regexes: [String: NSRegularExpression] = [:]
    nonisolated(unsafe) private static var formatters: [String: DateFormatter] = [:]

    /// `pattern` compiled, or nil when it isn't a valid pattern.
    static func regex(_ pattern: String, options: NSRegularExpression.Options = []) -> NSRegularExpression? {
        let key = "\(options.rawValue)\u{0}\(pattern)"
        lock.lock(); defer { lock.unlock() }
        if let found = regexes[key] { return found }
        guard let made = try? NSRegularExpression(pattern: pattern, options: options) else { return nil }
        regexes[key] = made
        return made
    }

    /// A formatter for a fixed format or a localized template.
    static func formatter(_ format: String, fixed: Bool, calendar: Calendar, locale: Locale) -> DateFormatter {
        let key = [format, fixed ? "f" : "t", locale.identifier, "\(calendar.identifier)",
                   calendar.timeZone.identifier, "\(calendar.firstWeekday)"].joined(separator: "\u{0}")
        lock.lock(); defer { lock.unlock() }
        if let found = formatters[key] { return found }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        if fixed {
            formatter.dateFormat = format
        } else {
            formatter.setLocalizedDateFormatFromTemplate(format)
        }
        formatters[key] = formatter
        return formatter
    }
}
