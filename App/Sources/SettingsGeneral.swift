import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import ServiceManagement
import SwiftUI

// MARK: General

struct GeneralSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Launch at login", group: "Startup", also: "startup open at login"),
        SettingsEntry("Show or hide the panel", group: "Panel", also: "hotkey shortcut keyboard"),
        SettingsEntry("Dock to screen edges", group: "Panel", also: "dock docking snap edge sidebar"),
        SettingsEntry("Keep panel in front", group: "Panel", also: "floating float docked cover covered never always"),
        SettingsEntry("Reopen where you left it", group: "Panel", also: "restore launch relaunch position frame remember"),
        SettingsEntry("Quiet", group: "Projects", also: "quiet mode hotkey shortcut stale fold dot"),
        SettingsEntry("Draft in progress", group: "Projects", also: "today post blog writing"),
        SettingsEntry("Latest copy", group: "Projects", also: "today clipboard"),
        SettingsEntry("Suggest folders that look like projects", group: "Projects", also: "suggestions plan chapters"),
        SettingsEntry("Stale after", group: "Projects", also: "inactive activity days"),
    ]
    static var updatesSearch: [SettingsEntry] { UpdatesSection.search }
    let updates: Updates
    @Bindable private var prefs = Preferences.shared

    /// How the app runs (docs/design/settings.md, Settings regroup, B): the
    /// panel with its hotkey, Quiet with its own beside its switch, and
    /// Stale after. Squash went to Tasks and Clipboard, the docs threshold
    /// to Advanced, and Updates is here at the end. How things look
    /// is on Appearance.
    var body: some View {
        Form {
            PaneCard(tab: .general)
            Section(settings: "Startup", explain: "What happens when you log in.") {
                Toggle("Launch at login", isOn: Binding(get: { prefs.launchAtLogin }, set: { prefs.setLaunchAtLogin($0) }))
                if prefs.launchAtLoginNeedsApproval {
                    LabeledContent {
                        Button("Open Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                    } label: {
                        Text("Waiting for you to allow it in System Settings › General › Login Items.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .onAppear { prefs.refreshLaunchAtLogin() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                prefs.refreshLaunchAtLogin()
            }
            Section(settings: "Panel", explain: "How you open the panel, where it sits, and what it stays in front of.") {
                LabeledContent {
                    ShortcutRecorder(action: .panel)
                } label: {
                    Text("Show or hide the panel")
                }
                Toggle(isOn: $prefs.dockToEdges) {
                    Text("Dock to screen edges")
                    Text("Drop the panel near an edge to dock it at full height.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Picker(selection: $prefs.keepInFront) {
                    ForEach(KeepInFront.allCases, id: \.self) { Text($0.title) }
                } label: {
                    Text("Keep panel in front")
                    Text("Over other apps' windows.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Toggle(isOn: $prefs.reopenWhereLeft) {
                    Text("Reopen where you left it")
                }
            }
            Section(settings: "Projects", explain: "What Today's Projects board shows, and when a project goes quiet.") {
                LabeledContent {
                    HStack(spacing: 10) {
                        ShortcutRecorder(action: .quietMode)
                        Toggle("Quiet", isOn: $prefs.quietMode)
                            .labelsHidden()
                            .toggleStyle(SettingsSwitch())
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("Quiet")
                        InfoButton("Folds projects with no activity past Stale after into Quiet on Today's Projects, and hides the #p0 dot, Today's draft and copy lines, and the Clipboard's question dots. A project with a focus or a #p0 stays out.")
                    }
                    Text("Folds inactive projects, and hides the extras.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                // Today's two lines under the focus card, which Quiet hides
                // (question 145; on Tasks › Today before).
                Toggle(isOn: $prefs.draftInToday) {
                    Text("Draft in progress")
                    Text("Your last-changed draft, on Today.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Toggle(isOn: $prefs.latestCopyInToday) {
                    Text("Latest copy")
                    Text("Your newest copy, on Today.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Toggle(isOn: $prefs.suggestProjects) {
                    Text("Suggest folders that look like projects")
                    Text("Offered on Today. Nothing is added without your say.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Picker("Stale after", selection: $prefs.staleDays) {
                    ForEach(Self.dayChoices(prefs.staleDays), id: \.self) { Text("\($0) days without activity") }
                }
            }
            UpdatesSection(updates: updates)
        }
        .formStyle(.grouped)
        .fillsPane()
    }

    /// The presets, plus the current value if it was set some other way.
    static func dayChoices(_ current: Int) -> [Int] {
        Array(Set([14, 30, 60, 90, current])).sorted()
    }

}

/// Updates: automatic checks, the version and Check Now, in General.
struct UpdatesSection: View {
    static let search: [SettingsEntry] = [
        SettingsEntry("Check for updates automatically", group: "Updates", also: "sparkle version check now"),
    ]
    let updates: Updates

    var body: some View {
        if updates.isAvailable {
            Section(settings: "Updates", explain: "New versions of Space Command, from space-command.ca.") {
                Toggle("Check for updates automatically", isOn: Binding(get: { updates.automaticallyChecks },
                                                                       set: { updates.automaticallyChecks = $0 }))
                LabeledContent {
                    Button("Check Now") { updates.checkNow() }
                } label: {
                    Text(Self.version)
                }
            }
        }
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        return "Version \(info?["CFBundleShortVersionString"] as? String ?? "?")\(AboutView.debugTag) (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }
}
