import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The focus card's words, slim (docs/design/focus.md, Focus blocks,
/// simpler, questions 10 and 25): the box on the left, as on task rows,
/// then the title and a line or two of the actual text. A task is its own
/// text; a section's lines are its own prose; a project's or a file's, its
/// next task. The rest is in its detail. `lines` nil shows it all.
struct SlimFocus<Box: View>: View {
    let item: IndexedItem
    let tasks: TasksController
    var dim = false
    var lines: Int? = 2
    /// A click on the title opens the file at the focus (the detail's card).
    var opensFile = false
    @ViewBuilder let box: () -> Box

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            box()
                .frame(width: 18, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                if let facts = item.fileFocus {
                    // The #p0s' title wears the Terracotta chip: "3 #p0 tasks".
                    if facts.p0s {
                        title(TaggedText(text: facts.title, weight: .semibold, dim: dim, lineLimit: 1))
                    } else {
                        title(Text(facts.title).font(Typeface.body(.semibold)).foregroundStyle(dim ? Palette.dim : Palette.text))
                    }
                    let text = Self.text(item, tasks: tasks)
                    if !text.isEmpty {
                        TaggedText(text: text, size: 12, dim: true, lineLimit: lines.map { TaggedText.unfolds ? nil : $0 } ?? nil)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    title(TaggedText(text: item.item.displayText, done: tasks.drawn(item).item.isDone, weight: .semibold, dim: dim,
                                     lineLimit: lines.map { TaggedText.unfolds ? nil : $0 } ?? nil))
                    // In the detail, where it sits.
                    if lines == nil, let section = item.item.section {
                        Text("In “\(section)”")
                            .font(Typeface.meta())
                            .foregroundStyle(Palette.dim)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func title(_ label: some View) -> some View {
        if opensFile {
            Button { open() } label: { label.multilineTextAlignment(.leading).contentShape(.rect) }
                .buttonStyle(.plain)
                .help("Open in its editor, at the focus")
        } else {
            label
        }
    }

    private func open() {
        if let facts = item.fileFocus {
            if facts.isProject || facts.p0s, let file = facts.nextFile, let line = facts.nextLine { return tasks.open(file, line: line) }
            return tasks.open(item.file, line: facts.heading != nil ? item.item.lineNumber : facts.nextLine)
        }
        tasks.open(item)
    }

    /// The words under a block's title: a section's prose, else Next.
    @MainActor static func text(_ item: IndexedItem, tasks: TasksController) -> String {
        guard let facts = item.fileFocus else { return item.item.displayText }
        if facts.heading != nil {
            let prose = tasks.prose(item)
            if !prose.isEmpty { return prose }
        }
        return facts.next.map { "Next: \($0)" } ?? ""
    }
}

/// A box that ticks more than one: Stack, a second box behind it, up and
/// to the right (docs/design/focus.md, A block's box and lines, question
/// 24). A section's, a file's and a project's focus have it; a task keeps
/// the plain box.
struct StackBox: View {
    let count: Int
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(hovering ? Palette.moss.opacity(0.7) : Palette.faint.opacity(0.7), lineWidth: 1.5)
                    .frame(width: 12, height: 12)
                    .offset(x: 4, y: -4)
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(hovering ? Palette.moss : Palette.faint, lineWidth: 1.5)
                    .background(Palette.raised, in: .rect(cornerRadius: 4))
                    .frame(width: 14, height: 14)
            }
            .frame(width: 18, height: 18, alignment: .bottomLeading)
            .padding(3)
            .contentShape(.rect)
            .padding(-3)
            .padding(.top, -1.5)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(count == 0 ? "End the focus" : count == 1 ? "Tick its open task" : "Tick all \(count)")
        .accessibilityLabel(count == 0 ? "End the focus" : "Tick all \(count) open tasks")
    }
}

/// The ask before a box ticks more than one (question 20): "Tick 4 open
/// tasks and end the focus?", then Cancel · Tick All.
struct TickAllAsk: View {
    let item: IndexedItem
    let tasks: TasksController

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tasks.tickAllQuestion(item))
                .font(Typeface.prose())
                .foregroundStyle(Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            ChoiceRow(choices: [Choice(title: "Cancel") { withAnimation(Motion.open) { _ = tasks.cancelTickAll() } },
                                Choice(title: "Tick All", help: "Tick every open task in this focus") { withAnimation(Motion.open) { tasks.tickAll(item) } }])
        }
        // Its clicks are its own, not the card's.
        .contentShape(.rect)
        .onTapGesture {}
    }
}

