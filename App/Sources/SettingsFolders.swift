import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import ServiceManagement
import SwiftUI

// MARK: Folders

/// Which folders are watched, as a list like Sites' (docs/design/
/// settings.md › Watched folders open their own pages, as sites do,
/// questions 125–126): a row per folder opening its own page, with its
/// projects and ignores, and Stop Watching… at its foot. The followed links
/// not yet followed are offered under their folder's row.
struct FoldersSettings: View {
    /// What search finds here: keep it in step with the form below. With
    /// one folder, Projects, Ignored paths and Folder name open its page.
    static let soleFolder = "soleFolder"
    static let search: [SettingsEntry] = [
        SettingsEntry("Watched folders", also: "add remove grant stop watching"),
        SettingsEntry("Projects", group: "Watched folders", also: "ignore leave out review archive rename name submodule", unfolds: soleFolder),
        SettingsEntry("Ignored paths", group: "Watched folders", also: "ignored in ignore ignores skip exclude pattern submodule", unfolds: soleFolder),
        SettingsEntry("Folder name", group: "Watched folders", also: "rename name folder", unfolds: soleFolder),
        SettingsEntry("Follow a symlinked folder", group: "Watched folders", also: "symlink link follow"),
        SettingsEntry("Stop Watching", group: "Watched folders", also: "remove unwatch forget folder", unfolds: soleFolder),
    ]
    let library: Library
    let nav: SettingsNav
    @Bindable private var prefs = Preferences.shared
    @State private var linkProblem: String?
    /// The folder Stop Watching… asks about.
    @State private var stopping: Library.Root?

    var body: some View {
        Group {
            if let id = nav.folder, let root = library.roots.first(where: { $0.id == id }) {
                page(root)
            } else {
                list
            }
        }
        .confirmationDialog(stopping.map(stopTitle) ?? "", isPresented: Binding(get: { stopping != nil }, set: { if !$0 { stopping = nil } }),
                            presenting: stopping) { root in
            Button(followedLink(root) == nil ? "Stop Watching" : "Stop Following") { stopWatching(root) }
            Button("Cancel", role: .cancel) {}
        } message: { root in
            if let (holder, _) = followedLink(root) {
                Text("Its link in \(abbreviated(holder.info.url)) is no longer followed. Nothing in either folder changes.")
            } else {
                Text("Space Command forgets this folder and its projects. Nothing in the folder changes.")
            }
        }
        // Search's match for Projects, Ignored paths or Folder name: with one folder, its page.
        .onChange(of: nav.unfold, initial: true) { _, key in
            guard key == Self.soleFolder else { return }
            nav.unfold = nil
            if nav.folder == nil, library.roots.count == 1 {
                nav.swap(to: .init(pane: .folders, folder: library.roots[0].id))
            }
        }
        // A folder no longer watched: back to the list.
        .onChange(of: library.roots.map(\.id)) { _, ids in
            if let id = nav.folder, !ids.contains(id) { nav.leavePage() }
        }
    }

    private var list: some View {
        Form {
            PaneCard(tab: .folders)
            Section {
                Group {
                    if library.nothingGranted {
                        Text("No folders yet. Click + or drop a folder here.")
                            .foregroundStyle(.secondary)
                    }
                    if library.waiting, library.roots.isEmpty {
                        Text(LaunchWait.reading(library.granted))
                            .foregroundStyle(.secondary)
                    }
                    if !library.roots.isEmpty || !library.adding.isEmpty {
                        CappedList(maxHeight: SettingsType.scaled(320)) {
                            ForEach(library.roots) { root in
                                FolderRow(root: root, name: library.name(of: root)) { nav.open(.folders, folder: root.id) }
                                    .contextMenu {
                                        if root.info.hasConfig {
                                            Button("Open .spacecommand.toml") { NSWorkspace.shared.open(Library.configURL(of: root.info.url)) }
                                        }
                                        Button("Stop Watching…") { stopping = root }
                                    }
                                // A link not followed yet, offered under the folder
                                // that holds it, as a submodule is offered an ignore.
                                ForEach(root.info.links.filter(\.isOffered), id: \.path) { link in
                                    LinkOffer(link: link, root: root) { follow(link, in: root) }
                                }
                            }
                            ForEach(library.adding, id: \.self) { url in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(url.lastPathComponent)
                                        Text(abbreviated(url)).font(SettingsType.captionMono).foregroundStyle(.secondary)
                                        Text("Scanning…").font(SettingsType.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    ProgressView().controlSize(.small)
                                }
                            }
                        }
                    }
                }
                .modifier(SurfaceRows())
            } header: {
                GroupHeading(title: "Watched folders", explain: "Space Command reads these, and every folder inside them.")
            } footer: { Group {
                VStack(alignment: .leading, spacing: 8) {
                    Button(action: chooseFolders) { Image(systemName: "plus").frame(width: 16, height: 16) }
                        .help("Add a folder")
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    if let problem = linkProblem ?? library.problem {
                        Text(problem).foregroundStyle(.red)
                    }
                }
            }.font(SettingsType.note)
            }
        }
        .formStyle(.grouped)
        .fillsPane()
        .dropDestination(for: URL.self) { urls, _ in
            let folders = urls.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            library.add(folders)
            return !folders.isEmpty
        }
    }

