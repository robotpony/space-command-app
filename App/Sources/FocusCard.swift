import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The focus item, first under the header, on a raised card with a Leaf
/// edge. Its text is cut to two lines, as a row's is; a click shows all of
/// it and where it lives, and it stays shown on every tab until clicked
/// again or Esc; the box completes it.
struct FocusCard: View {
    let item: IndexedItem
    let list: TaskList
    let tasks: TasksController
    @Environment(\.posts) private var posts
    @Environment(\.panelState) private var state

    /// Where the card is in the queue: 0 is the front. Anywhere else it's
    /// peeking, and goes quiet: a dashed edge, no glow, Dim text.
    private var place: Int { tasks.peekIndex(in: list) }
    private var peeking: Bool { place > 0 }
    private var skipped: Bool { list.skipped.contains(TaskList.Key(item)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Over the task's text, so the box sits beside the task, with
            // the queue's length when more wait behind it, and ‹ › either
            // side of it to step through them.
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                FocusLabel()
                if skipped {
                    Text("Skipped today")
                        .font(Typeface.meta())
                        .foregroundStyle(Palette.faint)
                }
                Spacer(minLength: 8)
                if list.queue.count > 1 {
                    HStack(spacing: 0) {
                        PeekButton(back: true, enabled: peeking) { tasks.step(-1, in: list) }
                        Text("\(place + 1) of \(list.queue.count)")
                            .font(Typeface.meta())
                            .monospacedDigit()
                            .foregroundStyle(Palette.dim)
                            .accessibilityLabel("\(place + 1) of \(list.queue.count) in the focus queue")
                        PeekButton(back: false, enabled: place < list.queue.count - 1) { tasks.step(1, in: list) }
                    }
                    // The hit areas reach past the line, not the line's height.
                    .frame(height: Typeface.scaled(14))
                } else if list.queued > 1 {
                    Text("1 of \(list.queued)")
                        .font(Typeface.meta())
                        .monospacedDigit()
                        .foregroundStyle(Palette.dim)
                        .accessibilityLabel("First of \(list.queued) in the focus queue")
                }
                // Preview moved to the detail, with the rest of the metadata
                // (Focus blocks, simpler, question 10).
            }
            .padding(.leading, 26)
            if let file = item.fileFocus, file.tests != nil {
                FileFocusRow(item: item, file: file, tasks: tasks)
            } else {
                SlimFocus(item: item, tasks: tasks, dim: peeking, lines: 2, box: { box })
            }
            if tasks.askingTickAll == TaskList.Key(item) {
                TickAllAsk(item: item, tasks: tasks)
                    .padding(.leading, 26)
                    .padding(.top, 4)
            }
            if let post, let posts, posts.publishAsking == post.file {
                PublishWarning(post: post, posts: posts, open: posts.openTasks(in: post), focus: true)
                    .padding(.leading, 26)
                    .padding(.top, 4)
            }
            if let refusal = tasks.refusal, refusal.key == TaskList.Key(item) {
                RefusalLine(text: refusal.text, open: { tasks.open($0) },
                            picker: tasks.retryOnLine == nil ? nil : RefusalLine.Picker(pick: tasks.pickLine, cancel: tasks.cancelPicker))
            }
            // Peeking: Skip, or make it the front.
            if peeking, let front = list.focus {
                ChoiceRow(choices: [Choice(title: "Skip", action: { withAnimation(Motion.open) { tasks.skip(item) } },
                                           help: "Move to the back of the queue until tomorrow"),
                                    Choice(title: "Focus Now", action: { withAnimation(Motion.open) { tasks.bringForward(item, ahead: front) } },
                                           help: "Make this the focus")])
                    .padding(.top, 4)
            }
        }
        .padding(12)
        // The card reads as one object, so all of it folds and unfolds,
        // its header row too; the box and buttons keep their own clicks.
        // A post's card opens its detail instead (question 44), or folds
        // when that's already in view.
        .contentShape(.rect)
        .onTapGesture {
            if let post, let posts, let state, !inDetail(post, posts, state) {
                state.tab = .posts
                posts.enter(post, state: state)
            } else if post == nil, item.fileFocus?.isProject == true, state != nil {
                // A project's focus is its page (T251).
                tasks.showFocusPage(item)
            } else if post == nil, item.fileFocus?.tests == nil, let state {
                // Its detail, a scope as a post's is (question 9).
                tasks.openDetail(item, state: state)
            } else {
                withAnimation(Motion.open) { tasks.toggleCard() }
            }
        }
        .help(post != nil ? "Open the post's detail" : item.fileFocus?.isProject == true ? "Open the project's page" : "Open the focus's detail")
        .background(Palette.raised, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .strokeBorder(Palette.leaf.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: peeking ? [5, 4] : [])))
        .shadow(color: Palette.leaf.opacity(peeking ? 0 : 0.18), radius: 8)
        .contextMenu {
            // Skip leads: to the back of the queue until tomorrow, nothing written.
            if list.queue.count > 1 {
                Button("Skip") { withAnimation(Motion.open) { tasks.skip(item) } }
                Divider()
            }
            FocusMenu(item: item, tasks: tasks, remove: { tasks.unfocus(item) }, finish: { finish() })
        }
        .opacity(tasks.isFading(item) ? 0 : 1)
        .environment(\.wikiNotes, tasks.wikiNotes(item.root))
    }

    /// The post that's the focus, when it is one.
    private var post: Post? {
        guard let file = item.fileFocus, file.heading == nil else { return nil }
        return posts?.focusedPost(item.file)
    }

    /// Whether Posts already shows this post's detail.
    private func inDetail(_ post: Post, _ posts: PostsController, _ state: PanelState) -> Bool {
        state.tab == .posts && posts.detailScope == state.scope(of: .posts) && posts.detailPost?.post.file == post.file
    }

    /// The box: the front's tick offers the next; a peeked one's doesn't,
    /// and the card stays at that place in the queue.
    private func finish() {
        if peeking { tasks.finishPeeked(item, in: list) } else { tasks.finishFocus(item, in: list) }
    }

    /// The box on the left: a task's ticks it; a section's, a file's or a
    /// project's is Stack, which ticks all its open tasks (question 24); a
    /// post's is Publish (question 21).
    @ViewBuilder private var box: some View {
        if let post, let posts {
            ItemMarker(kind: .todo, done: false, onToggle: { withAnimation(Motion.open) { posts.askToPublish(post) } })
                .help("Publish")
        } else if item.fileFocus?.p0s == true {
            // No box: the #p0s are ticked one by one (question 50).
            Color.clear.frame(height: 1)
        } else if item.fileFocus != nil {
            StackBox(count: tasks.openTasks(item).count) {
                withAnimation(Motion.open) { tasks.tickBox(item, in: list) }
            }
        } else {
            ItemMarker(kind: item.item.kind, done: item.item.isDone, onToggle: { finish() })
                .environment(\.refused, tasks.refusal?.key == TaskList.Key(item))
        }
    }

}

