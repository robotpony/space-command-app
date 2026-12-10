import AppKit
import ImageIO
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI
import UniformTypeIdentifiers

/// Add as Item, in the edit card: "New task in space-command › TODO.md ▾",
/// the line, where it goes, then Task | Idea on the foot's left, Cancel and
/// Add Task (docs/design/tasks.md, Inline edits share one card).
struct CaptureForm: View {
    let entry: ClipboardController.Entry
    let clipboard: ClipboardController
    @State private var text = ""
    @State private var idea = false
    @State private var file: RootPath?
    @State private var anchor = MenuAnchor()

    var body: some View {
        let files = clipboard.targetFiles(project: entry.project)
        let target = file ?? files.first
        let name = target.map { ($0.path as NSString).lastPathComponent } ?? ""
        EditCard(action: idea ? "New idea in" : "New task in",
                 destination: target.map(destination) ?? Text("No task files yet"),
                 choose: files.count > 1 ? { menu(files, current: target).popUp(below: $0) } : nil,
                 chooseHelp: "Choose the file to add it to", anchor: anchor,
                 note: target == nil ? nil : Text("Goes at the top of \(name) as \(idea ? "an idea" : "a task"). The copy stays."),
                 verb: idea ? "Add Idea" : "Add Task", canSubmit: target != nil && NewTask.line(text) != nil,
                 cancel: { clipboard.capturing = nil }, submit: add,
                 field: AnyView(CardField(text: $text, placeholder: "Item text", label: idea ? "New idea" : "New task",
                                          onSubmit: { _ in add() }, onCancel: { clipboard.capturing = nil })),
                 choice: AnyView(Picker("Kind", selection: $idea) {
                     Text("Task").tag(false)
                     Text("Idea").tag(true)
                 }
                 .pickerStyle(.segmented)
                 .labelsHidden()
                 .fixedSize()))
            .padding(-EditCard.Metrics.margin.leading)
            .onAppear {
                // One line, without Markdown's marks; runs of spaces, from
                // blank lines that held some, become one.
                text = ClipTransform.plain.apply(to: clipboard.result(entry)).replacing(/\s+/, with: " ")
                    .trimmingCharacters(in: .whitespaces)
            }
    }

    /// "space-command › TODO.md": the folder, then the file in mono.
    private func destination(_ file: RootPath) -> Text {
        let label = clipboard.label(file)
        let path = file.path
        let folder = label.count > path.count ? String(label.dropLast(path.count + 1)) : ""
        return Text("\(folder.isEmpty ? "" : folder + " › ")\(Text(path).font(Typeface.code(byMeta: true)))")
    }

    private func menu(_ files: [RootPath], current: RootPath?) -> NSMenu {
        let menu = NSMenu()
        for candidate in files {
            let item = ClosureMenuItem(title: clipboard.label(candidate)) { file = candidate }
            item.attributedTitle = NSAttributedString(string: clipboard.label(candidate),
                                                      attributes: [.font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)])
            item.state = candidate == current ? .on : .off
            menu.addItem(item)
        }
        return menu
    }

    private func add() {
        guard let target = file ?? clipboard.targetFiles(project: entry.project).first else { return }
        clipboard.add(text, idea: idea, to: target, from: entry)
    }
}

/// Save as Reference, in the edit card: "Save in space-command ›
/// REFERENCE.md", a title (the copy's first line, to edit, or "Agent map"),
/// what it adds, then Cancel and Save. A project scope saves to the
/// project's reference file; All copies to a granted folder's, which the
/// destination picks when there are several. Asks on the card's foot
/// before making the file, as Add Task asks before making TODO.md.
struct SaveForm: View {
    let entry: ClipboardController.Entry
    let clipboard: ClipboardController
    let tasks: TasksController
    let scope: RootPath?
    @State private var title = ""
    @State private var chosen: RootID?

    private var roots: [Library.Root] { clipboard.library.roots }

    /// Where it goes: the project in view, or All copies' folder, the one
    /// picked here first.
    private var place: RootPath? {
        scope ?? chosen.map { RootPath(root: $0, path: "") } ?? clipboard.allCopiesPlace
    }

    /// The place's name, for the create prompt.
    private var name: String {
        guard let place else { return "" }
        if scope != nil {
            return tasks.projectScopeNames.first { name in
                if case .project(let ref)? = tasks.scope(named: name) { ref == place } else { false }
            } ?? "This project"
        }
        return roots.first { $0.id == place.root }.map { WelcomeView.abbreviated($0.info.url) } ?? "This folder"
    }