    /// A folder's own page: a card with its name, path and status, its
    /// projects, its ignored paths, then Stop Watching….
    private func page(_ root: Library.Root) -> some View {
        Form {
            FolderCard(root: root, library: library)
            ProjectsSection(root: root, library: library)
                .id("projects-\(root.id)")
            IgnoresSection(root: root, library: library)
                .id(root.id)
            Section {
                Group {
                    LabeledContent {
                        Button(followedLink(root) == nil ? "Stop Watching…" : "Stop Following…") { stopping = root }
                    } label: {
                        Text(followedLink(root) == nil ? "Stop watching this folder" : "Stop following this link")
                        Text("Nothing in the folder changes.").font(SettingsType.note).foregroundStyle(.secondary)
                    }
                }
                .modifier(SurfaceRows())
            }
        }
        .formStyle(.grouped)
        .fillsPane()
        .id(root.id)
    }

    private func stopTitle(_ root: Library.Root) -> String {
        "\(followedLink(root) == nil ? "Stop watching" : "Stop following") \(abbreviated(root.info.url))?"
    }

    /// The folder holding the link this one is watched through, if it was followed.
    private func followedLink(_ root: Library.Root) -> (Library.Root, FolderLink)? {
        library.roots.lazy.compactMap { holder in
            holder.info.links.first { $0.state == .followed(root.id) }.map { (holder, $0) }
        }.first
    }

    private func chooseFolders() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL.homeDirectory
        panel.prompt = "Add"
        panel.message = "Choose folders for Space Command to watch."
        let name = NSTextField(string: "")
        name.placeholderString = "The folder's name"
        name.widthAnchor.constraint(equalToConstant: 220).isActive = true
        let row = NSStackView(views: [NSTextField(labelWithString: "Project name:"), name])
        row.edgeInsets = NSEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)
        row.toolTip = "Adding one folder that is a project: the name it shows under. The folder keeps its own."
        panel.accessoryView = row
        panel.isAccessoryViewDisclosed = true
        // One focus rule: the app is active before a picker opens.
        NSApp.activate()
        if panel.runModal() == .OK { library.add(panel.urls, name: name.stringValue) }
    }

    /// A followed folder unfollows its link, so the folder holding it stops
    /// noting it; any other stops being watched. Then back to the list.
    private func stopWatching(_ root: Library.Root) {
        if let (holder, link) = followedLink(root) {
            Task { linkProblem = await library.unfollow(link, in: holder) }
        } else {
            library.remove(root.id)
        }
        prefs.folderNames[root.id] = nil
        stopping = nil
        if nav.folder == root.id { nav.leavePage() }
    }

    private func follow(_ link: FolderLink, in root: Library.Root) {
        Task { linkProblem = await library.follow(link, in: root) }
    }
}

extension FolderLink {
    /// Not watched yet: offered with Follow.
    var isOffered: Bool { state == .notFollowed || state == .followedNotGranted }
}

/// A symlinked folder that isn't watched, in Sage under its folder.
struct LinkOffer: View {
    let link: FolderLink
    let root: Library.Root
    let follow: () -> Void

    var body: some View {
        HStack(spacing: SettingsType.scaled(8)) {
            FolderGlyph(link: true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(link.path)/ → \(abbreviated(link.target))")
                    .font(SettingsType.mono)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text("A symlink in \(abbreviated(root.info.url)), not watched")
                    .font(SettingsType.note)
                    .opacity(0.85)
            }
            Spacer()
            Button("Follow", action: follow)
        }
        .foregroundStyle(Palette.sage)
        .padding(.leading, SettingsType.scaled(24))
        .help("Links aren't followed on their own. Follow watches where this one points as a folder of its own.")
    }
}