/// ‹ or › beside the card's "2 of 4": a drawn chevron in a 24 pt hit area,
/// Dim, Text on hover, Faint and still at the ends of the queue.
struct PeekButton: View {
    let back: Bool
    let enabled: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Chevron()
                .stroke(enabled ? (hovering ? Palette.text : Palette.dim) : Palette.faint,
                        style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                .rotationEffect(.degrees(back ? 90 : -90))
                .frame(width: 12, height: 12)
                .frame(width: 24, height: 24)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onHover { hovering = $0 }
        .help(back ? "Back (⌥←)" : "Next in the queue (⌥→)")
        .accessibilityLabel(back ? "Back in the focus queue" : "Next in the focus queue")
    }
}

/// Where a focus lives: "project · path:line" under the card's item when
/// it's open. Under an offer's, which has no other context, the file from
/// its project's root, "TODO.md:4", with the project before it when the
/// offer comes from another project than the scope's, as on Today:
/// "focus-queue · TODO.md:4" (the user, 2026-10-23, question 4).
enum FocusSource {
    @MainActor static func offer(_ item: IndexedItem, in list: TaskList, tasks: TasksController) -> String {
        if let project = item.project, list.promptID == TaskList.promptID(.project(project)) { return file(item) }
        return "\(projectName(item, tasks: tasks)) · \(file(item))"
    }

