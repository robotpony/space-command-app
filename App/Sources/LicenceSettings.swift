#if LICENSING
import AppKit
import SpaceCommandLicence
import SwiftUI

/// Settings › Licence, the last tab (`docs/design/licensing/proposal.md` ›
/// Settings › Licence, mock `docs/design/mocks/licence.html`): who it's
/// licensed to, or a beta's key and its last day, or the field to paste a
/// key into. A link's key waits here for Add Licence.
struct LicenceSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Licence key", also: "license key beta purchase"),
    ] + UpdatesSection.search
    let updates: Updates
    @Bindable private var store = LicenceStore.shared
    @State private var confirmingRemove = false
    @State private var saveFailed = false

    var body: some View {
        Form {
            PaneCard(tab: .licence)
            if let offered = store.offered {
                confirmation(offered)
            } else if let licence = store.licence, !store.followsOneProject() || BuildInfo.isAlpha {
                // A beta key in an alpha shows as it would in a beta.
                if licence.edition == .beta { beta(licence) } else { licensed(licence) }
            } else {
                if BuildInfo.isAlpha {
                    state("Alpha", note: BuildInfo.lastDay.map {
                        "An early build, for testing. It runs until \(Self.date($0)), then asks for an update."
                    } ?? "An early build, for testing.", action: "What's New…", opening: Self.changelog)
                } else if BuildInfo.isBeta {
                    // Until selling starts, a beta's way out of the demo is a free beta key (proposal §12).
                    state("Demo", note: endedKey ?? "Follows one project. A beta key follows all of them.",
                          build: buildLine, action: "Get a Beta Key…", opening: Self.betaSignup)
                } else {
                    state("Demo", note: endedKey ?? "Follows one project. A licence follows all of them.",
                          action: "Buy…", opening: Self.buy)
                }
                keyField
            }
            UpdatesSection(updates: updates)
        }
        .confirmationDialog("Remove this licence?", isPresented: $confirmingRemove) {
            Button("Remove Licence", role: .destructive) { store.remove() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The key is taken off this Mac. Your folders and files aren't touched.")
        }
        .formStyle(.grouped)
        .fillsPane()
    }

    static let changelog = URL(string: "https://space-command.ca/changelog/")!
    static let buy = DemoLinks.buy
    static let betaSignup = DemoLinks.betaSignup

    /// "Your beta key ended on <date>.", for a beta key past its year, kept
    /// so a new one can replace it.
    private var endedKey: String? {
        guard let licence = store.licence, let lastDay = KeyTerm.lastDay(of: licence) else { return nil }
        return "Your beta key ended on \(Self.date(lastDay, utc: true)). Get a new one to follow every project again."
    }

    /// A beta build's own end, whatever its key: "This build runs until <date>".
    private var buildLine: String? {
        guard BuildInfo.isBeta, let lastDay = BuildInfo.lastDay else { return nil }
        return Calendar.current.startOfDay(for: .now) > lastDay
            ? "This build ended on \(Self.date(lastDay)). Update to make changes."
            : "This build runs until \(Self.date(lastDay))"
    }
    static let findMyKey = URL(string: "https://space-command.ca/find-my-key.html")!

    /// The app's state without a key: a title, a Dim note, and a button at
    /// the trailing edge, as the mock's Demo row (`mocks/licence.html`).
    private func state(_ title: String, note: String, build: String? = nil, action: String, opening url: URL) -> some View {
        Section(settings: "Licence", explain: "Who this copy of Space Command is licensed to.") {
            LabeledContent {
                Button(action) { NSWorkspace.shared.open(url) }
                    .help("Open \(url.host() ?? url.absoluteString)")
            } label: {
                Text(title)
                Text(note).font(SettingsType.note).foregroundStyle(.secondary)
                if let build { Text(build).font(SettingsType.note).foregroundStyle(.secondary) }
            }
        }
    }

    /// "Add the licence for Ada Lovelace?", from a link.
    private func confirmation(_ offered: Licence) -> some View {
        Section(settings: "Licence", explain: "Who this copy of Space Command is licensed to.") {
            LabeledContent {
                HStack {
                    Button("Cancel") {
                        store.offered = nil
                        store.draft = ""
                    }
                    Button("Add Licence") { add(offered) }
                        .help("Add this licence to this Mac (Return)")
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
            } label: {
                Text("Add the licence for \(offered.name)?")
                Text("\(LicenceStore.edition(offered)) · \(offered.email)").font(SettingsType.note).foregroundStyle(.secondary)
            }
        }
    }

    private func licensed(_ licence: Licence) -> some View {
        Group {
            Section(settings: "Licence", explain: "Who this copy of Space Command is licensed to.") {
                LabeledContent {
                    EmptyView()
                } label: {
                    Text("Licensed to \(licence.name)")
                    Text("\(LicenceStore.edition(licence)) · \(licence.email) · \(Self.date(licence.issued, utc: true))").font(SettingsType.note).foregroundStyle(.secondary)
                    if let buildLine { Text(buildLine).font(SettingsType.note).foregroundStyle(.secondary) }
                }
                LabeledContent("Licence key") {
                    Button("Copy Key") { copy(licence) }
                }
            }
            Section(settings: "Remove", explain: "Taking the licence off this Mac.") {
                LabeledContent {
                    Button("Remove Licence…") { confirmingRemove = true }
                } label: {
                    Text("Remove licence")
                }
            }
        }
    }

    private func beta(_ licence: Licence) -> some View {
        Section(settings: "Beta", explain: "The beta key this copy runs on.") {
            LabeledContent {
                EmptyView()
            } label: {
                Text("Beta key · \(licence.name)")
                if let keyDay = KeyTerm.lastDay(of: licence) {
                    Text("Your beta key runs until \(Self.date(keyDay, utc: true))").font(SettingsType.note).foregroundStyle(.secondary)
                }
                if let buildLine { Text(buildLine).font(SettingsType.note).foregroundStyle(.secondary) }
            }
        }
    }

    /// Paste a key, a link or the whole email. Add Licence wakes only for a
    /// key that can be added, so a problem is said once, under the field.
    private var keyField: some View {
        let problem = saveFailed ? "Couldn't save the key. Try again." : store.problem(with: store.draft)
        let addable = store.addable(store.draft)
        return Section(settings: "Licence key", explain: "Your key, to copy and keep somewhere safe.") {
            TextField("Licence key", text: $store.draft,
                      prompt: Text(BuildInfo.isBeta ? "Paste your beta key or licence key, or the whole email"
                                                    : "Paste your licence key, or the whole email"),
                      axis: .vertical)
                .labelsHidden()
                .font(.system(size: 11, design: .monospaced))
                .lineLimit(3...6)
                .onChange(of: store.draft) { saveFailed = false }
            HStack {
                if let problem {
                    Text(problem)
                        .font(SettingsType.note)
                        .foregroundStyle(.red)
                } else if let addable {
                    Text("\(LicenceStore.edition(addable)) · \(addable.name)")
                        .font(SettingsType.note)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                // In the demo, a lost key is a click away (Find My Key on the buy page).
                if !BuildInfo.isBeta, !BuildInfo.isAlpha {
                    Button("Find My Key…") { NSWorkspace.shared.open(Self.findMyKey) }
                        .help("Find your key on space-command.ca")
                }
                Button(BuildInfo.isBeta ? "Add Key" : "Add Licence") { addable.map(add) }
                    .help("Add the key above (Return)")
                    .disabled(addable == nil)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func add(_ licence: Licence) {
        saveFailed = !store.add(licence)
    }

    private func copy(_ licence: Licence) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(licence.text, forType: .string)
    }

    /// A key's issue day is a UTC day, so it's shown as one, never the day before.
    static func date(_ date: Date, utc: Bool = false) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, timeZone: utc ? .gmt : .current))
    }
}

/// About's line under the version: who it's licensed to, a beta's key,
/// "Alpha", or the demo's line, a Sage link to Settings › Licence, in a
/// beta build too.
struct AboutLicenceLine: View {
    private let store = LicenceStore.shared

    var body: some View {
        if let licence = store.licence, !store.followsOneProject() || BuildInfo.isAlpha {
            Text(licence.edition == .beta ? "Beta key · \(licence.name)" : "Licensed to \(licence.name)")
                .font(Typeface.ui(12))
                .foregroundStyle(Palette.dim)
        } else if BuildInfo.isAlpha {
            Text("Alpha")
                .font(Typeface.ui(12))
                .foregroundStyle(Palette.dim)
        } else {
            Button("Demo · follows one project") { store.showSettings() }
                .help("Open Settings › Licence")
                .buttonStyle(.plain)
                .font(Typeface.ui(12))
                .foregroundStyle(Palette.sage)
        }
    }
}
#endif