/// A folder's glyph in Settings' lists: a folder, or a folder with a link
/// arrow for a symlinked one.
struct FolderGlyph: View {
    var link = false

    var body: some View {
        Image(systemName: "folder")
            .font(.system(size: SettingsType.scaled(15)))
            .overlay(alignment: .bottomTrailing) {
                if link {
                    Image(systemName: "arrow.turn.down.right")
                        .font(.system(size: SettingsType.scaled(8), weight: .bold))
                        .offset(x: SettingsType.scaled(2), y: SettingsType.scaled(1))
                }
            }
            .frame(width: SettingsType.scaled(20))
            .accessibilityLabel(link ? "Symlinked folder" : "Folder")
    }
}

/// The selected folder's projects, to review (question 71). Projects
/// directly in it list one by one; a subfolder holding two or more (an
/// `archive/`) is one row, folded, with its own Ignore All (docs/design/
/// settings.md, Settings sidebar). Ignore writes the folder to the
/// folder's ignored paths, as + under Ignored paths does, with ⌘Z. A
/// submodule says so on its row, and is offered nowhere else. The folder
/// itself, when it's a project, has no row: the card above names it and
/// renames it (question 180), and removing the folder ignores it.
struct ProjectsSection: View {
    let root: Library.Root
    let library: Library
    @State private var refusal: String?
    @State private var open: Set<String> = []
    /// The project whose row is its rename's field, and what's typed there.
    @State private var renaming: RootPath?
    @State private var draft = ""
    @FocusState private var typing: Bool
    #if DEBUG
    /// `--unfold` opens every group, for `--snapshot`.
    private let unfold = CommandLine.arguments.contains("--unfold")
    #else
    private let unfold = false
    #endif

    enum Row: Identifiable {
        case project(ProjectInfo)
        case group(String, [ProjectInfo])

        var id: String {
            switch self {
            case .project(let project): "p:" + project.ref.path
            case .group(let path, _): "g:" + path
            }
        }

        var path: String {
            switch self {
            case .project(let project): project.ref.path
            case .group(let path, _): path
            }
        }
    }

