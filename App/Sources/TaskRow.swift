import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The list on screen, shared by its rows (`TasksController.shown`).
final class ShownList {
    let list: TaskList
    private let groups: [String: TaskList.Group]

    init(_ list: TaskList) {
        self.list = list
        groups = Dictionary((list.groups + [list.p0Group]).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func group(_ id: String) -> TaskList.Group? { groups[id] }
}

/// A row in Tasks: the box completes, a click selects the row and shows its
/// actions (a finished row opens instead), and the right-click menu holds
/// the rest. While picking a focus, a click on the row picks it; the box
/// still completes. A refusal or a focus confirmation sits under it.
/// Checking off its group's focus offers the next one.
struct TaskRow: View {
    let item: IndexedItem
    let tasks: TasksController
    /// The list, and the id of the group it's in: one reference, not the
    /// whole list, for SwiftUI to compare.
    let shown: ShownList
    let groupID: String
    /// Picked with the arrow keys.
    var selected = false
    /// Its file, under it, in a section gathering several ("Tagged #app").
    var source: String?

    private var list: TaskList { shown.list }
    /// The group it's drawn in, which selection tells apart.
    private var row: TaskList.Group {
        guard let group = shown.group(groupID) else {
            // Rows are made from the list's own groups; the p0 card keeps
            // a row on screen rather than crashing if that ever changes.
            assertionFailure("Row's group \(groupID) isn't in its list")
            return list.p0Group
        }
        return group
    }
    /// The group it acts in: its own, or for a row on the p0 card, the
    /// item's row's group, so the card's row does what that row does.
    private var group: TaskList.Group { tasks.home(of: item, in: row, of: list) }
    /// On the p0 card, away from its project: where it lives shows once
    /// it's opened.
    private var onCard: Bool { groupID == TaskList.p0GroupID }

    /// The one on its group's card.
    private var focus: IndexedItem? { group.focus }
    /// Only search lists a snoozed row, which reads as set aside.
    private var snoozed: Bool { item.item.isSnoozed }

    /// Snooze, with its menu of lengths, or Unsnooze once it's snoozed.
    private var snoozeChoice: [Choice] {
        guard let title = tasks.snoozeTitle(item) else { return [] }
        guard title == "Snooze" else { return [Choice(title: title, help: "\(title) (S)") { tasks.unsnooze(item) }] }
        return [Choice(title: title, action: {}, help: "Snooze until a day (S snoozes for \(Preferences.shared.snoozeFor.title.lowercased()))",
                       menu: AnyView(SnoozeMenuItems(snooze: { tasks.snooze(item, until: $0) },
                                                     pickDate: { tasks.pickingSnoozeDate = TaskList.Key(item) })))]
    }

    /// The pressed `moon.zzz` on a row snoozed by its own tag.
    private var unsnooze: (() -> Void)? {
        snoozed && tasks.snoozeTitle(item) == "Unsnooze" ? { tasks.unsnooze(item) } : nil
    }

    var body: some View {
        #if DEBUG
        let _ = TaggedText.bodies["TaskRow", default: 0] += 1
        #endif
        content
    }

    @ViewBuilder private var content: some View {
        let key = TaskList.Key(item)
        VStack(alignment: .leading, spacing: 4) {
            if let project = tasks.trackedElsewhere(item, in: group) {
                // Filed with another project by its tag: read-only here, with
                // its done state shown, and a click goes to where it's tracked.
                let name = tasks.projectName(project)
                ItemRow(item: item.item, onOpen: { tasks.goTo(item, in: project) }, selected: selected, onSelect: select,
                        dim: true)
                    .help("Tracked in \(name). Click to go there.")
                    .contextMenu {
                        Button("Go to \(name)") { tasks.goTo(item, in: project) }
                        Divider()
                        Button("Open") { tasks.open(item) }
                        if let url = tasks.url(of: item.file) {
                            OpenWithMenu(url: url, opener: tasks.opener)
                            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        }
                        Divider()
                        Button("Copy") { tasks.copy(item) }
                    }
            } else if item.item.kind == .triage {
                TriageLine(item: item, tasks: tasks, selected: selected, onSelect: select)
            } else if item.item.kind == .idea && !item.item.isDone {
                // An open idea's click shows its choices; Let Go is the same
                // write as completing, matching the file.
                // Let Go holds as a tick does (One completion everywhere).
                ItemRow(item: item.item, onToggle: { tasks.finishRow(item, in: group, of: list) }, onOpen: { tasks.open(item) },
                        selected: selected, onSelect: select, dim: snoozed, onUnsnooze: unsnooze) {
                    if onCard { CardSource(item: item, tasks: tasks) }
                    RowActions(item: item, tasks: tasks, choices: snoozeChoice + [
                        Choice(title: "Let Go", help: "Let this idea go (Space)") { tasks.finishRow(item, in: group, of: list) },
                        Choice(title: "Make a Task") { tasks.makeTask(item) },
                    ])
                }
                .contextMenu { ItemMenu(item: item, tasks: tasks, focus: focus, toggle: { tasks.finishRow(item, in: group, of: list) }) }
            } else if item.item.isDone {
                ItemRow(item: item.item, onToggle: { tasks.finishRow(item, in: group, of: list) }, onOpen: { tasks.open(item) },
                        selected: selected, onSelect: select, dim: snoozed)
                    .contextMenu { ItemMenu(item: item, tasks: tasks, focus: focus, toggle: { tasks.finishRow(item, in: group, of: list) }) }
            } else {
                ItemRow(item: item.item, onToggle: { tasks.finishRow(item, in: group, of: list) }, onOpen: { tasks.open(item) },
                        onPick: tasks.picking == nil ? nil : { tasks.pick(item) },
                        selected: selected, onSelect: select, dim: snoozed, onUnsnooze: unsnooze) {
                    if onCard { CardSource(item: item, tasks: tasks) }
                    // The focus question takes the actions' place while it's asked.
                    if tasks.confirmingFocus != key {
                        // Focused by its heading: Snooze alone, in Remove Focus's place.
                        RowActions(item: item, tasks: tasks, choices: tasks.asideTitle(item) != nil ? snoozeChoice : snoozeChoice + [
                            item.item.isFocus ? Choice(title: "Remove Focus", help: "Remove Focus (F)") { tasks.unfocus(item) }
                                              : Choice(title: "Focus", help: "Make this the focus (F)") { tasks.focus(item, behind: focus) },
                        ])
                    }
                }
                .contextMenu { ItemMenu(item: item, tasks: tasks, focus: focus, toggle: { tasks.finishRow(item, in: group, of: list) }) }
            }
            if let source {
                Text(source)
                    .font(Typeface.code(byMeta: true))
                    .foregroundStyle(Palette.faint)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.leading, 30)
                    .padding(.top, -4)
            }
            if let refusal = tasks.refusal, refusal.key == key {
                RefusalLine(text: refusal.text, open: { tasks.open($0) },
                            picker: tasks.retryOnLine == nil ? nil : RefusalLine.Picker(pick: tasks.pickLine, cancel: tasks.cancelPicker))
            }
            if tasks.confirmingFocus == key, let focus {
                FocusPlacement(item: item, current: focus, tasks: tasks)
            }
        }
        .environment(\.rowStamp, list.stamps[key])
        // Pick a Date…, from its Snooze menus.
        .popover(isPresented: Binding(get: { tasks.pickingSnoozeDate == key },
                                      set: { if !$0, tasks.pickingSnoozeDate == key { tasks.pickingSnoozeDate = nil } }),
                 arrowEdge: .bottom) {
            SnoozeDatePicker { day in
                tasks.pickingSnoozeDate = nil
                if let day { tasks.snooze(item, until: day) }
            }
        }
        // The item the card peeks at is tinted where it lives.
        .background(tasks.peeked(in: list).map(TaskList.Key.init) == key ? Palette.leaf.opacity(0.1) : .clear,
                    in: .rect(cornerRadius: 7))
        .modifier(Arrival(arrived: tasks.arrived(item)))
        .environment(\.refused, tasks.refusal?.key == key)
        // Out of its old place and into its new one, after a tick moves it;
        // out of the list, when a file change took it.
        .opacity((onCard ? tasks.isLeavingCard(item) : tasks.isFading(item) || tasks.isLeaving(item)) ? 0 : 1)
        .environment(\.wikiNotes, tasks.wikiNotes(item.root))
    }

    private func select() {
        tasks.select(item, in: row, of: list)
    }
}

/// A `#triage` line on Tasks: its words, then Plan · Later · Drop in place
/// of a box (docs/design/clipboard.md, Triage lists, decided). Sorted, it
/// folds to one Faint line saying where it went; a click opens it again.
struct TriageLine: View {
    let item: IndexedItem
    let tasks: TasksController
    let selected: Bool
    let onSelect: () -> Void

