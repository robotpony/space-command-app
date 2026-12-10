import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import ServiceManagement
import SwiftUI

// MARK: Open In

/// Which editors files open in, when where they live doesn't decide it
/// (docs/architecture.md, Opening files).
struct OpenInSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Code editor", group: "Editors", also: "editor vscode zed xcode"),
        SettingsEntry("Markdown editor", group: "Editors", also: "editor typora"),
        SettingsEntry("Vault Markdown opens in Obsidian", group: "Editors", also: "obsidian vault"),
        SettingsEntry("Projects with their own editor", also: "editor per project overrides"),
    ]
    let library: Library
    @Bindable private var prefs = Preferences.shared
    @State private var selection: String?
    private let installed = Set(Editor.allCases.filter(Opener.isInstalled))

    var body: some View {
        Form {
            PaneCard(tab: .openIn)
            Section {
                Group {
                    Picker(selection: codeEditor) {
                        ForEach(Editor.codeEditors.filter(installed.contains), id: \.self) {
                            Text($0.name).tag(EditorSetting.editor($0))
                        }
                        Divider()
                        Text("System default").tag(EditorSetting.system)
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("Code editor")
                            if prefs.codeEditor == nil {
                                Text("Detected")
                                    .font(SettingsType.caption)
                                    .foregroundStyle(Palette.sage)
                                    .help("Picked from the editors installed. Choose one to keep it.")
                            }
                        }
                    }
                    Picker("Markdown editor", selection: $prefs.markdownEditor) {
                        Text("Same as code editor").tag(Editor?.none)
                        Divider()
                        ForEach(markdownChoices, id: \.self) { Text($0.name).tag(Editor?.some($0)) }
                    }
                    if installed.contains(.obsidian) {
                        Toggle("Vault Markdown opens in Obsidian", isOn: $prefs.vaultMarkdownInObsidian)
                    }
                }
                .modifier(SurfaceRows())
            } header: {
                GroupHeading(title: "Editors",
                             explain: "The editor a click opens. A project that names its own uses it first.")
            }
            Section {
                Group {
                    let names = projectNames
                    if overridden(names).isEmpty {
                        Text("No projects with their own editor yet.").foregroundStyle(.secondary)
                    } else {
                        CappedList(maxHeight: 160) {
                            ForEach(overridden(names), id: \.self) { folder in
                                HStack {
                                    Text(names[folder] ?? (folder as NSString).lastPathComponent)
                                        .font(SettingsType.mono)
                                        .foregroundStyle(names[folder] == nil ? .secondary : .primary)
                                        .help((folder as NSString).abbreviatingWithTildeInPath)
                                    Spacer()
                                    Picker("Editor", selection: editor(for: folder)) {
                                        ForEach(overrideChoices, id: \.self) { Text($0.name).tag($0) }
                                    }
                                    .labelsHidden()
                                    .fixedSize()
                                }
                                .selectableRow(folder == selection)
                                .contentShape(Rectangle())
                                .onTapGesture { selection = folder }
                            }
                        }
                    }
                }
                .modifier(SurfaceRows())
            } header: {
                GroupHeading(title: "Projects with their own editor",
                             explain: "Projects that open in an editor of their own.")
            } footer: { Group {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 2) {
                        Menu {
                            ForEach(addable, id: \.folder) { project in
                                Button(project.name) { addOverride(project.folder) }
                            }
                        } label: {
                            Image(systemName: "plus").frame(width: 16, height: 16)
                        }
                        .menuIndicator(.hidden)
                        .help("Add")
                        Button(action: removeOverride) { Image(systemName: "minus").frame(width: 16, height: 16) }
                            .help("Remove")
                            .disabled(selection == nil)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .fixedSize()
                }
            }.font(SettingsType.note)
            }
        }
        .formStyle(.grouped)
        .fillsPane()
    }

    /// Every project and vault by its folder, named as the scope menu names them.
    private var projectNames: [String: String] {
        guard let snapshot = library.snapshot else { return [:] }
        var names: [String: String] = [:]
        for entry in TaskList.scopes(in: snapshot) {
            switch entry.scope {
            case .project(let ref): names[library.folder(of: ref)] = entry.name
            default: break
            }
        }
        return names
    }

    /// The folders with an override, by name.
    private func overridden(_ names: [String: String]) -> [String] {
        prefs.projectEditors.keys.sorted { a, b in
            (names[a] ?? a).localizedStandardCompare(names[b] ?? b) == .orderedAscending
        }
    }

    /// The projects and vaults without one yet, for +.
    private var addable: [(folder: String, name: String)] {
        projectNames.filter { prefs.projectEditors[$0.key] == nil }
            .map { (folder: $0.key, name: $0.value) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Any installed editor can be a project's, Obsidian and Xcode included.
    private var overrideChoices: [Editor] {
        Editor.allCases.filter(installed.contains)
    }

    private func editor(for folder: String) -> Binding<Editor> {
        Binding(get: { prefs.projectEditors[folder] ?? overrideChoices.first ?? .vscode },
                set: { prefs.projectEditors[folder] = $0 })
    }

    /// Starts from the code editor in use; the row's picker changes it.
    private func addOverride(_ folder: String) {
        let current: Editor? = switch prefs.codeEditor {
        case .editor(let editor): editor
        case .system: nil
        case nil: Opener.detectedCodeEditor
        }
        guard let editor = current ?? overrideChoices.first else { return }
        prefs.projectEditors[folder] = editor
        selection = folder
    }

    private func removeOverride() {
        guard let selection else { return }
        prefs.projectEditors[selection] = nil
        self.selection = nil
    }

    /// The detected editor until one is picked.
    private var codeEditor: Binding<EditorSetting> {
        Binding(get: { prefs.codeEditor ?? Opener.detectedCodeEditor.map(EditorSetting.editor) ?? .system },
                set: { prefs.codeEditor = $0 })
    }

    /// Markdown apps first, then the code editors. Obsidian opens only
    /// notes in its vaults, so it isn't offered for Markdown elsewhere.
    private var markdownChoices: [Editor] {
        (Editor.markdownEditors.filter { $0 != .obsidian } + Editor.codeEditors).filter(installed.contains)
    }
}