    /// Projects one by one, with each subfolder that holds two or more (and
    /// isn't a project itself) as one row, in path order.
    static func rows(_ projects: [ProjectInfo]) -> [Row] {
        func parent(_ path: String) -> String { path.split(separator: "/").dropLast().joined(separator: "/") }
        let paths = Set(projects.map(\.ref.path))
        let groups = Dictionary(grouping: projects.filter { !$0.ref.path.isEmpty }) { parent($0.ref.path) }
            .filter { !$0.key.isEmpty && $0.value.count >= 2 && !paths.contains($0.key) }
        let grouped = Set(groups.values.joined().map(\.ref.path))
        let rows = projects.filter { !grouped.contains($0.ref.path) }.map(Row.project)
            + groups.map { Row.group($0.key, $0.value) }
        return rows.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    var body: some View {
        // A project being left out goes at once, before the index has it.
        let edit = library.ignoreEdits[root.id]
        let leaving = edit?.adding.map(IgnoreRules.folder(ofEntry:)) ?? []
        let projects = (library.snapshot?.projects ?? [])
            // The folder's own project is the card, not a row (question 180).
            .filter { $0.ref.root == root.id && !$0.ref.path.isEmpty }
            .filter { project in !leaving.contains { project.ref.path == $0 || project.ref.path.hasPrefix($0 + "/") } }
            .sorted { $0.ref.path.localizedStandardCompare($1.ref.path) == .orderedAscending }
        Section {
            Group {
                #if DEBUG
                let _ = openRenameFixture(projects)
                #endif
                if projects.isEmpty {
                    Text("No projects inside this folder.")
                        .foregroundStyle(.secondary)
                } else {
                    CappedList(maxHeight: SettingsType.scaled(300)) {
                        ForEach(Self.rows(projects)) { row in
                            switch row {
                            case .project(let project):
                                projectRow(project)
                            case .group(let path, let members):
                                groupRow(path, members)
                                if open.contains(path) || unfold {
                                    ForEach(members, id: \.ref) { projectRow($0, under: path) }
                                }
                            }
                        }
                    }
                }
            }
            .modifier(SurfaceRows())
        } header: {
            VStack(alignment: .leading, spacing: SettingsType.scaled(3)) {
                HStack {
                    Text("Projects")
                    Spacer()
                    if edit != nil { Updating() }
                }
                GroupExplanation("Projects Space Command found inside this folder.")
            }
            .font(SettingsType.header)
        } footer: {
            if let refusal {
                Text(refusal).foregroundStyle(.red).font(SettingsType.note).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func projectRow(_ project: ProjectInfo, under group: String? = nil) -> some View {
        if renaming == project.ref {
            renameRow(project, under: group)
        } else {
            plainRow(project, under: group)
        }
    }

    #if DEBUG
    /// `--rename-project <name>`: that row starts as its field, for `--snapshot`.
    private func openRenameFixture(_ projects: [ProjectInfo]) {
        guard renaming == nil, let project = projects.first(where: { ProjectRename.startsOpen($0.project) }) else { return }
        DispatchQueue.main.async {
            guard renaming == nil else { return }
            draft = ProjectRename.fixture ?? project.project.name
            renaming = project.ref
        }
    }
    #endif

    /// Rename… in Settings: the row becomes the field, with the system's
    /// controls and the same note as the panel's card.
    private func renameRow(_ project: ProjectInfo, under group: String?) -> some View {
        let path = project.ref.path
        let check = ProjectRename.check(draft, for: project, in: library.snapshot)
        let rename = {
            guard check.canRename else { return }
            library.renameProject(project.ref, to: draft)
            renaming = nil
        }
        return VStack(alignment: .leading, spacing: SettingsType.scaled(6)) {
            HStack(spacing: SettingsType.scaled(8)) {
                ProjectKind(project: project.project)
                Text(path.isEmpty ? "This folder" : (group.map { String(path.dropFirst($0.count + 1)) } ?? path) + "/")
                    .font(path.isEmpty ? SettingsType.body : SettingsType.mono)
                    .foregroundStyle(path.isEmpty ? .secondary : .primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                TextField("New name", text: $draft, prompt: Text(project.project.folderName))
                    .textFieldStyle(.roundedBorder)
                    .labelsHidden()
                    .focused($typing)
                    .onSubmit(rename)
                    .onExitCommand { renaming = nil }
                    .onAppear { typing = true }
            }
            if !check.note.isEmpty {
                Text(check.note)
                    .font(SettingsType.note)
                    .foregroundStyle(check.warns ? Palette.amber : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: SettingsType.scaled(8)) {
                Spacer()
                if project.project.isRenamed {
                    Button("Use Folder Name") {
                        library.renameProject(project.ref, to: nil)
                        renaming = nil
                    }
                }
                Button("Cancel") { renaming = nil }
                Button("Rename", action: rename)
                    .buttonStyle(.borderedProminent)
                    .disabled(!check.canRename)
            }
        }
        .padding(.leading, group == nil ? 0 : SettingsType.scaled(30))
        .padding(.vertical, 1)
    }

    @ViewBuilder private func plainRow(_ project: ProjectInfo, under group: String? = nil) -> some View {
        let path = project.ref.path
        HStack(spacing: SettingsType.scaled(8)) {
            ProjectKind(project: project.project)
            Text(path.isEmpty ? "This folder" : (group.map { String(path.dropFirst($0.count + 1)) } ?? path) + "/")
                .font(path.isEmpty ? SettingsType.body : SettingsType.mono)
                .foregroundStyle(path.isEmpty ? .secondary : .primary)
                .lineLimit(1)
                .truncationMode(.middle)
            if root.info.submodules.contains(path) {
                Text("submodule")
                    .font(SettingsType.caption)
                    .foregroundStyle(Palette.sage)
                    .help("A submodule, from .gitmodules")
            }
            // The folder's own row needn't: its name heads the page.
            if project.project.isRenamed, !path.isEmpty {
                Text("shows as \(project.project.name)")
                    .font(SettingsType.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer()
            RowIcon(symbol: "pencil", label: "Rename…", help: "Show this project under another name; its folder and files stay as they are") {
                draft = project.project.name
                renaming = project.ref
            }
            if !path.isEmpty {
                RowIcon(symbol: "eye.slash", label: "Ignore", tooltip: "Ignore this folder") { ignore(path) }
            }
        }
        .padding(.leading, group == nil ? 0 : SettingsType.scaled(30))
        .overlay(alignment: .leading) {
            if group != nil {
                // The guide line from the folder row above.
                Rectangle().fill(Palette.edge).frame(width: 1).padding(.leading, SettingsType.scaled(10))
            }
        }
        .padding(.vertical, 1)
    }

    /// A folder of projects: the whole row opens and closes it; the folder
    /// glyph says it opens (no triangle, so the glyphs stay in line).
    private func groupRow(_ path: String, _ members: [ProjectInfo]) -> some View {
        let isOpen = open.contains(path) || unfold
        func toggle() {
            withAnimation(Preferences.shared.reducesMotion ? nil : .easeOut(duration: 0.15)) {
                if isOpen { open.remove(path) } else { open.insert(path) }
            }
        }
        return HStack(spacing: SettingsType.scaled(8)) {
            Image(systemName: "folder.fill")
                .font(.system(size: SettingsType.scaled(14)))
                .frame(width: SettingsType.scaled(20))
                .foregroundStyle(Palette.sage)
                .accessibilityHidden(true)
            Text(path + "/")
                .font(SettingsType.mono.weight(.semibold))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            Button("Ignore All") { ignore(path) }
        }
        .padding(.vertical, 1)
        .contentShape(.rect)
        .onTapGesture(perform: toggle)
        .help(isOpen ? "Hide its projects" : "Show its projects")
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(path)/, \(isOpen ? "open" : "closed")")
        .accessibilityAction(named: isOpen ? "Hide projects" : "Show projects", toggle)
    }

    private func ignore(_ path: String) {
        Task {
            let refused = await library.editIgnores(root, adding: [IgnoreRules.entry(forFolder: path)])
            refusal = refused.flatMap { RefusalText($0, rootName: { _ in root.info.name })?.message }
        }
    }
}

/// What a project is: a repo, an Obsidian vault, a Hugo site, another site, or a folder
/// marked as a project.
struct ProjectKind: View {
    let project: Project

    /// Its glyph and the words for it, for its tooltip and a folder's card.
    static func kind(_ project: Project) -> (symbol: String, label: String) {
        project.signals.contains(.vault) ? ("shippingbox", "Obsidian vault")
            : project.signals.contains(.hugo) ? ("globe", "Hugo site")
            : project.signals.contains(.site) ? ("globe", "Site inside a project")
            : project.signals.contains(.git) ? ("arrow.triangle.branch", "Git repo")
            : ("folder", "Folder you made a project")
    }

    var body: some View {
        let (symbol, label) = Self.kind(project)
        Image(systemName: symbol)
            .font(.system(size: SettingsType.scaled(13)))
            .frame(width: SettingsType.scaled(20), height: SettingsType.scaled(20))
            .foregroundStyle(.secondary)
            // The whole glyph's square shows the tooltip, not only its strokes.
            .contentShape(.rect)
            .help(label)
            .accessibilityElement()
            .accessibilityLabel(label)
    }
}

/// A button drawn as an outline, for a row's less prominent action.
/// A project row's small action: an icon alone, its name on hover and to
/// VoiceOver, so the folder's name gets the room.
struct RowIcon: View {
    let symbol: String
    let label: String
    var help: String = ""
    /// The whole tooltip, in place of "label: help".
    var tooltip: String?
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: SettingsType.scaled(13)))
                .foregroundStyle(hovering ? .primary : .secondary)
                .frame(width: SettingsType.scaled(24), height: SettingsType.scaled(24))
                .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: SettingsType.scaled(5)))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(tooltip ?? "\(label): \(help)")
        .accessibilityLabel(label)
    }
}

struct QuietButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .padding(.horizontal, SettingsType.scaled(10))
                .padding(.vertical, SettingsType.scaled(3))
                .overlay(RoundedRectangle(cornerRadius: SettingsType.scaled(6)).strokeBorder(Palette.edge))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
    }
}

/// "Updating…" by a section's header, while an edit waits for the index.
struct Updating: View {
    var body: some View {
        HStack(spacing: 6) {
            ProgressView().controlSize(.mini)
            Text("Updating…")
        }
        .font(SettingsType.note)
        .fontWeight(.regular)
        .foregroundStyle(.secondary)
    }
}

/// The selected folder's ignored paths, saved in its `.spacecommand.toml`,
/// and its submodules that aren't projects, each offered under the list in
/// Sage. Nothing is ignored until it's added.
struct IgnoresSection: View {
    let root: Library.Root
    let library: Library
    @State private var selection: String?
    @State private var refusal: String?
    /// The entry being edited in place, and its text so far.
    @State private var editing: String?
    @State private var text = ""
    /// Add Pattern's new row, while it's open.
    @State private var newPattern: String?
    @FocusState private var fieldFocused: Bool

