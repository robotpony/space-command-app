import Foundation

/// How long a key follows every project (`docs/design/licensing/proposal.md`
/// › Beta builds, questions 37–38, the user, 2026-11-18). A beta key runs a
/// year from its own issue day or until 2.0, whichever comes first: every
/// 1.x build takes it through its last day, then goes back to the demo, and
/// a 2.0 build takes none. Any other key never ends here; section 8 leaves
/// what 2.0 takes to 2.0.
public enum KeyTerm {
    public static let betaKeyDays = 365

    /// A beta key's last day, as the UTC day its issue day is; nil for any
    /// other key.
    public static func lastDay(of licence: Licence) -> Date? {
        guard licence.edition == .beta else { return nil }
        let utc = Calendar.utc
        return utc.date(byAdding: .day, value: betaKeyDays, to: utc.startOfDay(for: licence.issued))
    }

    /// Whether the key follows every project on `date`, in a build whose
    /// major version is `major`. Its last day counts in full, whatever the
    /// Mac's time zone: the day on the Mac's calendar is set against the
    /// key's UTC day.
    public static func runs(_ licence: Licence, on date: Date, major: Int, calendar: Calendar = .current) -> Bool {
        guard licence.edition == .beta else { return true }
        guard major < 2, let lastDay = lastDay(of: licence) else { return false }
        let last = Calendar.utc.dateComponents([.year, .month, .day], from: lastDay)
        let today = calendar.dateComponents([.year, .month, .day], from: date)
        let key: (DateComponents) -> [Int] = { [$0.year ?? 0, $0.month ?? 0, $0.day ?? 0] }
        return key(today).lexicographicallyPrecedes(key(last)) || key(today) == key(last)
    }

    /// The major version in "0.168.6".
    public static func major(of version: String) -> Int {
        Int(version.split(separator: ".").first ?? "") ?? 0
    }
}

extension Calendar {
    static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
}
