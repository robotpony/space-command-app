import AppKit
import Combine
import Observation
import SpaceCommandCore
import SwiftUI
#if LICENSING
import SpaceCommandLicence
#endif

/// The one switch for licensing. Version 1 is free with no limits (Bruce,
/// 2026-12-08; `docs/architecture.md` › Platform): while it's off, every
/// project is followed with no key, there's no demo, no Demo chip, no
/// Settings › Licence, no beta or alpha expiry and no expiry banner. The
/// code stays, so version 2 can turn it back on here. Debug builds take
/// `--licensing` to run with it on.
enum Licensing {
    static let on: Bool = {
        #if DEBUG
        return CommandLine.arguments.contains("--licensing")
        #else
        return false
        #endif
    }()
}

/// The build: whether it's a beta or an alpha, and the day it was made. A
/// release has its day stamped into `Info.plist` by `tools/release.sh`
/// (`SC_BETA`, `SC_BUILD_DATE`); a local build goes by its executable's day,
/// so each rebuild starts an alpha's 14 days again. Only a release is ever
/// a beta.
enum BuildInfo {
    static let isBeta: Bool = {
        #if DEBUG
        if debugBetaDays != nil { return true }
        #endif
        return Bundle.main.infoDictionary?["SCBeta"] as? String == "YES"
    }()

    /// Until licensing is on (no published key), a build that isn't a beta
    /// is an alpha: it runs 14 days, then asks for a newer one
    /// (`docs/design/licensing/proposal.md` › Alpha builds). The store build
    /// has no licensing, so it's never one.
    static let isAlpha: Bool = {
        guard Licensing.on, !isBeta else { return false }
        #if DEBUG
        if debugAlphaDays != nil { return true }
        // --test-keys stands for licensing being on: the demo, not an alpha,
        // and so does --demo.
        if CommandLine.arguments.contains("--test-keys") || CommandLine.arguments.contains("--demo") { return false }
        #endif
        #if LICENSING
        return LicenceKeys.published.isEmpty
        #else
        return false
        #endif
    }()

    /// The build's day, at its start in the Mac's time zone: the stamped
    /// day, or for a local build, the day its executable was built.
    static let builtOn: Date? = {
        let calendar = Calendar.current
        #if DEBUG
        if let days = debugBetaDays ?? debugAlphaDays {
            return calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: .now))
        }
        #endif
        if let stamp = Bundle.main.infoDictionary?["SCBuildDate"] as? String, !stamp.isEmpty {
            let format = DateFormatter()
            format.locale = Locale(identifier: "en_US_POSIX")
            format.dateFormat = "yyyy-MM-dd"
            return format.date(from: stamp)
        }
        let built = Bundle.main.executableURL.flatMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]) }
        return built?.contentModificationDate.map(calendar.startOfDay(for:))
    }()

    /// A beta runs for 90 days from its build day, through the 90th, and an
    /// alpha for 14. The banner warns a beta's last week, from day 83, and
    /// an alpha's last three days (question 40, the user, 2026-11-18).
    static let betaDays = 90
    static let alphaDays = 14
    static let betaWarningDays = 7
    static let alphaWarningDays = 3
    static var warningDays: Int { isBeta ? betaWarningDays : alphaWarningDays }

    /// The beta's or alpha's last day, or nil for a build that's neither.
    static var lastDay: Date? {
        guard isBeta || isAlpha, let builtOn else { return nil }
        return Calendar.current.date(byAdding: .day, value: isBeta ? betaDays : alphaDays, to: builtOn)
    }

    /// A test run (`--store`) keeps working past an alpha's end, unless
    /// `--alpha` asks for it.
    static let alphaExempt: Bool = {
        #if DEBUG
        return CommandLine.arguments.contains("--store") && debugAlphaDays == nil
        #else
        return false
        #endif
    }()

    #if DEBUG
    /// `--beta <days>`: runs as a beta built that many days ago.
    static let debugBetaDays: Int? = {
        let args = CommandLine.arguments
        return args.firstIndex(of: "--beta").flatMap { $0 + 1 < args.count ? Int(args[$0 + 1]) : nil }
    }()

    /// `--alpha <days>`: runs as an alpha built that many days ago (11
    /// warns, 15 has ended), test run or not.
    static let debugAlphaDays: Int? = {
        let args = CommandLine.arguments
        return args.firstIndex(of: "--alpha").flatMap { $0 + 1 < args.count ? Int(args[$0 + 1]) : nil }
    }()
    #endif
}