    var body: some View {
        // An edit shows at once, before the index has it.
        let pending = library.ignoreEdits[root.id]
        let ignores = pending?.applied(to: root.info.ignores) ?? root.info.ignores
        // A submodule that's a project is offered on its project row instead.
        let projects = Set((library.snapshot?.projects ?? []).filter { $0.ref.root == root.id }.map(\.ref.path))
        let submodules = root.info.submodules.filter { !projects.contains($0) && !ignores.contains(IgnoreRules.entry(forFolder: $0)) }
        Section {
            Group {
                if ignores.isEmpty && newPattern == nil {
                    Text("Nothing ignored here yet.")
                        .foregroundStyle(.secondary)
                }
                if !ignores.isEmpty || newPattern != nil {
                    CappedList(maxHeight: SettingsType.scaled(180)) {
                        ForEach(ignores, id: \.self) { entry in
                            if editing == entry {
                                field(prompt: entry) { commitEdit(of: entry) }
                            } else {
                                Text(entry)
                                    .font(SettingsType.mono)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .selectableRow(entry == selection)
                                    .contentShape(Rectangle())
                                    .onTapGesture(count: 2) { startEditing(entry) }
                                    .onTapGesture { selection = entry }
                            }
                        }
                        if newPattern != nil {
                            field(prompt: "build/ or *.bak", commit: commitNew)
                        }
                    }
                }
            }
            .modifier(SurfaceRows())
        } header: {
            VStack(alignment: .leading, spacing: SettingsType.scaled(3)) {
                HStack {
                    Text("Ignored paths")
                    Spacer()
                    if pending != nil { Updating() }
                }
                GroupExplanation("Folders and files Space Command never reads, or anything inside them."
                                 + (root.info.hasConfig ? "" : " Adding a path creates its .spacecommand.toml."))
            }
            .font(SettingsType.header)
        } footer: { Group {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 2) {
                    Menu {
                        Button("Choose Folder…", action: chooseFolders)
                        Button("Add Pattern") {
                            editing = nil
                            text = ""
                            newPattern = ""
                            fieldFocused = true
                        }
                    } label: {
                        Image(systemName: "plus").frame(width: 16, height: 16)
                    }
                    .menuStyle(.button)
                    .menuIndicator(.hidden)
                    .tint(.primary)
                    // A menu draws shorter than a button at the same size.
                    .controlSize(.regular)
                    .fixedSize()
                    .help("Add")
                    Button { selection.map { change(removing: [$0]) } } label: {
                        Image(systemName: "minus").frame(width: 16, height: 16)
                    }
                    .help("Remove")
                    .disabled(selection == nil)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                if let refusal {
                    Text(refusal).foregroundStyle(.red)
                }
                // A submodule that isn't a project, offered once, outside the list.
                ForEach(submodules, id: \.self) { path in
                    HStack(spacing: SettingsType.scaled(8)) {
                        Text("\(path)/ is a submodule, from .gitmodules.")
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 0)
                        Button("Ignore") { change(adding: [IgnoreRules.entry(forFolder: path)]) }
                            .help("Ignore this submodule")
                            .controlSize(.small)
                    }
                    .foregroundStyle(Palette.sage)
                }
            }
        }.font(SettingsType.note)
        }
    }

    /// An entry being typed: Return saves it, Esc puts it back.
    private func field(prompt: String, commit: @escaping () -> Void) -> some View {
        TextField(prompt, text: $text)
            .font(SettingsType.mono)
            .textFieldStyle(.roundedBorder)
            .focused($fieldFocused)
            .onSubmit(commit)
            .onExitCommand {
                editing = nil
                newPattern = nil
            }
            .accessibilityLabel("Ignore pattern")
    }

    private func startEditing(_ entry: String) {
        newPattern = nil
        selection = entry
        text = entry
        editing = entry
        fieldFocused = true
    }

    private func commitEdit(of entry: String) {
        let new = text.trimmingCharacters(in: .whitespaces)
        editing = nil
        guard !new.isEmpty, new != entry else { return }
        change(adding: [new], removing: [entry])
    }

    private func commitNew() {
        let new = text.trimmingCharacters(in: .whitespaces)
        newPattern = nil
        guard !new.isEmpty else { return }
        change(adding: [new])
    }

    /// Folders inside this one, as `path/` entries.
    private func chooseFolders() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.directoryURL = root.info.url
        panel.prompt = "Ignore"
        panel.message = "Choose folders inside \(abbreviated(root.info.url)) to ignore."
        // One focus rule: the app is active before a picker opens.
        NSApp.activate()
        guard panel.runModal() == .OK else { return }
        let base = root.info.url.standardizedFileURL.path + "/"
        let inside = panel.urls.map(\.standardizedFileURL.path).filter { $0.hasPrefix(base) }
        refusal = inside.count < panel.urls.count ? "Only folders inside \(abbreviated(root.info.url)) can be ignored here." : nil
        let entries = inside.map { IgnoreRules.entry(forFolder: String($0.dropFirst(base.count))) }
        if !entries.isEmpty { change(adding: entries) }
    }

    private func change(adding: [String] = [], removing: [String] = []) {
        Task {
            let refused = await library.editIgnores(root, adding: adding, removing: removing)
            refusal = refused.flatMap { RefusalText($0, rootName: { _ in root.info.name })?.message }
            if refused == nil, !removing.isEmpty { selection = adding.first }
        }
    }
}

