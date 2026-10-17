import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The Tasks tab's actions and what it remembers while you're in it: items
/// finished here (they stay until you leave), refusals on rows, and a focus
/// move waiting to be confirmed. Everything is written through the Writer.
@MainActor @Observable
final class TasksController {
    let library: Library
    let opener: Opener

    /// Finished while the view has been open; cleared when you leave it.
    private(set) var finished: Set<TaskList.Key> = []
    /// One refusal at a time, on its row; cleared by the next action.
    private(set) var refusal: (key: TaskList.Key, text: RefusalText)?
    /// The item that would take focus, waiting for Move Focus.
    private(set) var confirmingFocus: TaskList.Key?

    init(library: Library, opener: Opener) {
        self.library = library
        self.opener = opener
    }

    /// Leaving the view: tab, scope, or the panel going away.
    func leave() {
        finished = []
        refusal = nil
        confirmingFocus = nil
    }

    func list(_ scope: TaskList.Scope) -> TaskList? {
        library.snapshot.map { TaskList.build($0, scope: scope, keep: finished) }
    }

    /// The title's scope by name: All tasks or a project. nil for Today,
    /// which comes in step 2.
    func scope(named name: String) -> TaskList.Scope? {
        if name == "All tasks" { return .all }
        return library.snapshot.flatMap { snapshot in
            TaskList.projects(in: snapshot).first { $0.project.name == name }
        }.map { .project($0.ref) }
    }

    /// The scope menu's projects.
    var projectNames: [String] {
        library.snapshot.map { TaskList.projects(in: $0).map(\.project.name) } ?? []
    }

    /// The rows in view, for placing an undo's refusal.
    func visibleRows(in scope: TaskList.Scope?) -> [IndexedItem] {
        guard let scope, let list = list(scope) else { return [] }
        return (list.focus.map { [$0] } ?? []) + list.groups.flatMap { $0.sections.flatMap(\.rows) }
    }

    // MARK: Actions

    func toggle(_ item: IndexedItem) {
        let key = TaskList.Key(item)
        if item.item.isDone {
            finished.remove(key)
            write("Reopen", item, .reopen)
        } else {
            finished.insert(key)
            write("Complete", item, .complete) { [weak self] in self?.finished.remove(key) }
        }
    }

    func setPriority(_ item: IndexedItem, _ priority: Priority?) {
        write("Set Priority", item, .setPriority(priority))
    }

    func snooze(_ item: IndexedItem) {
        write("Snooze", item, .snooze)
    }

    /// Focus asks first when it would replace another item's.
    func focus(_ item: IndexedItem, replacing current: IndexedItem?) {
        guard let current, TaskList.Key(current) != TaskList.Key(item) else {
            return write("Focus", item, .focus)
        }
        refusal = nil
        confirmingFocus = TaskList.Key(item)
    }

    func cancelFocus() {
        confirmingFocus = nil
    }

    /// Unfocus and focus as one change, so ⌘Z takes back both.
    func moveFocus(to item: IndexedItem, from current: IndexedItem) {
        confirmingFocus = nil
        perform("Move Focus", key: TaskList.Key(item), [
            .item(current.item, in: current.root, .unfocus),
            .item(item.item, in: item.root, .focus),
        ])
    }

    func unfocus(_ item: IndexedItem) {
        write("Remove Focus", item, .unfocus)
    }

    /// ⌘Z. A refusal shows on a row from the file it would have changed,
    /// when one is in view; otherwise, and with nothing to undo, it beeps.
    func undo(visible: [IndexedItem]) {
        refusal = nil
        Task {
            guard let refused = await library.undoLast() else { return }
            let file: RootPath? = switch refused {
            case .changedSince(let file), .missing(let file), .evicted(let file), .unreadable(let file),
                 .changedDuringWrite(let file): file
            default: nil
            }
            guard let text = RefusalText(refused, rootName: rootName),
                  let row = visible.first(where: { $0.file == file }) else { return NSSound.beep() }
            refusal = (TaskList.Key(row), text)
        }
    }

    func open(_ item: IndexedItem) {
        opener.open(item.file, line: item.item.lineNumber)
    }

    func open(_ file: RootPath) {
        opener.open(file)
    }

    func url(of file: RootPath) -> URL? {
        library.url(of: file.root).map { $0.appending(path: file.path) }
    }

    func resolveInterrupted(_ write: InterruptedWrite, restore: Bool) {
        Task { _ = await library.resolveInterrupted(write.id, restore: restore) }
    }

    private func write(_ label: String, _ item: IndexedItem, _ mutation: Mutation, onRefusal: (() -> Void)? = nil) {
        perform(label, key: TaskList.Key(item), [.item(item.item, in: item.root, mutation)], onRefusal: onRefusal)
    }

