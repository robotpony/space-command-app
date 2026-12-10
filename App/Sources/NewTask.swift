import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The + at the end of a group or phase line: Dim, its glyph drawn at 12 pt in a
/// 24×24 hit area that lines up with the sections' →.
struct AddTaskButton: View {
    let group: String
    let open: Bool
    /// Its tooltip, where it doesn't add a task: "New Post in …".
    var help: String?
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Plus()
                .stroke(style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                .frame(width: 12, height: 12)
                .foregroundStyle(open || hovering ? Palette.text : Palette.dim)
                .frame(width: 24, height: 24)
                .background(open || hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.vertical, -6)
        .onHover { hovering = $0 }
        .help(help ?? "New Task in \(group)")
        .accessibilityLabel(help ?? "New Task in \(group)")
    }

    private struct Plus: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}

/// A new task at the top of its group, in the edit card (docs/design/tasks.md,
/// Inline edits share one card): "New task in PLAN.md › Methods ▾", the
/// field, where it goes, then Cancel and Add Task. Return writes it and
/// closes the card, ⌘Return writes it and starts the next, Esc cancels. A
/// click on the destination lists the top of the file, its `##` sections
/// and the group's other files; another file is for this one task, and a
/// section is remembered for the file. A file that isn't there yet is made
/// only once you say so, on the card's foot.
struct NewTaskRow: View {
    let group: TaskList.Group
    let target: TasksController.NewTaskTarget
    let tasks: TasksController
    /// Add Task Here's section.
    let here: TaskList.Section?
    /// A plan phase's +: the phase, by name, whose `##` section it starts on.
    var phase: String?
    @State private var text = ""
    /// Another file, for the next task only.
    @State private var picked: RootPath?
    /// The file's `##` sections, read when the file is picked. A tagged
    /// `###` comes only from Add Task Here, and is offered beside them.
    @State private var sections: [String] = []
    @State private var placement: NewTask.Placement = .top
    @State private var anchor = MenuAnchor()
    /// The line waiting on "has no TODO.md. Create it?"
    @State private var asking: String?
    @State private var refusal: RefusalText?
    /// Bumped to give the field the keyboard.
    @State private var focus = 0
    /// ⌘Return: the next row opens once this task is written.
    @State private var again = false

    private var file: RootPath { picked ?? target.file }

    var body: some View {
        EditCard(action: "New task in", destination: destination,
                 choose: canChoose ? { choiceMenu().popUp(below: $0) } : nil, anchor: anchor,
                 note: note, verb: asking == nil ? "Add Task" : "Create \(target.name)",
                 verbHelp: asking == nil ? "Add Task (Return); ⌘Return adds another" : nil,
                 canSubmit: asking != nil || NewTask.line(text) != nil, refusal: refusal?.message,
                 cancel: { if asking != nil { asking = nil; focus += 1 } else { _ = tasks.stopAdding() } },
                 submit: { if let asking { write(asking, to: target.file, creating: true) } else { again = false; submit() } },
                 field: AnyView(CardField(text: $text, placeholder: "New task", focus: focus, label: "New task in \(group.title)",
                                          onSubmit: { again in self.again = again; submit() },
                                          onCancel: { _ = tasks.stopAdding() })
                     .onChange(of: text) { asking = nil; refusal = nil }),
                 choice: asking != nil && !others.isEmpty ? AnyView(Button("Choose Another File…") {
                     asking = nil
                     if let view = anchor.view { choiceMenu().popUp(below: view) }
                 }
                 .buttonStyle(.plain)
                 .font(Typeface.control())
                 .foregroundStyle(Palette.dim)
                 .help("Add the task to another file")) : nil)
            .padding(.horizontal, 8)
            .onAppear {
                if let here, here.file != target.file { picked = here.file }
            }
            .task(id: file) { readSections() }
    }