/// A watched folder in Folders' list: its name, its path under it, its
/// status when there's any (no counts: question 161), the
/// `.spacecommand.toml` mark in Sage when it has one, and a ›. The whole
/// row opens its page.
struct FolderRow: View {
    let root: Library.Root
    let name: String
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(alignment: .firstTextBaseline, spacing: SettingsType.scaled(8)) {
                // A folder watched because a link was followed has the link's glyph.
                FolderGlyph(link: root.info.followedFrom != nil)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text(abbreviated(root.info.url))
                        .font(SettingsType.captionMono)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    // Status only when something needs a look (items 48–49).
                    if let problems = FolderStatus.problems(root) {
                        StatusDot(.warn, "Needs a look", detail: problems)
                            .font(SettingsType.caption)
                    }
                }
                Spacer(minLength: 0)
                if root.info.hasConfig {
                    Text(".spacecommand.toml")
                        .font(SettingsType.captionMono)
                        .foregroundStyle(Palette.sage)
                        .help("This folder has a settings file")
                }
                Image(systemName: "chevron.right")
                    .font(SettingsType.note.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, SettingsType.scaled(4))
            .padding(.horizontal, SettingsType.scaled(8))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Open \(name)'s projects and ignored paths")
    }
}

extension FolderStatus {
    /// What needs a look on a folder, one per line, for its row's tooltip;
    /// nil when nothing does.
    static func problems(_ root: Library.Root) -> String? {
        let info = root.info
        let found = [info.unavailable.map { "Isn't available: \($0)" },
                     info.evictedFiles > 0 ? "\(count(info.evictedFiles, "file")) not downloaded" : nil,
                     info.configProblems.isEmpty ? nil
                        : "\(count(info.configProblems.count, "problem")) in .spacecommand.toml: " + info.configProblems.joined(separator: "; ")]
            .compactMap(\.self)
        return found.isEmpty ? nil : found.joined(separator: "\n")
    }
}