/// The licence, and what it lets the app do. A key's text lives in
/// `licence.txt` in Application Support, read at launch and checked offline
/// (`docs/design/licensing/proposal.md` › The library and the code); adding
/// or removing one changes every view watching at once, with no relaunch.
/// The store build has no keys, so there it only ever says `.full`.
@MainActor @Observable
final class LicenceStore {
    static let shared = LicenceStore()

    enum Access: Equatable {
        case full
        /// The beta's last few days: still writable, with a warning.
        case betaEnding(lastDay: Date)
        /// Past the beta's last day: read-only, offering the update.
        case betaEnded
        /// An alpha's last few days, and past its last day, as a beta's.
        case alphaEnding(lastDay: Date)
        case alphaEnded
    }

    /// Settings › Licence, from the banner's Add Key….
    @ObservationIgnored var showSettings: () -> Void = {}
    /// Sparkle's Check for Updates, from the banner.
    @ObservationIgnored var checkForUpdates: () -> Void = {}

    func access(on date: Date) -> Access {
        guard Licensing.on else { return .full }
        if BuildInfo.isAlpha {
            // A key, of any edition, lifts the alpha's end.
            #if LICENSING
            guard licence == nil else { return .full }
            #endif
            guard !BuildInfo.alphaExempt, let lastDay = BuildInfo.lastDay else { return .full }
            return switch Self.stage(of: date, lastDay: lastDay) {
            case .ended: .alphaEnded
            case .ending: .alphaEnding(lastDay: lastDay)
            case .running: .full
            }
        }
        // A beta ends on its own day, key or not; without a key that runs
        // it's the demo meanwhile (`followsOneProject`), never read-only.
        guard BuildInfo.isBeta else { return .full }
        guard let lastDay = BuildInfo.lastDay else { return .full }
        return switch Self.stage(of: date, lastDay: lastDay) {
        case .ended: .betaEnded
        case .ending: .betaEnding(lastDay: lastDay)
        case .running: .full
        }
    }

    private enum Stage { case running, ending, ended }