    var body: some View {
        let record = TriageRecord.read(item.item.text)
        let words = TriageRecord.itemText(item.item.text)
        if let record, !tasks.triageOpened.contains(TaskList.Key(item)) {
            TriageFoldedLine(text: words, record: record) {
                withAnimation(Motion.open) { tasks.openTriage(item) }
            }
            .padding(.leading, 26)
            .contextMenu { menu }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                TaggedText(text: words)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                    .onTapGesture(count: 2) { tasks.open(item) }
                    .onTapGesture(perform: onSelect)
                HStack(spacing: 6) {
                    TriageChips(picked: record?.choice) { choice in
                        withAnimation(Motion.open) { tasks.sortTriage(item, as: choice) }
                    }
                }
            }
            .padding(.leading, 30)
            .padding(.vertical, 4)
            .padding(.trailing, 8)
            .background(selected ? Palette.text.opacity(0.06) : .clear, in: .rect(cornerRadius: 7))
            .contextMenu { menu }
        }
    }

    @ViewBuilder private var menu: some View {
        Button("Open") { tasks.open(item) }
        if let url = tasks.url(of: item.file) {
            OpenWithMenu(url: url, opener: tasks.opener)
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        }
        Divider()
        Button("Copy") { tasks.copy(item) }
    }
}