/// A watched folder's status line on its page's card: what kind of
/// project the folder is, when it's one (question 180), its settings file,
/// followed from …, then files not downloaded and problems in its
/// `.spacecommand.toml` in Amber ("Hugo site · .spacecommand.toml"), or
/// Isn't available. Nothing at all when there's nothing to say.
struct FolderStatus: View {
    let root: Library.Root
    /// The folder's own project's kind, "Hugo site"; nil when it isn't one.
    let kind: String?

    var body: some View {
        let info = root.info
        if let unavailable = info.unavailable {
            Text("Isn't available").foregroundStyle(Palette.amber).help(unavailable)
        } else {
            let plain = [kind ?? (root.isVault ? "Obsidian vault" : nil), info.hasConfig ? ".spacecommand.toml" : nil,
                         info.followedFrom.map { "followed from \(abbreviated($0))/" }]
            let warnings = [info.evictedFiles > 0 ? "\(count(info.evictedFiles, "file")) not downloaded" : nil,
                            info.configProblems.isEmpty ? nil : "\(count(info.configProblems.count, "problem")) in .spacecommand.toml"]
            let said = plain.compactMap(\.self).joined(separator: " · ")
            let shown = warnings.compactMap(\.self)
            if !said.isEmpty || !shown.isEmpty {
                HStack(spacing: 0) {
                    if !said.isEmpty {
                        Text(said.prefix(1).uppercased() + said.dropFirst()).foregroundStyle(.secondary)
                    }
                    if !shown.isEmpty {
                        Text((said.isEmpty ? "" : " · ") + shown.joined(separator: " · "))
                            .foregroundStyle(Palette.amber)
                            .help(info.configProblems.joined(separator: "\n"))
                    }
                }
                .lineLimit(1)
                .truncationMode(.middle)
            }
        }
    }
}