    /// Past the last day, within the warning's days of it, or neither.
    private static func stage(of date: Date, lastDay: Date) -> Stage {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: date)
        if day > lastDay { return .ended }
        if let warnFrom = calendar.date(byAdding: .day, value: -BuildInfo.warningDays, to: lastDay), day >= warnFrom {
            return .ending
        }
        return .running
    }

    /// What a refused write says, or nil while writes are allowed. Read at
    /// each write, so a beta that ends while the app runs stops writing then.
    var readOnlyReason: String? {
        switch access(on: .now) {
        case .betaEnded: "This beta has ended. Update to make changes."
        case .alphaEnded: "This alpha has ended. Update to make changes."
        case .full, .betaEnding, .alphaEnding: nil
        }
    }

    /// The demo: one followed project, until a key that runs today
    /// (`docs/design/licensing/proposal.md` › The demo, › Beta builds). A
    /// beta key that's past its year, or a beta key in a 2.0 build, is the
    /// demo again, as a removed licence is. Never in an alpha, which no key
    /// can follow all of, nor in the store build.
    func followsOneProject(on date: Date = .now) -> Bool {
        #if LICENSING
        guard Licensing.on, !BuildInfo.isAlpha else { return false }
        guard let licence else { return true }
        return !KeyTerm.runs(licence, on: date, major: KeyTerm.major(of: SpaceCommandCore.version))
        #else
        return false
        #endif
    }

    /// After a key is added or removed: the panel's lists follow at once.
    @ObservationIgnored var onChange: () -> Void = {}

    #if LICENSING
    private(set) var licence: Licence?
    /// The key field's text, which a `spacecommand://licence` link fills.
    var draft = ""
    /// A link's key, checked, waiting for Add Licence or Cancel: a link can
    /// come from anywhere, so it never adds a licence on its own.
    var offered: Licence?

    private let reader: LicenceReader
    private let file: URL
    /// `--licence <key>`: used for the run, never saved.
    private let saves: Bool

    init() {
        var reader = LicenceKeys.reader
        var file = URL.applicationSupportDirectory.appending(path: "Space Command/licence.txt")
        var given: String?
        #if DEBUG
        let args = CommandLine.arguments
        // The library's test key pair, the one its vectors are signed with,
        // in place of the published keys, so keys can be tried before
        // `sc-licence keygen` and without the real private key.
        if args.contains("--test-keys") {
            reader = LicenceReader(publicKeys: [1: Data(base64Encoded: "6kpsY+KcUgq+9VB7Ey7F+ZVHdq6+vnuSQh7qaRRG0iw=")!],
                                   revoked: LicenceKeys.revoked)
        }
        // A test run keeps its licence beside its index.
        if args.contains("--store") {
            file = Library.storeURL.deletingPathExtension().appendingPathExtension("licence.txt")
        }
        given = args.firstIndex(of: "--licence").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
        // --demo: the demo for the run, whatever key is saved; nothing saved.
        let demo = args.contains("--demo") && given == nil
        #endif
        self.reader = reader
        self.file = file
        var saves = given == nil
        var text = given ?? (try? String(contentsOf: file, encoding: .utf8))
        #if DEBUG
        if demo {
            saves = false
            text = nil
        }
        #endif
        self.saves = saves
        // A key that no longer checks out (revoked by this release, say)
        // is left in the file, so a later release that takes it can.
        licence = text.flatMap { try? reader.read($0).get() }
    }

    /// Why the field's key can't be added, said under it, or nil when it can
    /// (or the field is empty).
    func problem(with text: String) -> String? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        switch reader.read(text) {
        case .success(let licence):
            // Any key that runs today follows every project, in a beta too
            // (question 39); a beta key past its year, or in a 2.0 build, doesn't.
            guard !KeyTerm.runs(licence, on: .now, major: KeyTerm.major(of: SpaceCommandCore.version)) else { return nil }
            return KeyTerm.lastDay(of: licence).map { "That beta key ended on \(LicenceSettings.date($0, utc: true)). Get a new one from the beta page." }
                ?? "Beta keys run until Space Command 2.0, so this one doesn't work here."
        case .failure(.notFound): return "There's no Space Command key in that. It starts with SPACECOMMAND-1-."
        case .failure(.otherProduct): return "That's a key for another app."
        case .failure(.changed):
            return "That key has changed since it was made, so it can't be checked. Copy it again from your email."
        case .failure(.newerFormat): return "That key is for a newer Space Command. Update, then add it again."
        case .failure(.revoked): return "That key was refunded or shared, so it no longer works."
        }
    }

    /// The field's key, when it can be added.
    func addable(_ text: String) -> Licence? {
        guard problem(with: text) == nil, let licence = try? reader.read(text).get() else { return nil }
        return licence
    }

    /// Saves the key and unlocks at once. False when the file couldn't be written.
    @discardableResult
    func add(_ licence: Licence) -> Bool {
        if saves {
            do {
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data((licence.text + "\n").utf8).write(to: file, options: .atomic)
            } catch {
                NSLog("Couldn't save the licence: \(error.localizedDescription)")
                return false
            }
        }
        self.licence = licence
        offered = nil
        draft = ""
        onChange()
        return true
    }

    /// Takes the key off this Mac. Nothing else is touched.
    func remove() {
        if saves { try? FileManager.default.removeItem(at: file) }
        licence = nil
        onChange()
    }

    /// `spacecommand://licence?key=…`: fills the field, and offers the key
    /// when it can be added. False for any other URL.
    func open(_ url: URL) -> Bool {
        guard Licensing.on, url.scheme?.lowercased() == "spacecommand", url.host()?.lowercased() == "licence" else { return false }
        // The whole link, as pasted: the reader finds the key in it.
        draft = url.absoluteString.removingPercentEncoding ?? url.absoluteString
        offered = addable(draft)
        return true
    }

    /// "Personal", "Team of 10", "Beta" or "Complimentary".
    static func edition(_ licence: Licence) -> String {
        switch licence.edition {
        case .personal: "Personal"
        case .team: "Team of \(licence.seats)"
        case .beta: "Beta"
        case .comp: "Complimentary"
        }
    }
    #endif
}