/// A focused project's page leads its tasks with this (T251): the box that
/// ticks every open task, asking first, and the total beside it, "38 open
/// in 2 files" with its bar, the count the box would tick. The Tasks tab
/// leads with it too, with that project picked, and without the box while
/// the project isn't the focus, so the two never disagree (T254).
struct ProjectFocusLine: View {
    let item: IndexedItem
    let tasks: TasksController
    var boxed = true

    var body: some View {
        let all = tasks.blockTasks(item)
        let done = all.count { $0.item.isDone }
        let open = tasks.openTasks(item).count
        let files = item.fileFocus?.files ?? 0
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                if boxed {
                    StackBox(count: open) { withAnimation(Motion.open) { tasks.tickBox(item, in: nil) } }
                        .frame(width: 18, alignment: .leading)
                }
                Text("\(open) open" + (files > 0 ? " in \(files) \(files == 1 ? "file" : "files")" : ""))
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.text)
                    .monospacedDigit()
                    .lineLimit(1)
                if all.count > 0 {
                    ProgressBar(fraction: Double(done) / Double(all.count))
                        .frame(maxWidth: 60)
                }
                Spacer(minLength: 0)
            }
            if tasks.askingTickAll == TaskList.Key(item) {
                TickAllAsk(item: item, tasks: tasks)
                    .padding(.leading, 26)
                    .padding(.top, 4)
            }
            if let refusal = tasks.refusal, refusal.key == TaskList.Key(item) {
                Text(refusal.text.message)
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.terracotta)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 26)
            }
        }
        .padding(.horizontal, 12)
    }
}

/// A focus's detail, a scope over the tab as a post's is (docs/design/
/// focus.md, Focus blocks, simpler; mocks/focus-detail.html): the header
/// reads "space-command · Focus" and its menu goes back. Below it, the focus
/// card in full, the metadata folded to a line, then its tasks, and Remove
/// Focus at the foot. There's no Complete: the box is that.
struct FocusDetail: View {
    let state: PanelState
    let tasks: TasksController
    @Environment(\.posts) private var posts
    @Environment(\.friendlyDate) private var dates
    @State private var hovering = false

    var body: some View {
        ScrollView {
            Group {
                if let item = tasks.detailFocus() {
                    VStack(alignment: .leading, spacing: 12) {
                        card(item)
                        meta(item)
                        children(item)
                        HStack {
                            Spacer(minLength: 0)
                            Button("Remove Focus") { tasks.removeDetailFocus(item) }
                                .buttonStyle(.bordered)
                                .help("End the focus; its tasks stay open")
                        }
                        .padding(.horizontal, 12)
                    }
                    .padding(.vertical, 8)
                } else {
                    EmptyNote(text: "This focus has ended.")
                }
            }
            .dragsPanelBehind()
        }
        .scrollIndicators(.never)
        .fadesWhereCutOff()
        .padding(.top, -8)
        .environment(\.wikiNotes, tasks.detailItem.flatMap { tasks.wikiNotes($0.root) })
    }