    var body: some View {
        let file = place.map(clipboard.referenceFile)
        let fileName = file.map { ($0.path as NSString).lastPathComponent } ?? Preferences.shared.referencesName
        let missing = file.map { !clipboard.exists($0) } ?? false
        let heading = title.trimmingCharacters(in: .whitespaces)
        EditCard(action: "Save in", destination: destination(file),
                 choose: scope == nil && roots.count > 1 ? { folderMenu().popUp(below: $0) } : nil,
                 chooseHelp: "Choose the folder; All copies remembers it",
                 note: missing ? Text("\(name) has no \(fileName). Create it, with this item?")
                     : Text("Adds it as \(Text("## " + (heading.isEmpty ? "…" : heading)).font(Typeface.code(byMeta: true))) at the end of \(fileName), listed under Saved. The copy stays."),
                 verb: missing ? "Create \(fileName)" : "Save", canSubmit: place != nil && !heading.isEmpty,
                 cancel: { clipboard.saving = nil }, submit: save,
                 field: AnyView(CardField(text: $title, placeholder: "Title", label: "Reference title",
                                          onSubmit: { _ in save() }, onCancel: { clipboard.saving = nil })))
            .padding(-EditCard.Metrics.margin.leading)
            .onAppear {
                title = entry.agents != nil ? "Agent map" : ReferenceFile.defaultTitle(for: clipboard.result(entry))
            }
    }

    /// "space-command › REFERENCE.md", the file in mono; in All copies, the
    /// folder's path, or "Choose a folder" until there's one.
    private func destination(_ file: RootPath?) -> Text {
        guard let file else { return Text("Choose a folder").foregroundColor(Palette.sage) }
        let name = (file.path as NSString).lastPathComponent
        let folder = scope != nil ? self.name
            : roots.first { $0.id == file.root }.map { WelcomeView.abbreviated($0.info.url) } ?? ""
        let within = (file.path as NSString).deletingLastPathComponent
        return Text("\(folder)\(within.isEmpty || scope != nil ? "" : "/" + within) › \(Text(name).font(Typeface.code(byMeta: true)))")
    }

    private func folderMenu() -> NSMenu {
        let menu = NSMenu()
        for root in roots {
            let item = ClosureMenuItem(title: WelcomeView.abbreviated(root.info.url)) { chosen = root.id }
            item.state = place?.root == root.id ? .on : .off
            menu.addItem(item)
        }
        return menu
    }

    private func save() {
        guard let place else { return }
        clipboard.save(title: title, from: entry, to: place, allCopies: scope == nil)
    }
}

/// A project's saved references, the Clipboard tab's Saved choice: each
/// item's title over its first line. A click copies it; the → opens the file.
struct SavedCard: View {
    let project: RootPath
    /// What the choice and search leave.
    let items: [ReferenceFile.Item]
    /// All copies' card: the granted folder's file, its copies filed under nothing.
    var allCopies = false
    let clipboard: ClipboardController
    let tasks: TasksController

    var body: some View {
        let file = clipboard.referenceFile(for: project)
        VStack(alignment: .leading, spacing: 0) {
            ItemSection(title: "Saved", source: file.path, onOpenSource: { tasks.open(file) }) {
                ForEach(items, id: \.line) { item in
                    SavedRow(item: item, copied: clipboard.isCopied(item, in: project)) {
                        clipboard.copy(item, from: project, allCopies: allCopies)
                    }
                }
            }
            .padding(EdgeInsets(top: 8, leading: 12, bottom: 10, trailing: 12))
        }
        .background(Palette.surface, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.edge))
    }

    /// Search on Saved: every word in the item's title or text.
    static func matches(_ item: ReferenceFile.Item, _ query: String) -> Bool {
        let text = (item.title + "\n" + item.text).lowercased()
        return query.lowercased().split(whereSeparator: \.isWhitespace).allSatisfy { text.contains($0) }
    }
}

struct SavedRow: View {
    let item: ReferenceFile.Item
    let copied: Bool
    let copy: () -> Void
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.title)
                .font(Typeface.body())
                .foregroundStyle(Palette.text)
            // A map reads as what it holds, as its tile does.
            Text(copied ? "Copied" : AgentMap.parse(item.text)?.summary ?? item.text.split(whereSeparator: \.isNewline).first { !$0.allSatisfy(\.isWhitespace) }.map(String.init) ?? "")
                .font(Typeface.meta())
                .foregroundStyle(copied ? Palette.moss : Palette.faint)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 5)
        .padding(.horizontal, 4)
        .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 7))
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .onTapGesture(perform: copy)
        .help("Copy")
        .accessibilityAddTraits(.isButton)
    }
}