    private func perform(_ label: String, key: TaskList.Key, _ changes: [FileChange], onRefusal: (() -> Void)? = nil) {
        refusal = nil
        confirmingFocus = nil
        Task {
            guard let refused = await library.perform(label, changes) else { return }
            onRefusal?()
            if let text = RefusalText(refused, rootName: rootName) { refusal = (key, text) }
        }
    }

    private func rootName(_ id: RootID) -> String? {
        library.roots.first { $0.id == id }.map { ($0.info.url.path as NSString).abbreviatingWithTildeInPath }
    }
}

/// The Tasks tab: the focus card, any interrupted writes, then the scope's
/// groups by project.
struct TasksView: View {
    let state: PanelState
    let tasks: TasksController

    var body: some View {
        let library = tasks.library
        if library.roots.isEmpty, library.adding.isEmpty {
            EmptyNote(text: "Add a folder to see its tasks.", action: ("Open Settings…", state.showSettings))
        } else if let scope = scope {
            content(scope)
        } else {
            today
        }
    }

    private var scope: TaskList.Scope? {
        tasks.scope(named: state.scope(of: .tasks))
    }

    @ViewBuilder private var today: some View {
        #if DEBUG
        if SampleContent.enabled {
            ScrollView { SampleContent() }.scrollIndicators(.never)
        } else {
            EmptyNote(text: "Today comes next. Pick All tasks or a project from the title.")
        }
        #else
        EmptyNote(text: "Today comes next. Pick All tasks or a project from the title.")
        #endif
    }

    @ViewBuilder private func content(_ scope: TaskList.Scope) -> some View {
        if let list = tasks.list(scope) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let focus = list.focus {
                        FocusCard(item: focus, tasks: tasks, current: list.focus)
                    }
                    ForEach(tasks.library.interrupted, id: \.id) { write in
                        InterruptedCard(write: write, tasks: tasks)
                    }
                    if list.groups.isEmpty {
                        EmptyNote(text: "Nothing to do here.")
                    }
                    ForEach(list.groups) { group in
                        GroupCard {
                            GroupName(name: group.title, health: group.health.map(Self.colour))
                        } content: {
                            ForEach(group.sections) { section in
                                ItemSection(title: section.title, source: section.source, done: section.isDone,
                                            onOpenSource: { tasks.open(section.file) }) {
                                    ForEach(section.rows, id: \.item.line) { item in
                                        TaskRow(item: item, tasks: tasks, focus: list.focus)
                                    }
                                }
                            }
                        }
                    }
                }
                // Room for the focus card's glow, which the scroll view clips.
                .padding(.vertical, 8)
            }
            .scrollIndicators(.never)
            .padding(.top, -8)
        } else {
            EmptyNote(text: "Reading your folders…")
        }
    }

    static func colour(_ tone: HealthSignal.Tone) -> Color {
        switch tone {
        case .healthy: Palette.moss
        case .attention: Palette.amber
        case .suggestion: Palette.sage
        }
    }
}

/// A row in Tasks: the box completes, a click opens the line, and the
/// right-click menu holds the rest. A refusal or a focus confirmation sits
/// under it.
private struct TaskRow: View {
    let item: IndexedItem
    let tasks: TasksController
    let focus: IndexedItem?

    var body: some View {
        let key = TaskList.Key(item)
        VStack(alignment: .leading, spacing: 4) {
            ItemRow(item: item.item, onToggle: { tasks.toggle(item) }, onOpen: { tasks.open(item) })
                .contextMenu { ItemMenu(item: item, tasks: tasks, focus: focus) }
            if let refusal = tasks.refusal, refusal.key == key {
                RefusalLine(text: refusal.text, tasks: tasks)
            }
            if tasks.confirmingFocus == key, let focus {
                FocusConfirmation(item: item, current: focus, tasks: tasks)
            }
        }
    }
}

/// The right-click menu, which also teaches what each action does.
private struct ItemMenu: View {
    let item: IndexedItem
    let tasks: TasksController
    let focus: IndexedItem?

    var body: some View {
        Button(item.item.isDone ? "Reopen" : "Complete") { tasks.toggle(item) }
        Menu("Priority") {
            ForEach(Priority.allCases, id: \.self) { priority in
                Toggle("#p\(priority.rawValue)", isOn: Binding(get: { item.item.priority == priority },
                                                               set: { _ in tasks.setPriority(item, priority) }))
            }
            Divider()
            Button("None") { tasks.setPriority(item, nil) }
                .disabled(item.item.priority == nil)
        }
        Button("Snooze") { tasks.snooze(item) }
        if item.item.isFocus {
            Button("Remove Focus") { tasks.unfocus(item) }
        } else {
            Button("Focus") { tasks.focus(item, replacing: focus) }
        }
        Divider()
        Button("Open") { tasks.open(item) }
        if let url = tasks.url(of: item.file) {
            OpenWithMenu(url: url, opener: tasks.opener)
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        }
    }
}