/// A row a file change brought, or Today's budget just let in, opens from
/// no height as search does, pushing the rows under it down. Under Reduce
/// Motion it appears in place with a Sage tint
/// that fades over about a second (docs/design/motion.md, Items arriving).
struct Arrival: ViewModifier {
    let arrived: Bool
    /// Settled when the row is first drawn, so the row keeps one shape.
    @State private var opens: Bool
    @State private var fraction: CGFloat

    init(arrived: Bool) {
        self.arrived = arrived
        let opens = arrived && !Motion.reduced
        _opens = State(initialValue: opens)
        _fraction = State(initialValue: opens ? 0 : 1)
    }

    func body(content: Content) -> some View {
        if opens {
            content
                .modifier(Reveal(fraction: fraction))
                .onAppear { withAnimation(Motion.open) { fraction = 1 } }
        } else {
            content.background { ArrivalTint(arrived: arrived) }
        }
    }
}

struct ArrivalTint: View {
    let arrived: Bool
    @State private var shown = 0.0

    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(Palette.sage.opacity(0.22 * shown))
            .padding(.horizontal, -4)
            .onAppear {
                guard arrived else { return }
                shown = 1
                withAnimation(.easeOut(duration: 1.2)) { shown = 0 }
            }
    }
}

/// Today's "N more": a group's rows the budget held back, or the projects
/// it left no room for, opening in place as Quiet (N) does.
struct MoreLine: View {
    let title: String
    let open: Bool
    var help: String
    let toggle: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 6) {
                Text(title)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .rotationEffect(.degrees(open ? 90 : 0))
                Spacer(minLength: 0)
            }
            .font(Typeface.control())
            .foregroundStyle(hovering ? Palette.text : Palette.dim)
            .frame(minHeight: 24)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityValue(open ? "Shown" : "Folded")
    }
}

/// An expanded row's actions: the tier strip, then the choices, the last
/// one primary. They wrap under the strip when they don't fit beside it.
struct RowActions: View {
    let item: IndexedItem
    let tasks: TasksController
    let choices: [Choice]

    var body: some View {
        let strip = TierStrip(current: item.item.priority) { tasks.setPriority(item, $0) }
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                strip
                ChoiceRow(choices: choices)
            }
            VStack(alignment: .leading, spacing: 6) {
                strip
                ChoiceRow(choices: choices)
            }
        }
    }
}

/// `p0`–`p4` as a strip of chips. The current tier wears its colour; a
/// click sets a tier, and a click on the current one clears it.
struct TierStrip: View {
    let current: Priority?
    let set: (Priority?) -> Void

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Priority.allCases, id: \.self) { priority in
                TierButton(priority: priority, on: priority == current) {
                    set(priority == current ? nil : priority)
                }
            }
        }
    }
}

