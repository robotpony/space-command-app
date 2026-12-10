import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import ServiceManagement
import SwiftUI

// MARK: Advanced

/// What you set once.
/// What you put away, each with a way back: suggestions answered Not Now,
/// hidden health checks and ignored setup files, and unlinked tags.
struct HiddenSection: View {
    let library: Library

    var body: some View {
        let hidden = library.snapshot?.hidden ?? HiddenItems()
        Section {
            Group {
                if hidden.isEmpty {
                    Text("Nothing hidden.").foregroundStyle(.secondary)
                } else {
                    CappedList(maxHeight: 220) { entries(hidden) }
                }
            }
            .modifier(SurfaceRows())
        } header: {
            GroupHeading(title: "Hidden", explain: "Suggestions, health checks and tag links you put away, and sites kept inside their project.")
        }
    }

    @ViewBuilder private func entries(_ hidden: HiddenItems) -> some View {
            ForEach(hidden.suggestions, id: \.folder) { suggestion in
                entry(library.snapshot.map { ProjectSuggestionCard.name(suggestion.folder, in: $0) } ?? suggestion.folder.path,
                      "Treat as project?", "Show Again") { library.dismissSuggestion(suggestion.folder, false) }
            }
            ForEach(hidden.fixtureSites, id: \.self) { site in
                entry(siteName(site), "A test site, not a project", "Treat as Project") { library.promote(site) }
            }
            ForEach(hidden.blogSuggestions, id: \.folder) { suggestion in
                entry(suggestion.folder.path.isEmpty ? BlogSuggestionCard.name(suggestion.folder, in: library.snapshot) : suggestion.folder.path,
                      "Looks like a blog", "Show Again") { library.dismissBlogSuggestion(suggestion.folder, false) }
            }
            ForEach(hidden.testFolders, id: \.self) { project in
                entry(name(project), "Ignore test folders?", "Ask Again") { library.showTestFolders(project) }
            }
            ForEach(hidden.healthChecks.map { (id: "\($0.project.root)/\($0.project.path)|\($0.check)", project: $0.project, check: $0.check) },
                    id: \.id) { hidden in
                entry(name(hidden.project), Self.check(hidden.check), "Show Again") {
                    library.showHealthCheck(hidden.check, for: hidden.project)
                }
            }
            ForEach(hidden.tagChoices, id: \.self) { tag in
                entry("#" + tag, "Which project it means", "Ask Again") { library.showTagChoice(tag) }
            }
            ForEach(hidden.unlinkedTags, id: \.self) { tag in
                entry("#" + tag, "Unlinked from its project", "Link Again") { library.relinkTag(tag) }
            }
    }

    /// Laid out by hand: inside the list's scroll view, LabeledContent
    /// loses the form's trailing column.
    private func entry(_ title: String, _ detail: String, _ action: String, _ run: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(SettingsType.note).foregroundStyle(.secondary)
            }
            Spacer()
            Button(action, action: run)
                .help(action == "Ask Again" ? "Ask again which project it means" : "Link it to its project again")
        }
    }

    private func name(_ project: RootPath) -> String {
        library.snapshot?.project(project)?.project.name ?? (project.path as NSString).lastPathComponent
    }

    /// A fixture site by its path from its project, as Posts names it.
    private func siteName(_ site: RootPath) -> String {
        library.snapshot?.sites.first { $0.ref == site }?.name ?? site.path
    }

    /// "Docs may be out of date", or "No LICENSE" for one file.
    static func check(_ key: String) -> String {
        if key.hasPrefix("missingSetup:") {
            return "No " + HealthFlag.display(setupFile: String(key.dropFirst("missingSetup:".count)))
        }
        return switch ProjectHealth.Check(rawValue: key) {
        case .recency: "Activity"
        case .docDrift: "Docs may be out of date"
        case .missingSetup: "Missing setup files"
        case nil: key
        }
    }
}

struct AdvancedSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Ignored in every folder", also: "ignore global node_modules"),
        SettingsEntry("Honour .gitignore", group: "Git", also: "gitignore ignore"),
        SettingsEntry("Hidden", also: "suggestions health checks tag links restore"),
        SettingsEntry("Read every folder again", group: "Start over", also: "rescan rebuild index"),
        SettingsEntry("Reset the panel", group: "Start over", also: "reset panel state"),
    ]
    let library: Library
    let resetPanel: () -> Void
    @Bindable private var prefs = Preferences.shared
    @State private var confirmingReset = false
    @State private var selection: String?
    @State private var newIgnore: String?
    @FocusState private var editing: Bool

    var body: some View {
        Form {
            PaneCard(tab: .advanced)
            Section {
                Group {
                    CappedList(maxHeight: 160) {
                        ForEach(prefs.globalIgnores, id: \.self) { pattern in
                            HStack {
                                Text(pattern).font(SettingsType.mono)
                                if pattern == ".*" { Text("Dot folders").foregroundStyle(.secondary) }
                                Spacer()
                            }
                            .selectableRow(pattern == selection)
                            .contentShape(Rectangle())
                            .onTapGesture { selection = pattern }
                        }
                    }
                    if newIgnore != nil {
                        TextField("Folder name or pattern", text: Binding(get: { newIgnore ?? "" }, set: { newIgnore = $0 }))
                            .font(SettingsType.mono)
                            .labelsHidden()
                            .focused($editing)
                            .onSubmit(commitIgnore)
                            .onExitCommand { newIgnore = nil }
                    }
                }
                .modifier(SurfaceRows())
            } header: {
                GroupHeading(title: "Ignored in every folder", explain: "Folders and files Space Command never reads in any watched folder, or anything inside them.")
            } footer: { Group {
                PlusMinus(add: { newIgnore = ""; editing = true },
                          remove: removeIgnore, canRemove: selection != nil)
            }.font(SettingsType.note)
            }
            Section(settings: "Git", explain: "Whether git's own ignore files count.") {
                Toggle("Honour .gitignore", isOn: $prefs.honourGitignore)
            }
            HiddenSection(library: library)
            Section(settings: "Start over", explain: "Reading everything again, or resetting the panel, when something looks wrong.") {
                LabeledContent {
                    if library.rebuilding {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("Read Again") { library.rebuild() }
                    }
                } label: {
                    Text("Read every folder again")
                    Text("Your settings and history stay.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                LabeledContent {
                    Button("Reset…") { confirmingReset = true }
                } label: {
                    Text("Reset the panel")
                    Text("As on first launch. Folders and settings stay.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
        }
        .confirmationDialog("Reset the panel?", isPresented: $confirmingReset) {
            Button("Reset Panel", role: .destructive, action: resetPanel)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("""
            Clears each tab's scope, the open tab, the daily focus prompts, focus offers, open focus cards, \
            and the panel's side and width.
            Your folders, editor settings and other settings stay, and so does the index.
            """)
        }
        .formStyle(.grouped)
        .fillsPane()
    }

    private func commitIgnore() {
        let pattern = (newIgnore ?? "").trimmingCharacters(in: .whitespaces)
        newIgnore = nil
        guard !pattern.isEmpty, !prefs.globalIgnores.contains(pattern) else { return }
        prefs.globalIgnores.append(pattern)
    }

    private func removeIgnore() {
        guard let selection else { return }
        prefs.globalIgnores.removeAll { $0 == selection }
        self.selection = nil
    }
}