    @MainActor static func text(_ item: IndexedItem, tasks: TasksController) -> String {
        "\(projectName(item, tasks: tasks)) · \(item.item.path):\(item.item.lineNumber)"
    }

    static func file(_ item: IndexedItem) -> String { "\(path(item)):\(item.item.lineNumber)" }

    /// The file from its project's folder, when the project is named beside
    /// it or the line is all the context there is.
    static func path(_ item: IndexedItem) -> String {
        guard let project = item.project?.path, !project.isEmpty, item.item.path.hasPrefix(project + "/") else { return item.item.path }
        return String(item.item.path.dropFirst(project.count + 1))
    }

    @MainActor private static func projectName(_ item: IndexedItem, tasks: TasksController) -> String {
        guard let project = item.project, let info = tasks.library.snapshot?.project(project) else {
            return tasks.library.roots.first { $0.id == item.root }?.info.name ?? ""
        }
        return info.project.name
    }
}

/// A whole file or section as the focus: its title, where it lives and how
/// much is open, then its next task, which opens the file at its line. No box:
/// it's done once the file has no open tasks (docs/design/posts.md,
/// Tasks in a post, question 19), or for a post, once it's published or
/// its focus is removed, so a draft with none open has no "Next:"
/// (question 42). The focus card and its offer both show it this way.
struct FileFocusRow: View {
    let item: IndexedItem
    let file: FileFocusFacts
    let tasks: TasksController

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: file.isProject ? "folder" : file.tests != nil ? "flask" : file.heading == nil ? "doc.text" : "list.bullet")
                .font(.system(size: 12))
                .foregroundStyle(Palette.dim)
                .padding(.top, 2)
                .frame(width: 18, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(file.title)
                    .font(Typeface.body(.semibold))
                    .foregroundStyle(Palette.text)
                    .lineLimit(tasks.cardOpen || TaggedText.unfolds ? nil : 2)
                // Failed tests name theirs in place of a count (question 19).
                Text(([file.place, file.source].compactMap(\.self).filter { !$0.isEmpty }
                      + [file.tests.map { $0.joined(separator: ", ") } ?? Self.count(file)]).joined(separator: " · "))
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.dim)
                if let next = file.next, let line = file.nextLine {
                    Button {
                        tasks.open(file.nextFile ?? item.file, line: line)
                    } label: {
                        // The task's line as written, its tags in place (question 40).
                        TaggedText(text: "Next: \(next)", size: 12,
                                   lineLimit: tasks.cardOpen || TaggedText.unfolds ? nil : 2)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help("Open at line \(line)")
                    .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Focus: \(file.title), \(Self.count(file))\(file.next.map { ". Next: \($0)" } ?? "")")
    }

    /// "3 open tasks", or a project's "3 open tasks in 2 files".
    static func count(_ file: FileFocusFacts) -> String {
        let tasks = "\(file.open == 0 ? "no" : "\(file.open)") open \(file.open == 1 ? "task" : "tasks")"
        guard let files = file.files, files > 0 else { return tasks }
        return tasks + " in \(files) \(files == 1 ? "file" : "files")"
    }
}

/// "Someday is snoozed · 2 tasks", Faint, Dim on hover: why a section or
/// file is quiet in its project's scope. A click opens the file.
struct SnoozedLine: View {
    let snoozed: TaskList.Snoozed
    let open: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: open) {
            Text("\(snoozed.title) is snoozed · \(snoozed.count) \(snoozed.count == 1 ? "task" : "tasks")")
                .font(Typeface.meta())
                .foregroundStyle(hovering ? Palette.dim : Palette.faint)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Open \((snoozed.file.path as NSString).lastPathComponent)")
    }
}