struct TierButton: View {
    let priority: Priority
    let on: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let (ink, look) = TagChip.colours(.priority(priority), done: false)
        Button(action: action) {
            Text("p\(priority.rawValue)")
                .font(Typeface.control())
                .foregroundStyle(on ? ink : hovering ? Palette.text : Palette.faint)
                .padding(.horizontal, 6)
                .frame(height: Typeface.scaled(17))
                .background(on ? look.fill : .clear, in: .rect(cornerRadius: 5))
                .overlay {
                    if !on { RoundedRectangle(cornerRadius: 5).strokeBorder(Palette.overlay) }
                }
                // A 24pt tall hit area around the 17pt chip.
                .padding(.vertical, 3.5)
                .contentShape(.rect)
                .padding(.vertical, -3.5)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(on ? "Clear #p\(priority.rawValue)" : "Set #p\(priority.rawValue)")
        .accessibilityLabel("#p\(priority.rawValue)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The right-click menu, which also teaches what each action does and,
/// beside each, its key.
struct ItemMenu: View {
    let item: IndexedItem
    let tasks: TasksController
    let focus: IndexedItem?
    /// Checking off a focus offers the next one.
    var toggle: (() -> Void)?

    private var isIdea: Bool { item.item.kind == .idea }

    /// Snooze ▸ with every length, or Unsnooze (S) once it's snoozed.
    @ViewBuilder private var snoozeItem: some View {
        if let title = tasks.snoozeTitle(item) {
            if title == "Snooze" {
                Menu("Snooze") {
                    SnoozeMenuItems(snooze: { tasks.snooze(item, until: $0) },
                                    pickDate: { tasks.pickingSnoozeDate = TaskList.Key(item) }, keys: true)
                }
            } else {
                Button(title) { tasks.unsnooze(item) }
                    .keyboardShortcut("s", modifiers: [])
            }
        }
    }

    var body: some View {
        if isIdea && !item.item.isDone {
            Button("Make a Task") { tasks.makeTask(item) }
            Button("Let Go") { (toggle ?? { tasks.toggle(item) })() }
                .keyboardShortcut(.space, modifiers: [])
        } else {
            Button(item.item.isDone ? "Reopen" : "Complete") { (toggle ?? { tasks.toggle(item) })() }
                .keyboardShortcut(.space, modifiers: [])
        }
        // Focus right after Complete (docs/design/README.md, Menu order).
        // An idea is never the focus; make it a task first.
        // Focused by its heading: Snooze in Remove Focus's place (F or S).
        let aside = tasks.asideTitle(item)
        if aside != nil {
            snoozeItem
        } else if item.item.isFocus {
            Button("Remove Focus") { tasks.unfocus(item) }
                .keyboardShortcut("f", modifiers: [])
        } else if !isIdea {
            Button("Focus") { tasks.focus(item, behind: focus) }
                .keyboardShortcut("f", modifiers: [])
        }
        Menu("Priority") {
            ForEach(Priority.allCases, id: \.self) { priority in
                Toggle("#p\(priority.rawValue)", isOn: Binding(get: { item.item.priority == priority },
                                                               set: { _ in tasks.setPriority(item, priority) }))
                    .keyboardShortcut(KeyEquivalent(Character("\(priority.rawValue)")), modifiers: [])
            }
            Divider()
            Button("None") { tasks.setPriority(item, nil) }
                .disabled(item.item.priority == nil)
        }
        if aside == nil { snoozeItem }
        Divider()
        Button("Open") { tasks.open(item) }
            .keyboardShortcut(.return, modifiers: [])
        if let url = tasks.url(of: item.file) {
            OpenWithMenu(url: url, opener: tasks.opener)
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        }
        Divider()
        Button("Copy") { tasks.copy(item) }
    }
}

/// Open With: every app that can open the file, which opens it without a line.
struct OpenWithMenu: View {
    let url: URL
    let opener: Opener

    var body: some View {
        // The default app, then the rest, as the Finder's Open With.
        let apps = opener.apps(for: url)
        Menu("Open With") {
            ForEach(apps.prefix(1), id: \.self) { app in
                Button(FileManager.default.displayName(atPath: app.path)) { opener.open(url, with: app) }
            }
            if apps.count > 1 { Divider() }
            ForEach(apps.dropFirst(), id: \.self) { app in
                Button(FileManager.default.displayName(atPath: app.path)) { opener.open(url, with: app) }
            }
        }
    }
}
