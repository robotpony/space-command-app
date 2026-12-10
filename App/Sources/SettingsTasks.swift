import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import ServiceManagement
import SwiftUI

// MARK: Tasks

/// Where new tasks go.
struct TasksSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Squash done tasks", group: "Today", also: "items clear finished done ticked tasks roll off rolled off automatic auto delay clean up"),
        SettingsEntry("Snooze for", group: "Snooze", also: "snooze snoozed later date default length tomorrow week month s key"),
        SettingsEntry("Add new tasks to", group: "New tasks", also: "todo file plus"),
        SettingsEntry("Well-known files", group: "Task files", also: "plan bugs todo testing"),
        SettingsEntry("Your formats", group: "Task files", also: "custom glob pattern format"),
    ]
    let library: Library
    let folderInView: () -> RootID?
    let openAt: (URL, Int) -> Void
    @Bindable private var prefs = Preferences.shared

    var body: some View {
        Form {
            PaneCard(tab: .tasks)
            // Draft in progress and Latest copy went to General › Projects,
            // beside Quiet (question 145).
            Section(settings: "Today", explain: "What happens to tasks once they're done.") {
                Picker(selection: $prefs.clearFinished) {
                    ForEach(ClearFinished.allCases, id: \.self) { Text($0.title) }
                } label: {
                    Text("Squash done tasks")
                    Text("Search still finds them.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            Section(settings: "Snooze", explain: "How long S puts a task off.") {
                Picker(selection: $prefs.snoozeFor) {
                    ForEach(SnoozeLength.allCases, id: \.self) { Text($0.title) }
                } label: {
                    Text("Snooze for")
                    Text("It comes back that morning. The Snooze menu offers every length.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            Section(settings: "New tasks", explain: "Where a task you add from the panel is written.") {
                LabeledContent {
                    TextField("Add new tasks to", text: $prefs.newTasksFile, prompt: Text(Preferences.defaultNewTasksFile))
                        .labelsHidden()
                        .font(SettingsType.mono)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 180)
                } label: {
                    Text("Add new tasks to")
                    Text("In each project's top folder. You're asked before one is made.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            TaskFilesSections(library: library, folderInView: folderInView, openAt: openAt)
        }
        .formStyle(.grouped)
        .fillsPane()
    }
}

/// Settings › Tasks › Task files: switches for the well-known files, and
/// the chosen folder's own formats from its `.spacecommand.toml`, edited
/// there as Folders edits ignores (docs/design/settings.md, Task files).
struct TaskFilesSections: View {
    let library: Library
    let folderInView: () -> RootID?
    let openAt: (URL, Int) -> Void
    @Bindable private var prefs = Preferences.shared
    @State private var folder: RootID?
    /// Each granted folder's file paths, for the + sheet's matches.
    @State private var paths: [RootID: [String]] = [:]
    @State private var entries: [RootConfig.TaskEntry] = []
    @State private var hasConfig = false
    @State private var selection: Int?
    @State private var adding = false
    @State private var refusal: String?

    private var root: Library.Root? { library.roots.first { $0.id == folder } ?? library.roots.first }

    var body: some View {
        Section {
            Group {
                ForEach(WellKnownFile.allCases, id: \.self) { file in
                    Toggle(isOn: Binding(get: { !prefs.wellKnownOff.contains(file) },
                                         set: { on in if on { prefs.wellKnownOff.remove(file) } else { prefs.wellKnownOff.insert(file) } })) {
                        Text(file.names[0]).font(SettingsType.mono)
                        Text(wellKnownNote(file)).font(SettingsType.note).foregroundStyle(.secondary)
                    }
                    .accessibilityLabel("Read \(file.names[0]) as \(file.shape)")
                }
            }
            .modifier(SurfaceRows())
        } header: {
            GroupHeading(title: "Well-known files", explain: "Read by name in any folder, ignoring case.")
        }
        Section {
            Group {
                if entries.isEmpty {
                    Text(hasConfig ? "No formats of its own." : "No .spacecommand.toml yet. + adds one.")
                        .foregroundStyle(.secondary)
                } else {
                    CappedList(maxHeight: 220) {
                        ForEach(entries.indices, id: \.self) { index in
                            formatRow(entries[index], selected: selection == index)
                                .contentShape(Rectangle())
                                .onTapGesture { selection = index }
                        }
                    }
                }
            }
            .modifier(SurfaceRows())
        } header: { Group {
            VStack(alignment: .leading, spacing: SettingsType.scaled(3)) {
            HStack {
                Text("Your formats")
                Spacer()
                if library.roots.count > 1 {
                    Picker("Folder", selection: Binding(get: { root?.id }, set: { folder = $0; selection = nil })) {
                        ForEach(library.roots) { Text(abbreviated($0.info.url)).tag(RootID?.some($0.id)) }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 260)
                } else if let root {
                    Text(abbreviated(root.info.url)).font(SettingsType.mono).fontWeight(.regular)
                        .lineLimit(1).truncationMode(.middle)
                }
            }
            GroupExplanation("Tried before the well-known files, in this order.")
            }
        }.font(SettingsType.header)
        } footer: { Group {
            VStack(alignment: .leading, spacing: 8) {
                PlusMinus(add: { adding = true }, remove: remove, canRemove: selection != nil)
                if let refusal { Text(refusal).foregroundStyle(Palette.terracotta) }
            }
        }.font(SettingsType.note)
        }
        .sheet(isPresented: $adding) {
            if let root {
                AddFormatSheet(root: root, paths: paths[root.id] ?? [], creates: !hasConfig) { glob, shape, kind in
                    adding = false
                    change(.add(glob: glob, shape: shape, kind: kind))
                } cancel: { adding = false }
            }
        }
        .task(id: "\(library.reads) \(root?.id ?? "")") { await load() }
        .onAppear {
            if folder == nil { folder = folderInView() }
        }
    }

    /// "Plan: phases and their items · also …", or how it reads off. No
    /// file counts (question 174).
    private func wellKnownNote(_ file: WellKnownFile) -> String {
        guard !prefs.wellKnownOff.contains(file) else { return "Read as a plain note." }
        let also = file.names.count > 1 ? " · also " + file.names.dropFirst().joined(separator: ", ") : ""
        return "\(file.shape)\(also)"
    }

    @ViewBuilder private func formatRow(_ entry: RootConfig.TaskEntry, selected: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.glob ?? "(no glob)").font(SettingsType.mono)
                if let problem = entry.problem {
                    Text("\(problem.prefix(1).uppercased() + problem.dropFirst()) · line \(entry.problemLine + 1)")
                        .font(SettingsType.note)
                        .foregroundStyle(Palette.terracotta)
                } else {
                    Text(note(entry)).font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if entry.needsShape {
                Menu("Read as…") {
                    ForEach(Self.shapes, id: \.shape) { choice in
                        Button(choice.title) { change(.readAs(choice.shape, entry)) }
                    }
                }
                .fixedSize()
            } else if entry.pattern != nil || entry.problem != nil {
                Button("Edit in File…") { openEntry(entry) }
                    .help("Open this entry in the folder's settings file")
            }
        }
        .selectableRow(selected)
    }

    /// "Checkbox list · Tasks", or "Custom pattern".
    private func note(_ entry: RootConfig.TaskEntry) -> String {
        guard let format = entry.format else { return "" }
        switch format.reader {
        case .pattern: return "Custom pattern"
        case .shape(let shape):
            let title = Self.shapes.first { $0.shape == shape }?.title ?? shape.rawValue
            return "\(title) · \(Self.kinds.first { $0.kind == format.kind }?.title ?? "Tasks")"
        }
    }

    static let shapes: [(shape: TaskShape, title: String)] =
        [(.checkboxList, "Checkbox list"), (.headerReport, "Header report"), (.taggedLines, "Tagged lines"), (.plan, "Plan")]
    static let kinds: [(kind: ItemKind, title: String)] =
        [(.todo, "Tasks"), (.idea, "Ideas"), (.principle, "Principles"), (.bug, "Bugs")]


    private func load() async {
        var found: [RootID: [String]] = [:]
        for root in library.roots { found[root.id] = await library.paths(in: root.id) }
        paths = found
        guard let root else { return entries = [] }
        let text = try? String(contentsOf: Library.configURL(of: root.info.url), encoding: .utf8)
        hasConfig = text != nil
        entries = text.map { RootConfig(toml: $0).taskEntries } ?? []
        if let selected = selection, !entries.indices.contains(selected) { selection = nil }
    }

    private func openEntry(_ entry: RootConfig.TaskEntry) {
        guard let root else { return }
        openAt(Library.configURL(of: root.info.url), entry.problemLine + 1)
    }

    private func remove() {
        guard let selection, entries.indices.contains(selection) else { return }
        change(.remove(entries[selection]))
        self.selection = nil
    }

    private func change(_ edit: Library.FormatEdit) {
        guard let root else { return }
        Task {
            let refused = await library.editFormats(root, edit)
            refusal = refused.flatMap { RefusalText($0, rootName: { _ in root.info.name })?.message }
        }
    }
}

/// + under Your formats: the files a format takes, how they're read, and
/// what their items are, with what it matches as you type.
struct AddFormatSheet: View {
    let root: Library.Root
    let paths: [String]
    let creates: Bool
    let add: (String, TaskShape, ItemKind) -> Void
    let cancel: () -> Void
    @State private var glob: String
    @State private var shape = TaskShape.checkboxList
    @State private var kind = ItemKind.todo

    init(root: Library.Root, paths: [String], creates: Bool, glob: String = "",
         add: @escaping (String, TaskShape, ItemKind) -> Void, cancel: @escaping () -> Void) {
        self.root = root
        self.paths = paths
        self.creates = creates
        self.add = add
        self.cancel = cancel
        _glob = State(initialValue: glob)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // The folder on one line, as Folders shows it.
            HStack(spacing: 4) {
                Text("Add a task format to").fixedSize()
                Text(abbreviated(root.info.url)).font(SettingsType.note).lineLimit(1).truncationMode(.middle)
            }
            .font(SettingsType.header)
            Form {
                LabeledContent("Files") {
                    TextField("Files", text: $glob, prompt: Text("notes/*.txt"))
                        .labelsHidden()
                        .font(SettingsType.mono)
                }
                Text(matchNote).font(SettingsType.note).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Picker("Read as", selection: $shape) {
                    ForEach(TaskFilesSections.shapes, id: \.shape) { Text($0.title).tag($0.shape) }
                }
                Picker("Items are", selection: $kind) {
                    ForEach(TaskFilesSections.kinds, id: \.kind) { Text($0.title).tag($0.kind) }
                }
            }
            .formStyle(.columns)
            if creates {
                HStack(spacing: 4) {
                    Text("Creates").fixedSize()
                    Text(abbreviated(root.info.url) + "/.spacecommand.toml.").font(SettingsType.note).lineLimit(1).truncationMode(.middle)
                }
                .font(SettingsType.note)
                .foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: cancel).keyboardShortcut(.cancelAction)
                    .help("Don't add the format (Esc)")
                Button("Add Format") { add(glob.trimmingCharacters(in: .whitespaces), shape, kind) }
                    .help("Add this format (Return)")
                    .keyboardShortcut(.defaultAction)
                    .disabled(glob.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 440)
        .presentationBackground(Palette.base)
    }

    /// "Matches a.txt, b.txt, c.txt, …": the names, no count (question 174).
    private var matchNote: String {
        let pattern = glob.trimmingCharacters(in: .whitespaces)
        guard !pattern.isEmpty else { return "A pattern like notes/*.txt or todo.txt. One with no / matches that name in any folder." }
        let found = paths.filter(Glob(pattern).matches)
        guard !found.isEmpty else { return "Matches no files yet" }
        return "Matches " + found.prefix(3).joined(separator: ", ") + (found.count > 3 ? ", …" : "")
    }
}