/// "FOCUS" in small Leaf capitals, the kicker on the focus card and the
/// prompt that stands in for it.
struct FocusLabel: View {
    var body: some View {
        Text("FOCUS")
            .font(Typeface.meta(.bold))
            .tracking(0.8)
            .foregroundStyle(Palette.leaf)
            .accessibilityHidden(true)
    }
}

/// A line on Today under the focus card: the latest copy or the draft in
/// progress, its first line in the row style with its age, beside its
/// tab's symbol; a click opens it there (docs/design/clipboard.md,
/// Watching with the panel closed, decided; question 47).
struct TodayLine: View {
    let tab: PanelState.Tab
    let text: String
    let date: Date
    /// "Latest copy", "Draft in progress".
    let label: String
    let open: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            // The tab's own symbol.
            Image(systemName: tab.symbol)
                .font(.system(size: 12))
                .foregroundStyle(Palette.dim)
                // Flattened, as the tabs': a snapshot drew it white.
                .drawingGroup()
                .frame(width: 18, alignment: .leading)
            Text(firstLine)
                .font(Typeface.body())
                .foregroundStyle(Palette.text)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            TimelineView(.periodic(from: .now, by: 30)) { _ in
                Text(age)
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.faint)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 8))
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .onTapGesture(perform: open)
        .help("Open it on \(tab.title)")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(firstLine), \(age)")
        .accessibilityAddTraits(.isButton)
    }

    private var firstLine: String {
        text.split(whereSeparator: \.isNewline).first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
    }

    private var age: String {
        let seconds = Date().timeIntervalSince(date)
        if seconds < 60 { return "just now" }
        if seconds < 3600 { return "\(Int(seconds / 60)) min ago" }
        if seconds < 86400 { return "\(Int(seconds / 3600)) h ago" }
        return "\(Int(seconds / 86400)) d ago"
    }
}

/// Today's p0 card: every open `#p0`, while there are any (the menu bar
/// dot's rule), built like the focus card in Terracotta, without its glow.
/// Its rows are task rows, as in Today's groups (docs/design/panel.md, The
/// p0 card's rows are task rows): hover, selection first in the keys'
/// order, Space, a click for the actions with where the item lives, and
/// the row's menu. A tick holds, then the row fades from the card, while
/// its row in its group stays struck. Its right-click's Focus makes them
/// all the focus, asking Focus Now or Focus Next under its label when the
/// card has a focus already (docs/design/focus.md, Focus the #p0s).
struct P0Card: View {
    /// The list shown, whose `p0` are the card's rows.
    let list: TaskList
    let selection: TasksController.Row?
    let tasks: TasksController

    var body: some View {
        let card = list.p0Group
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Circle().fill(Palette.terracotta).frame(width: 5, height: 5)
                Text("P0")
                    .font(Typeface.meta(.bold))
                    .tracking(0.8)
                    .foregroundStyle(Palette.terracotta)
            }
            .padding(.leading, 30)
            .padding(.bottom, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("#p0 tasks")
            if let asking = tasks.confirmingBlock, asking.section == TasksController.p0CardID {
                BlockPlacement(block: asking.block, current: asking.current, tasks: tasks)
                    .padding(.leading, 26)
            }
            ForEach(list.p0, id: \.rowID) { item in
                TaskRow(item: item, tasks: tasks, shown: tasks.shown(list), groupID: card.id,
                        selected: TasksController.Row(item, in: card) == selection)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.surface, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.terracotta.opacity(0.45)))
        // Its rows keep their own menus; the card's label and edges have this.
        .contextMenu {
            if tasks.isFocusP0s {
                Button("Remove Focus") { tasks.unfocusP0s() }
            } else {
                Button("Focus") { tasks.focusP0s(behind: list.focus) }
            }
        }
    }
}

/// Where a row on the p0 card lives, once it's opened: "project · file",
/// opening it at its line, since the card isn't under its project.
struct CardSource: View {
    let item: IndexedItem
    let tasks: TasksController

