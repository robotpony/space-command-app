import AppKit
import ServiceManagement
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The app's own settings, kept in `UserDefaults`. What's meaningful lives
/// in files as tags; these only change how the app reads and shows them
/// (ARCHITECTURE.md, hybrid state).
@MainActor @Observable
final class Preferences {
    static let shared = Preferences()

    enum Appearance: String, CaseIterable {
        case system, light, dark

        var title: String {
            switch self {
            case .system: "System"
            case .light: "Light"
            case .dark: "Dark"
            }
        }
    }

    var appearance: Appearance {
        didSet {
            defaults.set(appearance.rawValue, forKey: Key.appearance)
            applyAppearance()
        }
    }

    var dateStyle: FriendlyDate.Style {
        didSet { defaults.set(dateStyle.rawValue, forKey: Key.dateStyle) }
    }

    /// Days either side of now that read as relative; nil is always absolute.
    var relativeWithin: Int? {
        didSet { defaults.set(relativeWithin ?? 0, forKey: Key.relativeWithin) }
    }

    var staleDays: Int {
        didSet { defaults.set(staleDays, forKey: Key.staleDays); indexSettingsChanged() }
    }

    var driftDays: Int {
        didSet { defaults.set(driftDays, forKey: Key.driftDays); indexSettingsChanged() }
    }

    var globalIgnores: [String] {
        didSet { defaults.set(globalIgnores, forKey: Key.globalIgnores); indexSettingsChanged() }
    }

    var honourGitignore: Bool {
        didSet { defaults.set(honourGitignore, forKey: Key.honourGitignore); indexSettingsChanged() }
    }

    /// Mirrors the login item's state, which System Settings can change too.
    private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled

    /// Told when anything the index reads changes.
    var onIndexSettingsChange: ((IndexSettings) -> Void)?

    var friendlyDate: FriendlyDate { FriendlyDate(style: dateStyle, relativeWithin: relativeWithin) }

    var indexSettings: IndexSettings {
        IndexSettings(globalIgnores: globalIgnores, honourGitignore: honourGitignore,
                      staleDays: staleDays, driftDays: driftDays)
    }

    private let defaults = UserDefaults.standard

    private enum Key {
        static let appearance = "appearance"
        static let dateStyle = "dateStyle"
        static let relativeWithin = "relativeWithin"
        static let staleDays = "staleDays"
        static let driftDays = "driftDays"
        static let globalIgnores = "globalIgnores"
        static let honourGitignore = "honourGitignore"
    }

    private init() {
        let defaults = UserDefaults.standard
        appearance = defaults.string(forKey: Key.appearance).flatMap(Appearance.init(rawValue:)) ?? .system
        dateStyle = defaults.string(forKey: Key.dateStyle).flatMap(FriendlyDate.Style.init(rawValue:)) ?? .ordinal
        let within = defaults.object(forKey: Key.relativeWithin) as? Int ?? 30
        relativeWithin = within > 0 ? within : nil
        staleDays = defaults.object(forKey: Key.staleDays) as? Int ?? Health.defaultStaleDays
        driftDays = defaults.object(forKey: Key.driftDays) as? Int ?? Health.defaultDriftDays
        globalIgnores = defaults.stringArray(forKey: Key.globalIgnores) ?? IgnoreRules.defaultGlobal
        honourGitignore = defaults.object(forKey: Key.honourGitignore) as? Bool ?? true
    }

    func applyAppearance() {
        switch appearance {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    /// Registers or removes the login item. A refusal (an unsigned build,
    /// or one the user turned off in System Settings) leaves the switch
    /// showing what's true.
    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Launch at login: \(error)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func indexSettingsChanged() {
        onIndexSettingsChange?(indexSettings)
    }
}

/// Hands the panel and the tray the date format from Settings.
struct WithPreferences<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content.environment(\.friendlyDate, Preferences.shared.friendlyDate)
    }
}