    /// Where it goes, the card's control: "PLAN.md › Methods", the file in mono.
    private var destination: Text {
        let section = placement == .top && sections.isEmpty ? "" : " › " + label(placement)
        return Text("\(Text(name(of: file)).font(Typeface.code(byMeta: true)))\(section)")
    }

    /// What's written and where, or the ask when the file isn't there yet.
    private var note: Text {
        if asking != nil { return Text("\(group.title) has no \(target.name). Create it, with this task?") }
        let ahead = switch placement {
        case .top where !sections.isEmpty: "Goes after the open tasks above the first section."
        case .top: "Goes after the file's last open task."
        case .section(let name): "Goes after \(name)'s last open task."
        case .heading: "Goes after \(label(placement))'s last open task."
        }
        return Text(ahead)
    }

    /// Top of file and the file's sections, then the group's files, the
    /// place and the file in use checked.
    private func choiceMenu() -> NSMenu {
        let menu = NSMenu()
        if !places.isEmpty {
            for option in [NewTask.Placement.top] + places {
                let item = ClosureMenuItem(title: label(option)) {
                    placement = option
                    focus += 1
                }
                item.state = option == placement ? .on : .off
                menu.addItem(item)
            }
        }
        let files = [target.file] + others
        if !places.isEmpty, files.count > 1 { menu.addItem(.separator()) }
        if files.count > 1 || places.isEmpty {
            for choice in files {
                let item = ClosureMenuItem(title: name(of: choice)) {
                    picked = choice == target.file ? nil : choice
                    focus += 1
                }
                // In mono, as the chip and the section headings show a file.
                item.attributedTitle = NSAttributedString(string: name(of: choice),
                                                          attributes: [.font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)])
                item.state = choice == file ? .on : .off
                menu.addItem(item)
            }
        }
        return menu
    }

    private var canChoose: Bool { !places.isEmpty || !others.isEmpty || picked != nil }

    /// Add Task Here's tagged heading, when it's in the file being written.
    private var hereHeading: NewTask.Placement? {
        guard let here, here.file == file, let heading = here.heading else { return nil }
        return .heading(line: heading.item.line, text: heading.item.text)
    }

    /// The places in the file besides the top.
    private var places: [NewTask.Placement] {
        (hereHeading.map { [$0] } ?? []) + sections.map { .section($0) }
    }

    private var others: [RootPath] {
        tasks.taskFiles(group).filter { $0 != target.file }
    }

    private func label(_ placement: NewTask.Placement) -> String {
        switch placement {
        case .top: return sections.isEmpty ? "Not in a section" : "Top of file"
        case .section(let name): return name
        // The heading's label without its tags: "Methods", not "Methods #todo".
        case .heading:
            let title = here?.title ?? ""
            let words = title.split(separator: " ").filter { !($0.hasPrefix("#") && $0.count > 1) }
            return words.isEmpty ? title : words.joined(separator: " ")
        }
    }

    /// The path within the group's folder.
    private func name(of file: RootPath) -> String {
        guard let folder = group.project ?? group.folder, !folder.path.isEmpty,
              file.root == folder.root, file.path.hasPrefix(folder.path + "/") else { return file.path }
        return String(file.path.dropFirst(folder.path.count + 1))
    }

    /// The picked file's sections, and where to start: Add Task Here's
    /// section, else the one last used in the file, else the top.
    private func readSections() {
        let contents = tasks.url(of: file).flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        sections = contents.map(NewTask.sections) ?? []
        let start: NewTask.Placement = if let hereHeading {
            hereHeading
        } else if let phase, let here, here.file == file,
                  let section = contents.flatMap({ NewTask.section(forPhase: phase, in: $0) }) {
            .section(section)
        } else if let here, here.file == file, sections.contains(here.title) {
            .section(here.title)
        } else {
            tasks.lastPlacement(file)
        }
        placement = if case .section(let name) = start, !sections.contains(name) { .top } else { start }
    }

    /// Under a tagged heading the line needs no `#todo`: the heading has it.
    private var isHeading: Bool {
        if case .heading = placement { true } else { false }
    }

    private func submit() {
        guard let line = NewTask.line(text, tagged: !isHeading) else { return }
        if file == target.file, !target.exists {
            asking = line
            return
        }
        write(line, to: file, creating: false)
    }

    private func write(_ line: String, to file: RootPath, creating: Bool) {
        let placement = sections.isEmpty && !isHeading ? nil : placement
        let named = placement.flatMap { $0 == .top ? nil : label($0) }
        Task {
            if let refused = await tasks.addTask(line, to: file, at: placement, named: named, creating: creating) {
                refusal = refused
            } else if !again {
                // Return: written, so the row's done.
                _ = tasks.stopAdding()
                return
            } else {
                text = ""
                asking = nil
                refusal = nil
                if picked != nil { picked = nil } else { readSections() }
            }
            focus += 1
        }
    }
}