    var body: some View {
        Button("\(source) · \(FocusSource.file(item))") { tasks.open(item) }
            .help("Open \(FocusSource.file(item))")
            .buttonStyle(.plain)
            .font(Typeface.meta())
            .foregroundStyle(Palette.faint)
            .padding(.bottom, 4)
    }

    /// The project's name, or the folder's for a line outside any project.
    private var source: String {
        guard let project = item.project, let info = tasks.library.snapshot?.project(project) else {
            return tasks.library.roots.first { $0.id == item.root }?.info.name ?? ""
        }
        return info.project.name
    }
}

/// No focus in the scope yet today: the card asks, without the glow, which
/// belongs to a real focus, and with a dashed Leaf edge. Select your #focus
/// turns it into a hint while the next task clicked is picked.
struct FocusPrompt: View {
    let list: TaskList
    let tasks: TasksController
    var selectTodo: (() -> Void)?

    var body: some View {
        let picking = tasks.picking != nil
        VStack(alignment: .leading, spacing: 6) {
            FocusLabel()
            Text(picking ? "Click what to focus on" : "What is your focus today?")
                .font(Typeface.body(.semibold))
                .foregroundStyle(Palette.dim)
            if picking {
                ChoiceRow(choices: [Choice(title: "Cancel", help: "Stop picking (Esc)") { tasks.cancelPicking() }], hasPrimary: false)
            } else {
                ChoiceRow(choices: [Choice(title: "Later", help: "Ask again later") { tasks.later(list) },
                                    Choice(title: "Select your #focus", help: "Click a task, heading, phase, project, or draft to focus on") { (selectTodo ?? { tasks.selectTodo(list) })() }])
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.raised, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .strokeBorder(Palette.leaf.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
    }
}

/// The card once its focus is finished: the next one, offered, never
/// picked. A dashed Leaf edge like the prompt's, since nothing is the focus
/// until it's taken. Its text folds as the focus card's does, with the
/// card's open state: a click shows all of it, and a second click or Esc
/// folds it back.
struct FocusOffer: View {
    let list: TaskList
    let offer: TaskList.Offer
    let tasks: TasksController

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            FocusLabel()
            // A block of tests that ended with failures: those, leading
            // (Focus the failed tests, question 22).
            if let failed = offer.failed, let card = tasks.testsCard(failed), let file = card.fileFocus {
                FileFocusRow(item: card, file: file, tasks: tasks)
            }
            // What's offered and where it lives, since the offer may come
            // from another project or file than the focus just finished.
            if let candidate = offer.candidate {
                if offer.failed != nil { Rectangle().fill(Palette.edge).frame(height: 1).padding(.vertical, 2) }
                if let file = candidate.fileFocus {
                    FileFocusRow(item: candidate, file: file, tasks: tasks)
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        CappedText(open: tasks.cardOpen || TaggedText.unfolds) {
                            TaggedText(text: candidate.item.displayText, weight: .semibold,
                                       lineLimit: tasks.cardOpen || TaggedText.unfolds ? nil : 2)
                        }
                        Button(FocusSource.offer(candidate, in: list, tasks: tasks)) { tasks.open(candidate) }
                            .help("Open the offered task")
                            .buttonStyle(.plain)
                            .font(Typeface.meta())
                            .foregroundStyle(Palette.dim)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            ChoiceRow(choices: choices)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        // All of the card folds, as the focus card does; its buttons keep their clicks.
        .contentShape(.rect)
        .onTapGesture { withAnimation(Motion.open) { tasks.toggleCard() } }
        .contextMenu { if let candidate = offer.candidate { Button("Copy") { tasks.copy(candidate) } } }
        .background(Palette.raised, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .strokeBorder(Palette.leaf.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
        .environment(\.wikiNotes, tasks.wikiNotes(offer.candidate?.root ?? offer.failed?.file.root ?? ""))
    }

    /// Not Now declines it all; the failed tests, when offered, lead in Sage.
    private var choices: [Choice] {
        var choices = [Choice(title: "Not Now") { tasks.declineOffer(list) }]
        if offer.candidate != nil { choices.append(Choice(title: "Make It the Focus") { tasks.takeOffer(list) }) }
        if let failed = offer.failed {
            let count = failed.tests.count
            choices.append(Choice(title: "Focus the \(count == 1 ? "Failed Test" : "\(count) Failed Tests")") {
                tasks.takeFailedTests(list)
            })
        }
        return choices
    }
}

/// "Focus the 3 failed tests", a quiet Sage line under a test file's first
/// section while Tests is picked: a click makes them the focus, kept by
/// the app (docs/design/focus.md, Focus the failed tests, question 18).
struct FailedTestsLine: View {
    let failed: FailedTests
    let tasks: TasksController
    @State private var hovering = false

    var body: some View {
        let count = failed.tests.count
        Button {
            withAnimation(Motion.open) { tasks.focusTests(failed) }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "scope")
                    .font(.system(size: 12, weight: .medium))
                Text("Focus the \(count == 1 ? "failed test" : "\(count) failed tests")")
                    .font(Typeface.control())
                    .underline(hovering, color: Palette.sage.opacity(0.5))
                Text(failed.tests.joined(separator: ", "))
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.faint)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .foregroundStyle(Palette.sage)
            .frame(minHeight: 24)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Make these tests the focus, until each one passes")
    }
}

/// A block's line on Today's Stale: its name, why it's there in Faint,
/// and its actions in Sage, at the right (mocks/today-filters.html, round 3).
struct StaleBlockHead: View {
    let title: String
    let why: String?
    let actions: [Choice]
    /// A symbol before the title, and the title's colour: Unsnoozed
    /// today's sunrise, in Sage.
    var symbol: String? = nil
    var tint: Color = Palette.dim
    /// A title that goes somewhere, with a › after it: Today › Snoozed's
    /// blocks go to Tasks › Snoozed.
    var open: (() -> Void)? = nil
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let open {
                Button(action: open) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(title).underline(hovering)
                        Text("›").foregroundStyle(Palette.dim)
                    }
                    .font(Typeface.meta(.semibold))
                    .foregroundStyle(hovering ? Palette.sage : tint)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .onHover { hovering = $0 }
                .help("Show every snoozed task in Tasks")
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if let symbol { Image(systemName: symbol) }
                    Text(title)
                }
                .font(Typeface.meta(.semibold))
                .foregroundStyle(tint)
            }
            if let why {
                Text(why)
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.faint)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            ForEach(actions) { action in
                ChoiceButton(choice: action) { Text($0) }
                    .font(Typeface.control())
                    .foregroundStyle(Palette.sage)
                    .help(action.help ?? action.title)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .accessibilityElement(children: .contain)
    }
}

/// Moving focus asks first and names the focus it replaces: the item, or
/// the `###` heading its focus comes from.
struct FocusPlacement: View {
    let item: IndexedItem
    let current: IndexedItem
    let tasks: TasksController

    var body: some View {
        ChoiceRow(choices: [Choice(title: "Focus Now", help: "Make it the focus now, ahead of the current one") { tasks.focusNow(item, ahead: current) },
                            Choice(title: "Cancel") { tasks.cancelFocus() },
                            Choice(title: "Focus Next", help: "Queue it next, behind the current focus") { tasks.focusNext(item, behind: current) }])
            .padding(.leading, 30)
            .padding(.bottom, 4)
    }
}

/// Focus Section or Focus File, asked under the heading when the group
/// already has a focus: where it joins the queue.
struct BlockPlacement: View {
    let block: TasksController.Block
    let current: IndexedItem
    let tasks: TasksController

    var body: some View {
        ChoiceRow(choices: [Choice(title: "Focus Now", help: "Make it the focus now, ahead of the current one") { tasks.focusBlockNow(block, ahead: current) },
                            Choice(title: "Cancel") { tasks.cancelFocus() },
                            Choice(title: "Focus Next", help: "Queue it next, behind the current focus") { tasks.focusBlockNext(block, behind: current) }])
            .padding(.leading, 4)
            .padding(.bottom, 4)
    }
}
