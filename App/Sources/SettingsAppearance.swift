import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import ServiceManagement
import SwiftUI

// MARK: Appearance

/// How the app looks: the theme, the menu bar and Dock (the icon, the #p0
/// dot, and Show in Dock, which the icon's Hidden depends on), then dates
/// (docs/design/settings.md, Settings regroup, B, and The review).
struct AppearanceSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Appearance", group: "Theme", also: "light dark system theme"),
        SettingsEntry("Menu bar icon", group: "Menu bar and Dock", also: "monochrome colour color hidden"),
        SettingsEntry("Show a dot in the menu bar for #p0 tasks", group: "Menu bar and Dock", also: "p0 badge"),
        SettingsEntry("Show in Dock and app switcher", group: "Menu bar and Dock", also: "dock cmd-tab"),
        SettingsEntry("Format", group: "Dates", also: "date format relative dates ago yesterday"),
    ]
    @Bindable private var prefs = Preferences.shared

    /// Sep 4th, 2026: the date the design log uses for its examples.
    private static let example = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 9, day: 4))!

    /// A Format choice: a date format, relative within 30 days or never.
    private struct DateChoice: Hashable {
        var style: FriendlyDate.Style
        var relative: Bool
    }

    /// "Sep 4th, 2026 · relative within 30 days", or "Sep 4, 2026 (System)".
    static func label(_ style: FriendlyDate.Style, relative: Bool) -> String {
        let date = FriendlyDate(style: style, relativeWithin: nil).string(for: example)
        return (style == .system ? "\(date) (System)" : date)
            + (relative ? " · relative within \(Preferences.relativeSpan) days" : "")
    }

    var body: some View {
        Form {
            PaneCard(tab: .appearance)
            Section(settings: "Theme", explain: "Light, dark, or as your Mac is set.") {
                Picker("Appearance", selection: $prefs.appearance) {
                    ForEach(Preferences.Appearance.allCases, id: \.self) { Text($0.title) }
                }
            }
            Section(settings: "Menu bar and Dock", explain: "Where Space Command shows outside the panel.") {
                // Hidden only with another way to the panel (the Dock, ⌘-Tab or a hotkey).
                Picker(selection: $prefs.menuBarIcon) {
                    ForEach(Preferences.MenuBarIcon.allCases, id: \.self) { icon in
                        if icon != .hidden || prefs.hasOtherWayIn || prefs.menuBarIcon == .hidden {
                            Text(icon.title)
                        }
                    }
                } label: {
                    Text("Menu bar icon")
                    Text(prefs.iconCameBack
                         ? "It's back in the menu bar: Hidden needs Show in Dock and app switcher, or a keyboard shortcut."
                         : prefs.hasOtherWayIn
                         ? "Colour draws the ␣ in Sage. Hidden leaves the Dock, ⌘-Tab or your keyboard shortcut to bring the panel."
                         : "Colour draws the ␣ in Sage. Hidden is offered with Show in Dock and app switcher, or a keyboard shortcut.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Toggle(isOn: $prefs.menuBarDot) {
                    Text("Show a dot in the menu bar for #p0 tasks")
                    Text("Also badges the Dock icon.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Toggle(isOn: $prefs.showInDock) {
                    Text("Show in Dock and app switcher")
                    Text("Off, Space Command lives in the menu bar only.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            Section(settings: "Dates", explain: "How dates read in lists and cards.") {
                // Each format with the relative span or without, in one
                // choice (question 146): a group per format.
                Picker("Format", selection: Binding(
                    get: { DateChoice(style: prefs.dateStyle, relative: prefs.relativeWithin != nil) },
                    set: { prefs.dateStyle = $0.style; prefs.relativeWithin = $0.relative ? Preferences.relativeSpan : nil })) {
                    ForEach(Array(FriendlyDate.Style.allCases.enumerated()), id: \.element) { index, style in
                        if index > 0 { Divider() }
                        ForEach([true, false], id: \.self) { relative in
                            Text(Self.label(style, relative: relative)).tag(DateChoice(style: style, relative: relative))
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .fillsPane()
    }
}
