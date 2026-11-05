import Foundation

/// Something the app noticed about a project's health. Each one is shown as
/// a short phrase that expands to its evidence; none of them is an error.
public enum HealthSignal: Hashable, Sendable, Codable {
    /// Last activity (commit or file change). `stale` past the threshold.
    case recency(lastActivity: Date, stale: Bool)
    /// A doc's `reviewed:` or `updated:` date is older than the project's
    /// activity by more than the threshold.
    case docDrift(doc: String, reviewed: Date, lastActivity: Date)
    /// Conventional setup files that aren't there (README, LICENSE, ...).
    case missingSetup(files: [String])

    /// How the signal reads at rest.
    public enum Tone: Sendable {
        /// Moss: all good.
        case healthy
        /// Amber: worth a look.
        case attention
        /// Sage: a suggestion.
        case suggestion
    }

    public var tone: Tone {
        switch self {
        case .recency(_, let stale): stale ? .attention : .healthy
        case .docDrift: .attention
        case .missingSetup: .suggestion
        }
    }
}

/// Pure checks, given what the index has already read.
public enum Health {
    /// Days without a commit or file change before a project reads as stale
    /// (Settings › General).
    public static let defaultStaleDays = 30

    public static func recency(lastActivity: Date, now: Date = Date(),
                               thresholdDays: Int = defaultStaleDays) -> HealthSignal {
        .recency(lastActivity: lastActivity,
                 stale: now.timeIntervalSince(lastActivity) > Double(thresholdDays) * 86_400)
    }

    /// Days of activity a doc may lag before it's flagged: fixed, not a
    /// setting, and not tied to Stale after (question 138).
    public static let defaultDriftDays = 30

    public static func docDrift(doc: String, reviewed: Date, lastActivity: Date,
                                thresholdDays: Int = defaultDriftDays) -> HealthSignal? {
        let lag = lastActivity.timeIntervalSince(reviewed)
        return lag > Double(thresholdDays) * 86_400
            ? .docDrift(doc: doc, reviewed: reviewed, lastActivity: lastActivity)
            : nil
    }

    /// The setup files a project is expected to have, matched by file name
    /// ignoring case and extension (`README.md`, `readme.txt` and `README`
    /// all count as a README).
    public static let conventionalFiles = ["README", "LICENSE", "CHANGELOG", "CLAUDE"]

    public static func missingSetup(fileNames: [String]) -> HealthSignal? {
        let present = Set(fileNames.map { name -> String in
            let base = name.split(separator: ".").first.map(String.init) ?? name
            return base.uppercased()
        })
        let missing = conventionalFiles.filter { !present.contains($0) }
        return missing.isEmpty ? nil : .missingSetup(files: missing)
    }
}