    /// The focus card in full: its box, its title, which opens the file at
    /// the focus, and the whole text, never cut to two lines.
    private func card(_ item: IndexedItem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Focus")
                .font(Typeface.meta(.semibold))
                .foregroundStyle(Palette.leaf)
                .textCase(.uppercase)
                .padding(.leading, 26)
            SlimFocus(item: item, tasks: tasks, lines: nil, opensFile: true) {
                if item.fileFocus?.p0s == true {
                    // No box: the #p0s are ticked one by one, below.
                    Color.clear.frame(height: 1)
                } else if item.fileFocus != nil {
                    StackBox(count: tasks.openTasks(item).count) { withAnimation(Motion.open) { tasks.tickBox(item, in: nil) } }
                } else {
                    ItemMarker(kind: item.item.kind, done: tasks.drawn(item).item.isDone, onToggle: { finish(item) })
                }
            }
            if tasks.askingTickAll == TaskList.Key(item) {
                TickAllAsk(item: item, tasks: tasks)
                    .padding(.leading, 26)
                    .padding(.top, 4)
            }
            if let refusal = tasks.refusal, refusal.key == TaskList.Key(item) {
                Text(refusal.text.message)
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.terracotta)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 26)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.raised, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.leaf.opacity(0.7), lineWidth: 1.5))
        // The card's own menu, as on Today's card (T205).
        .contextMenu { FocusMenu(item: item, tasks: tasks, remove: { tasks.removeDetailFocus(item) }, finish: { finish(item) }) }
    }

    /// A task's box: ticked, it holds as any tick does, then the detail
    /// goes back to the card's offer (docs/design/motion.md, One completion
    /// everywhere).
    private func finish(_ item: IndexedItem) {
        tasks.tickInPlace(item, write: {
            if let list = tasks.list(.all), let focus = list.queue.first(where: { TaskList.Key($0) == TaskList.Key(item) }) {
                tasks.finishFocus(focus, in: list)
            } else {
                tasks.toggle(item)
            }
        }, after: { tasks.closeDetail() })
    }

    // MARK: Metadata

    /// Folded to one line, "PLAN.md · 1 of 4 done" with its bar; open, it
    /// lists Project, File, Tasks, Since and Preview for a site.
    private func meta(_ item: IndexedItem) -> some View {
        let all = tasks.blockTasks(item)
        let done = all.count { $0.item.isDone }
        let summary = metaSummary(item, done: done, total: all.count)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Chevron()
                    .stroke(hovering ? Palette.text : Palette.dim, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    .rotationEffect(.degrees(tasks.detailMetaOpen ? 0 : -90))
                    .frame(width: 12, height: 12)
                Text(summary)
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.text)
                    .monospacedDigit()
                    .lineLimit(1)
                if all.count > 0 {
                    ProgressBar(fraction: Double(done) / Double(all.count))
                        .frame(maxWidth: 60)
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
            .onHover { hovering = $0 }
            .onTapGesture { withAnimation(Motion.open) { tasks.detailMetaOpen.toggle() } }
            .accessibilityElement(children: .combine)
            .accessibilityHint(tasks.detailMetaOpen ? "Folds the focus's details" : "Shows the focus's details")
            .accessibilityAddTraits(.isButton)
            if tasks.detailMetaOpen {
                rows(item, done: done, total: all.count)
                    .padding(.leading, 20)
                    .transition(Motion.reveal)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.raised, in: .rect(cornerRadius: 12))
    }

    /// "PLAN.md · 1 of 4 done", or a project's "14 open in 6 files".
    private func metaSummary(_ item: IndexedItem, done: Int, total: Int) -> String {
        if item.fileFocus?.p0s == true { return "\(done) of \(total) done" }
        if let facts = item.fileFocus, facts.isProject {
            let files = facts.files ?? 0
            return "\(facts.open) open" + (files > 0 ? " in \(files) \(files == 1 ? "file" : "files")" : "")
        }
        let file = (item.file.path as NSString).lastPathComponent
        return total > 0 ? "\(file) · \(done) of \(total) done" : file
    }

    private func rows(_ item: IndexedItem, done: Int, total: Int) -> some View {
        let isProject = item.fileFocus?.isProject == true
        let folder = item.project.map { tasks.library.folder(of: $0) }
        let site = posts?.previewSite(of: item.project)
        let p0s = item.fileFocus?.p0s == true
        return Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 6) {
            // The #p0s are from every project, so only Tasks and Since.
            if !p0s {
            row("Project") {
                Text(tasks.placeName(item) + (site?.ref == item.project && site?.system == .hugo && isProject ? " · Hugo site" : ""))
                    .foregroundStyle(Palette.text)
            }
            row("File") {
                // The path is the control (question 204).
                PathLink(title: isProject ? (folder.map { ($0 as NSString).abbreviatingWithTildeInPath } ?? item.file.path)
                         : "\(FocusSource.path(item)):\(item.item.lineNumber)", help: "Show in Finder") {
                    if let url = isProject ? folder.map({ URL(filePath: $0) }) : tasks.url(of: item.file) {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    }
                }
            }
            }
            if total > 0 {
                row("Tasks") {
                    HStack(spacing: 8) {
                        Text("\(done) of \(total) done")
                            .foregroundStyle(Palette.text)
                            .monospacedDigit()
                        ProgressBar(fraction: Double(done) / Double(total))
                            .frame(maxWidth: 120)
                    }
                }
            }
            if let since = tasks.focusSince(item) {
                row("Since") {
                    Text(sinceText(since))
                        .foregroundStyle(Palette.text)
                }
            }
            if let site, let posts {
                row("Preview") {
                    HStack(spacing: 8) {
                        Text("hugo server")
                            .font(Typeface.code(byMeta: true))
                            .foregroundStyle(Palette.faint)
                        PreviewDeck(site: site, posts: posts)
                    }
                }
                // Outside a row, so it and Add as Task's card take the card's width.
                PreviewNote(site: site, posts: posts, state: state, inset: false)
            }
        }
        .font(Typeface.prose())
    }

    /// "Today", or "Tuesday, 2 days".
    private func sinceText(_ date: Date) -> String {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: date),
                                                   to: Calendar.current.startOfDay(for: .now)).day ?? 0
        if days == 0 { return "Today" }
        if days == 1 { return "Yesterday" }
        return "\(dates.string(for: date)), \(days) days"
    }

    private func row(_ label: String, @ViewBuilder _ value: () -> some View) -> some View {
        GridRow {
            Text(label)
                .foregroundStyle(Palette.dim)
                .gridColumnAlignment(.leading)
            value()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Children

    /// A section's or a file's tasks; a task's section around it, its own
    /// line outlined; a project's tasks as its Tasks view draws them, the
    /// plan by phase with its bars and folds (T230, question 104).
    @ViewBuilder private func children(_ item: IndexedItem) -> some View {
        if item.fileFocus?.isProject == true, let project = item.project,
           let live = tasks.list(.project(project)) {
            let list = tasks.shown(live, view: "focus-detail|\(project.path)")
            TaskGroupLines(state: state, tasks: tasks, list: list, scope: .project(project), selection: nil)
        } else {
            sectionChildren(item)
        }
    }

    @ViewBuilder private func sectionChildren(_ item: IndexedItem) -> some View {
        let rows = childRows(item)
        if !rows.isEmpty {
            GroupCard {
                Text(item.fileFocus == nil ? TaskList.sectionTitle(item) : "Tasks")
                    .font(Typeface.body(.semibold))
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                let open = rows.flatMap(\.tasks).count { !$0.item.isDone }
                Text("\(open) open")
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.faint)
                    .monospacedDigit()
                Spacer(minLength: 0)
            } lead: {
                EmptyView()
            } content: {
                ForEach(rows, id: \.title) { section in
                    ItemSection(title: section.title, source: section.source,
                                onOpenSource: { tasks.open(section.file, line: section.line) }) {
                        ForEach(section.tasks, id: \.rowID) { task in
                            let me = TaskList.Key(task) == TaskList.Key(item)
                            ItemRow(item: tasks.drawn(task).item, onToggle: { tasks.tickInPlace(task) }, onOpen: { tasks.open(task) })
                                .overlay {
                                    if me { RoundedRectangle(cornerRadius: 7).strokeBorder(Palette.leaf.opacity(0.7)) }
                                }
                        }
                    }
                }
            }
        }
    }

    private struct ChildSection {
        var title: String
        var source: String?
        var file: RootPath
        var line: Int?
        var tasks: [IndexedItem]
    }

    private func childRows(_ item: IndexedItem) -> [ChildSection] {
        guard let snapshot = tasks.library.snapshot else { return [] }
        // A task: the section around it, in file order.
        guard let facts = item.fileFocus else {
            let around = snapshot.items.filter {
                $0.file == item.file && $0.item.section == item.item.section && ($0.item.kind == .todo || $0.item.kind == .bug)
                    && $0.item.source != .taggedHeading && (!$0.item.isDone || TaskList.Key($0) == TaskList.Key(item))
            }.sorted { $0.item.line < $1.item.line }
            let name = (item.file.path as NSString).lastPathComponent
            return [ChildSection(title: TaskList.sectionTitle(item), source: name, file: item.file,
                                 line: around.first.map { max($0.item.lineNumber - 1, 1) }, tasks: around)]
        }
        let all = tasks.blockTasks(item)
        if facts.p0s {
            // By project, each in the order Today's p0 card lists them, the
            // ones ticked here staying, struck through.
            let shown = all.filter { !$0.item.isDone || tasks.isFinishedHere($0) }
            var sections: [ChildSection] = []
            for task in shown {
                let place = tasks.placeName(task)
                if let at = sections.firstIndex(where: { $0.title == place }) {
                    sections[at].tasks.append(task)
                } else {
                    sections.append(ChildSection(title: place, file: task.file, line: task.item.lineNumber, tasks: [task]))
                }
            }
            return sections
        }
        let name = (item.file.path as NSString).lastPathComponent
        let shown = all.filter { !$0.item.isDone || tasks.isFinishedHere($0) }
        return [ChildSection(title: facts.heading?.title ?? name,
                             source: "\(name):\(item.item.lineNumber)", file: item.file, line: item.item.lineNumber, tasks: shown)]
    }
}