/// Open With: every app that can open the file, which opens it without a line.
struct OpenWithMenu: View {
    let url: URL
    let opener: Opener

    var body: some View {
        Menu("Open With") {
            ForEach(opener.apps(for: url), id: \.self) { app in
                Button(FileManager.default.displayName(atPath: app.path)) { opener.open(url, with: app) }
            }
        }
    }
}

/// The focus item, first under the header, on a raised card with a Leaf
/// edge. A click shows where it lives; the box completes it.
private struct FocusCard: View {
    let item: IndexedItem
    let tasks: TasksController
    let current: IndexedItem?
    @State private var revealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 8) {
                ItemMarker(kind: item.item.kind, done: item.item.isDone, onToggle: { tasks.toggle(item) })
                    .frame(width: 18, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    TaggedText(text: item.item.displayText, done: item.item.isDone, weight: .semibold)
                    if revealed {
                        Button("\(projectName) · \(item.item.path):\(item.item.lineNumber)") { tasks.open(item) }
                            .buttonStyle(.plain)
                            .font(Typeface.ui(10.5))
                            .foregroundStyle(Palette.dim)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
                .onTapGesture { withAnimation(.snappy(duration: 0.2)) { revealed.toggle() } }
            }
            if let refusal = tasks.refusal, refusal.key == TaskList.Key(item) {
                RefusalLine(text: refusal.text, tasks: tasks)
            }
        }
        .padding(12)
        .background(Palette.raised, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.leaf.opacity(0.7), lineWidth: 1.5))
        .shadow(color: Palette.leaf.opacity(0.18), radius: 8)
        .contextMenu { ItemMenu(item: item, tasks: tasks, focus: current) }
    }

    private var projectName: String {
        guard let project = item.project, let info = tasks.library.snapshot?.project(project) else {
            return tasks.library.roots.first { $0.id == item.root }?.info.name ?? ""
        }
        return info.project.name
    }
}

/// Moving focus asks first and names the item it replaces.
private struct FocusConfirmation: View {
    let item: IndexedItem
    let current: IndexedItem
    let tasks: TasksController

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Replaces \(Text(current.item.anchor.text).fontWeight(.semibold)) as the focus.")
                .font(Typeface.ui(11.5))
                .foregroundStyle(Palette.dim)
            ChoiceRow(choices: [Choice(title: "Cancel") { tasks.cancelFocus() },
                                Choice(title: "Move Focus") { tasks.moveFocus(to: item, from: current) }])
        }
        .padding(.leading, 30)
        .padding(.bottom, 4)
    }
}

/// A refused write on its row, in Terracotta, with Open when it helps.
private struct RefusalLine: View {
    let text: RefusalText
    let tasks: TasksController

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text.message)
                .font(Typeface.ui(11.5))
                .foregroundStyle(Palette.terracotta)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = text.detail {
                Text(detail).font(Typeface.ui(10.5)).foregroundStyle(Palette.dim)
            }
            if let file = text.open {
                ChoiceRow(choices: [Choice(title: "Open \((file.path as NSString).lastPathComponent)") { tasks.open(file) }])
            }
        }
        .padding(.leading, 30)
        .padding(.bottom, 4)
    }
}

/// A file a write left half done: "TODO.md may be half-written", with
/// Open, Keep File and Restore Original.
private struct InterruptedCard: View {
    let write: InterruptedWrite
    let tasks: TasksController

    var body: some View {
        let name = (write.file.path as NSString).lastPathComponent
        VStack(alignment: .leading, spacing: 6) {
            Text("\(name) may be half-written")
                .font(Typeface.ui(13, weight: .semibold))
                .foregroundStyle(Palette.terracotta)
            ChoiceRow(choices: [Choice(title: "Open \(name)") { tasks.open(write.file) },
                                Choice(title: "Keep File") { tasks.resolveInterrupted(write, restore: false) },
                                Choice(title: "Restore Original") { tasks.resolveInterrupted(write, restore: true) }])
        }
        .padding(12)
        .background(Palette.surface, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.terracotta.opacity(0.6)))
    }
}

/// A quiet line when there's nothing to show, with a way forward if there is one.
struct EmptyNote: View {
    let text: String
    var action: (title: String, run: () -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text)
                .font(Typeface.ui(12))
                .foregroundStyle(Palette.faint)
            if let action {
                Button(action.title, action: action.run)
                    .buttonStyle(.plain)
                    .font(Typeface.ui(12, weight: .semibold))
                    .foregroundStyle(Palette.sage)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