// MARK: The beta banner

/// One line under the focus card, in a beta's or alpha's last days, or
/// after it ends (`docs/design/licensing/proposal.md` › Beta builds).
/// Nothing in a build that's neither.
struct BetaBanner: View {
    private let store = LicenceStore.shared
    /// Hourly, so a beta that ends while the panel is open says so.
    @State private var now = Date.now
    private let hourly = Timer.publish(every: 3600, on: .main, in: .common).autoconnect()

    /// True when the banner has something to say: the demo's card gives
    /// way to it in a beta's last week (proposal §12).
    static func shows(on date: Date = .now) -> Bool {
        (BuildInfo.isBeta || BuildInfo.isAlpha) && LicenceStore.shared.access(on: date) != .full
    }

    var body: some View {
        if BuildInfo.isBeta || BuildInfo.isAlpha {
            Group {
                switch store.access(on: now) {
                case .full:
                    EmptyView()
                case .betaEnding(let lastDay):
                    line("This beta ends \(Self.day(lastDay, from: now)). Update to keep going.",
                         action: "Check for Updates", ended: false, store.checkForUpdates)
                case .betaEnded:
                    line("This beta has ended. Update to make changes.",
                         action: "Check for Updates", ended: true, store.checkForUpdates)
                case .alphaEnding(let lastDay):
                    line("This alpha ends \(Self.day(lastDay, from: now)). Update to keep going.",
                         action: "Check for Updates", ended: false, store.checkForUpdates)
                case .alphaEnded:
                    line("This alpha has ended. Everything still shows; update to make changes.",
                         action: "Check for Updates", ended: true, store.checkForUpdates)
                }
            }
            .onReceive(hourly) { now = $0 }
        }
    }

    private func line(_ text: String, action: String, ended: Bool, _ perform: @escaping () -> Void) -> some View {
        let tint = ended ? Palette.terracotta : Palette.amber
        return HStack(spacing: 10) {
            Text(text)
                .font(Typeface.prose())
                .foregroundStyle(Palette.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action, action: perform)
                .buttonStyle(.plain)
                .font(Typeface.control(.semibold))
                .foregroundStyle(Palette.sage)
                .frame(minHeight: 24)
                .contentShape(.rect)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(Palette.surface)
                RoundedRectangle(cornerRadius: 10).fill(tint.opacity(ended ? 0.12 : 0.14))
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(tint.opacity(0.35)))
    }

    /// "today", "tomorrow", the weekday, or "next" and the weekday a week
    /// off: a beta warns seven days ahead, when the weekday is today's.
    static func day(_ day: Date, from now: Date) -> String {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: day)).day ?? 0
        switch days {
        case ...0: return "today"
        case 1: return "tomorrow"
        case 2...6: return day.formatted(.dateTime.weekday(.wide))
        default: return "next " + day.formatted(.dateTime.weekday(.wide))
        }
    }
}