/// A file a write left half done: "TODO.md may be half-written", with
/// Open, Keep File and Restore Original.
struct InterruptedCard: View {
    let write: InterruptedWrite
    let tasks: TasksController

    var body: some View {
        let name = (write.file.path as NSString).lastPathComponent
        VStack(alignment: .leading, spacing: 6) {
            Text("\(name) may be half-written")
                .font(Typeface.body(.semibold))
                .foregroundStyle(Palette.terracotta)
            // Keep File is the primary: Restore Original throws away what's
            // in the file now, and a destructive choice is never the primary.
            ChoiceRow(choices: [Choice(title: "Open \(name)") { tasks.open(write.file) },
                                Choice(title: "Restore Original", help: "Put the file back as it was before the write") { tasks.resolveInterrupted(write, restore: true) },
                                Choice(title: "Keep File", help: "Keep the file as it is now") { tasks.resolveInterrupted(write, restore: false) }])
        }
        .padding(12)
        .background(Palette.surface, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.terracotta.opacity(0.6)))
    }
}

/// "3 tasks are in tests/. Ignore test folders?", once per project.
/// Nothing is left out until you say so.
struct TestFoldersCard: View {
    let suggestion: TestFolderSuggestion
    let tasks: TasksController

    var body: some View {
        let folders = ListFormatter.localizedString(byJoining: suggestion.folders.map { $0 + "/" })
        let count = suggestion.count == 1 ? "1 task is" : "\(suggestion.count) tasks are"
        VStack(alignment: .leading, spacing: 4) {
            let kinds = suggestion.hasTests && suggestion.hasExamples ? "test and example"
                : suggestion.hasExamples ? "example" : "test"
            SuggestionCard(text: .suggestion("**\(count) in \(folders)**. Ignore \(kinds) folders?"),
                           why: "Test fixtures and example sites often hold tagged lines that look like real notes. "
                               + "Ignore adds \(folders) to this project's .spacecommand.toml ignored paths.",
                           choices: [Choice(title: "Not Now") { tasks.library.dismissTestFolders(suggestion.project) },
                                     Choice(title: "Ignore", help: "Add these folders to the project's ignored paths") { tasks.ignore(suggestion) }])
            if let refusal = tasks.testFoldersRefusal {
                Text(refusal.message)
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.terracotta)
                    .padding(.horizontal, 12)
            }
        }
    }
}

/// A quiet line when there's nothing to show, with a way forward if there is one.
struct EmptyNote: View {
    let text: String
    var action: (title: String, run: () -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text)
                .font(Typeface.prose())
                .foregroundStyle(Palette.faint)
            if let action {
                Button(action.title, action: action.run)
                    .buttonStyle(.plain)
                    .font(Typeface.control())
                    .foregroundStyle(Palette.sage)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension IndexedItem {
    /// Unique in a section, which can gather several files ("Tagged #app").
    var rowID: String { "\(root)/\(item.path)#\(item.line)" }
}