/// A folder's page's card: its name in bold, its path and status under
/// it, and Rename…. A folder that's itself a project has one name, the
/// project's, so Rename… here renames that project (question 165).
struct FolderCard: View {
    let root: Library.Root
    let library: Library
    @Bindable private var prefs = Preferences.shared
    @State private var renaming = false
    @State private var draft = ""
    @FocusState private var typing: Bool

    init(root: Library.Root, library: Library) {
        self.root = root
        self.library = library
    }

    /// The folder itself, when it's a project: its name is the project's.
    private var project: ProjectInfo? { library.snapshot?.project(RootPath(root: root.id, path: "")) }

    /// What the folder is, when it's a project: a site at its top by its
    /// tool ("Jekyll site", "Markdown blog"), git repo or not (question
    /// 181), so never "Site inside a project"; otherwise ProjectKind's words.
    private var kind: String? {
        guard let project else { return nil }
        if let site = library.snapshot?.sites.first(where: { $0.ref == project.ref }) {
            return site.system == .markdown ? "Markdown blog" : "\(site.system.title) site"
        }
        let label = ProjectKind.kind(project.project).label
        return label == "Site inside a project" ? "Site" : label
    }

    var body: some View {
        Section {
            Group {
                HStack(alignment: .top, spacing: SettingsType.scaled(12)) {
                    PaneIcon(tab: .folders, size: 32)
                    VStack(alignment: .leading, spacing: SettingsType.scaled(2)) {
                        if renaming {
                            renameField
                        } else {
                            Text(library.name(of: root)).font(SettingsType.header)
                        }
                        Text(abbreviated(root.info.url))
                            .font(SettingsType.note.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        FolderStatus(root: root, kind: kind)
                            .font(SettingsType.note)
                    }
                    Spacer(minLength: 0)
                    if !renaming {
                        Button("Rename…") {
                            draft = library.name(of: root)
                            renaming = true
                        }
                        .help("Give this folder a name of your own; the folder stays as it is")
                    }
                }
                .padding(.vertical, SettingsType.scaled(2))
            }
            .modifier(SurfaceRows())
        }
    }

    private var renameField: some View {
        // A project's rename has the project's checks and note.
        let check = project.map { ProjectRename.check(draft, for: $0, in: library.snapshot) }
        return VStack(alignment: .leading, spacing: SettingsType.scaled(6)) {
            TextField("Name", text: $draft, prompt: Text(root.info.url.lastPathComponent))
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .focused($typing)
                .onSubmit(rename)
                .onExitCommand { renaming = false }
                .onAppear { typing = true }
            if let check, !check.note.isEmpty {
                Text(check.note)
                    .font(SettingsType.note)
                    .foregroundStyle(check.warns ? Palette.amber : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: SettingsType.scaled(8)) {
                Spacer()
                if project?.project.isRenamed ?? (prefs.folderNames[root.id] != nil) {
                    Button("Use Folder Name") {
                        if let project { library.renameProject(project.ref, to: nil) } else { prefs.folderNames[root.id] = nil }
                        renaming = false
                    }
                }
                Button("Cancel") { renaming = false }
                Button("Rename", action: rename)
                    .buttonStyle(.borderedProminent)
                    .disabled(check.map { !$0.canRename } ?? false)
            }
        }
    }

    /// An empty name, or the folder's own, goes back to the folder's name.
    private func rename() {
        if let project {
            guard ProjectRename.check(draft, for: project, in: library.snapshot).canRename else { return }
            library.renameProject(project.ref, to: draft)
        } else {
            let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
            prefs.folderNames[root.id] = name.isEmpty || name == root.info.url.lastPathComponent ? nil : name
        }
        renaming = false
    }
}
