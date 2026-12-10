import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// Every group's lines in one lazy stack, as the Tasks tab draws them;
/// a project's focus detail draws its project's list with it too, so the
/// plan's phases, bars and folds look the same there (T230).
struct TaskGroupLines: View {
    let state: PanelState
    let tasks: TasksController
    let list: TaskList
    let scope: TaskList.Scope
    let selection: TasksController.Row?
    /// How many lines are laid out, and the ask for more near the end.
    var limit: Int = .max
    var grow: (Int) -> Void = { _ in }
    @Environment(\.posts) private var posts

    /// Every group's lines in one lazy stack: each draws its slice of the
    /// group's card, so a group looks as `GroupCard` draws it, but only the
    /// lines on screen are built. Rows are found by `TaskLines.ID.row`, so
    /// the arrow keys scroll to one that isn't built yet.
    /// A long list starts with its first `TaskLines.first` lines and grows
    /// by `TaskLines.step` as its end scrolls near, so a keystroke matching
    /// a thousand rows sizes a few hundred (question 98). Every match is
    /// still reached, by scrolling or the arrow keys.
    var body: some View {
        let lines = TaskLines(list).lines
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(lines.prefix(limit)) { line in
                // One view per line, whatever its kind, so the stack can count
                // its lines without building each one.
                VStack(spacing: 0) {
                    self.line(line)
                }
                .padding(.top, line.leadsGroup && !line.isFirst ? 12 : 0)
            }
            if lines.count > limit {
                Color.clear.frame(height: 1)
                    .onAppear { grow(limit + TaskLines.step) }
            }
        }
    }

    @ViewBuilder private func line(_ line: TaskLines.Line) -> some View {
        switch line.kind {
        case .quiet:
            quietFold
        case .budget:
            budgetFold
        case .header(let group):
            header(group, scope: scope)
                .cardSlice(top: true, bottom: line.endsGroup)
        case .section(let group, let section, let index):
            VStack(alignment: .leading, spacing: 0) {
                if index > 0 { Rectangle().fill(Palette.edge).frame(height: 1) }
                sectionLine(group, section, list: list, selection: selection)
                    .padding(EdgeInsets(top: index > 0 ? 8 : 2, leading: 12, bottom: line.endsSection ? 10 : 0, trailing: 12))
            }
            .cardSlice(bottom: line.endsGroup)
        case .row(let group, let section, let item):
            row(item, group: group, section: section, list: list, selection: selection)
                .padding(EdgeInsets(top: 2, leading: 12, bottom: line.endsSection ? 10 : 0, trailing: 12))
                .cardSlice(bottom: line.endsGroup)
        case .snoozed(let group):
            VStack(alignment: .leading, spacing: 0) {
                if !group.sections.isEmpty { Rectangle().fill(Palette.edge).frame(height: 1) }
                VStack(alignment: .leading, spacing: 2) {
                    // By file and title: two files can share a heading's name.
                    ForEach(group.snoozed, id: \.id) { snoozed in
                        SnoozedLine(snoozed: snoozed) { tasks.open(snoozed.file) }
                    }
                }
                .padding(EdgeInsets(top: 8, leading: 12, bottom: 10, trailing: 12))
            }
            .cardSlice(bottom: line.endsGroup)
        case .more(let group):
            VStack(alignment: .leading, spacing: 0) {
                Rectangle().fill(Palette.edge).frame(height: 1)
                MoreLine(title: group.opened ? "Fewer" : "\(group.held) more", open: group.opened,
                         help: group.opened ? "Show only today's share" : "Show the rest of \(group.title)") {
                    withAnimation(Motion.open) { tasks.toggleMore(group) }
                }
                .padding(EdgeInsets(top: 8, leading: 12, bottom: 10, trailing: 12))
            }
            .cardSlice(bottom: line.endsGroup)
        }
    }

    /// A group card's top: the project's name, its preview and +, then the
    /// new-task row while it's open.
    @ViewBuilder private func header(_ group: TaskList.Group, scope: TaskList.Scope) -> some View {
        let target = tasks.newTaskTarget(group)
        // Another project's group links to its page; in its own scope it's just the name.
        let pageLink = tasks.pageLink(group.project, from: scope)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    GroupName(name: group.title, health: group.health.map(TasksView.colour),
                              onOpen: pageLink.map { ref in { tasks.showPage(ref) } })
                }
                .layoutPriority(1)
                // Picking a focus: Focus Project, as its right-click has.
                .picksFocus(group.project.flatMap { project in
                    tasks.isFocusProject(project) ? nil : { tasks.focusProject(project, from: group.id, behind: group.focus) }
                })
                // With All picked, its status and bars (panel.md, Projects is a filter).
                if state.pickName == nil, scope == .today || scope == .all, let project = group.project {
                    GroupStatus(health: tasks.library.snapshot?.health[project], plan: tasks.plan(of: project))
                } else {
                    Spacer(minLength: 0)
                }
                // A site's preview, stopped or running, on Today and All
                // tasks (questions 99–102); in its own scope the project
                // card's folded line carries it (question 100).
                if pageLink != nil, let posts, let site = posts.previewSite(of: group.project) {
                    PreviewDeck(site: site, posts: posts)
                }
                if target != nil {
                    AddTaskButton(group: group.title, open: tasks.adding == group.id) {
                        tasks.toggleAdding(group)
                    }
                }
            }
            .contentShape(.rect)
            // Going somewhere, then changing the list.
            .contextMenu {
                // Focus first (docs/design/focus.md, Focus a group); a
                // folder's loose items have no project to focus (question 106).
                if let project = group.project {
                    if tasks.isFocusProject(project) {
                        Button("Remove Focus") { tasks.unfocusProject(project) }
                    } else {
                        Button("Focus Project") { tasks.focusProject(project, from: group.id, behind: group.focus) }
                    }
                    Divider()
                }
                if let pageLink {
                    Button("Go to Project") { tasks.showPage(pageLink) }
                    Divider()
                }
                if let project = group.project {
                    Button("Rename…") { tasks.startRenaming(project, inGroup: true) }
                    Divider()
                }
                // Its title, then its open items.
                Button("Copy") {
                    tasks.copy(title: group.title, items: group.sections.flatMap(\.rows), project: group.project)
                }
                let finished = group.finished
                if target != nil || !finished.isEmpty {
                    Divider()
                    // As a section's menu: adding, then squashing.
                    if target != nil {
                        Button("Add Task Here") { tasks.startAdding(group) }
                    }
                    if !finished.isEmpty {
                        Button("Squash Done") { tasks.squash(finished) }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            if let asking = tasks.confirmingBlock, asking.section == group.id {
                BlockPlacement(block: asking.block, current: asking.current, tasks: tasks)
                    .padding(.horizontal, 12)
                    .transition(Motion.reveal)
            }
            if let target, tasks.adding == group.id {
                NewTaskRow(group: group, target: target, tasks: tasks, here: tasks.addingHere,
                           phase: tasks.addingPhase)
                    .id(tasks.addingSeed)
            }
            if let project = group.project, tasks.renaming == RenameTarget(project: project, inGroup: true) {
                RenameCard(project: project, tasks: tasks)
                    .padding(.horizontal, 8)
            }
            #if DEBUG
            // `--rename-project <name> --rename-group`: its group's card, for `--snapshot`.
            let _ = {
                guard CommandLine.arguments.contains("--rename-group"), tasks.renaming == nil, let project = group.project,
                      let info = tasks.library.snapshot?.project(project), ProjectRename.startsOpen(info.project) else { return }
                DispatchQueue.main.async { tasks.startRenaming(project, inGroup: true) }
            }()
            #endif
        }
    }

    /// A section's heading, with its tally and anything asked under it; its
    /// rows are lines of their own. A plan's section keeps its rows, phase
    /// by phase (a search lists a plan's matches by heading instead).
    @ViewBuilder private func sectionLine(_ group: TaskList.Group, _ section: TaskList.Section, list: TaskList,
                                          selection: TasksController.Row?) -> some View {
        let target = tasks.newTaskTarget(group)
        let squash = section.finished.isEmpty ? nil : { tasks.squash(section.finished) }
        if let phases = section.phases {
            PlanSection(section: section, phases: phases, foldOpen: tasks.isPlanFoldOpen(section.file),
                        onToggleFold: { tasks.togglePlanFold(section.file) },
                        onTogglePhase: { index in tasks.togglePhase(index, of: section) },
                        onAddToPhase: target == nil ? nil : { index in
                            tasks.addHere(group, section, phase: phases[index].name)
                        },
                        onOpen: { tasks.open(section.file) },
                        onSquash: squash,
                        phaseActions: { index in tasks.phaseActions(index, of: section, in: group) },
                        asking: { index in
                            guard let asking = tasks.confirmingBlock, asking.section == TasksController.phaseID(index, of: section) else { return nil }
                            return AnyView(BlockPlacement(block: asking.block, current: asking.current, tasks: tasks))
                        },
                        onSquashPhase: { index in tasks.openPhaseSquash(index, of: section) },
                        squashing: { index in
                            guard let draft = tasks.squashing, draft.file == section.file, draft.phase == phases[index].name else { return nil }
                            return AnyView(PhaseSquashCard(draft: draft, tasks: tasks))
                        }) { items in
                ForEach(items, id: \.rowID) { item in
                    row(item, group: group, section: section, list: list, selection: selection)
                }
            }
        } else {
            // A Tagged section's rows come from several files, so it has no →.
            // A heading's `#focus` shows as its chip, though the title leaves tags out.
            let focused = section.block?.focus == true && !section.title.contains("#focus")
            ItemSection(title: focused ? section.title + " #focus" : section.title,
                        source: section.showsSources ? nil : section.source,
                        done: section.isDone,
                        onOpenSource: { tasks.open(section.file) },
                        onAddHere: target == nil || section.showsSources ? nil : { tasks.addHere(group, section) },
                        onSquash: squash, tally: section.tally,
                        onNewRound: section.tally == nil ? nil : { tasks.openRound(section.file) },
                        focusActions: section.showsSources ? [] : tasks.blockActions(section, in: group)) {
                if let asking = tasks.confirmingBlock, asking.section == section.id {
                    BlockPlacement(block: asking.block, current: asking.current, tasks: tasks)
                        .transition(Motion.reveal)
                }
                if let round = tasks.round, round.file == section.file {
                    NewRoundRow(round: round, tasks: tasks)
                        .transition(Motion.reveal)
                }
                // With Tests picked, a file with failed tests offers them as
                // the focus, once, under its first section (question 18).
                if state.listFile == .tests, (section.tally?.failed ?? 0) > 0,
                   group.sections.first(where: { $0.tally != nil && $0.file == section.file })?.id == section.id,
                   let failed = tasks.failedTests(in: section.file) {
                    FailedTestsLine(failed: failed, tasks: tasks)
                }
            }
        }
    }

    private func row(_ item: IndexedItem, group: TaskList.Group, section: TaskList.Section, list: TaskList,
                     selection: TasksController.Row?) -> some View {
        let row = TasksController.Row(item, in: group)
        return TaskRow(item: item, tasks: tasks, shown: tasks.shown(list), groupID: group.id, selected: row == selection,
                       source: section.showsSources ? item.item.path : nil)
    }


    /// Quiet Mode's line in All tasks: the quiet projects' groups, folded
    /// away until it's opened.
    private var quietFold: some View {
        QuietFold(count: list.quietGroups, open: list.firstQuietGroup != nil) {
            withAnimation(Motion.open) { tasks.quietOpen.toggle() }
        }
        .padding(.horizontal, 12)
    }

    /// Today's closing line: the projects its budget left no room for,
    /// named under it while it's folded.
    private var budgetFold: some View {
        let open = list.firstFoldedGroup != nil
        let count = list.foldedGroups.count
        return VStack(alignment: .leading, spacing: 0) {
            MoreLine(title: "\(list.foldedRows) more in \(count) \(count == 1 ? "project" : "projects")", open: open,
                     help: open ? "Fold these projects away" : "Show these projects") {
                withAnimation(Motion.open) { tasks.foldOpen.toggle() }
            }
            if !open {
                Text(list.foldedGroups.joined(separator: ", "))
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.faint)
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 12)
    }

}

/// A tag whose name matches several projects links to none until the user
/// picks one: "#app matches 2 projects. Which does it mean?" The likeliest
/// is the primary choice, trailing; Not Now leaves it a tag
/// (docs/architecture.md, Tag linking).
struct TagChoiceCard: View {
    let tag: String
    let candidates: [RootPath]
    let tasks: TasksController

    var body: some View {
        let picks = candidates.map { project in
            Choice(title: tasks.scopeName(.project(project)) ?? tasks.projectName(project), help: "Link #\(tag) to this project") {
                tasks.library.linkTag(tag, to: project)
            }
        }
        SuggestionCard(text: .suggestion("**#\(tag)** matches \(candidates.count) projects. Which does it mean?"),
                       why: "Its lines link to none of them until you pick one.",
                       choices: picks.dropFirst().reversed() + [Choice(title: "Not Now", help: "Leave #\(tag) unlinked for now") { tasks.library.dismissTagChoice(tag) }]
                           + picks.prefix(1))
    }
}

/// The card that leads a view: the offer, the focus, or the day's prompt.
/// `selectTodo` replaces picking from the list below, for a view without one.
struct FocusLead: View {
    let list: TaskList
    let tasks: TasksController
    var selectTodo: (() -> Void)?

    /// Whether it shows anything: an offer, a focus, or the day's prompt.
    @MainActor static func shows(_ list: TaskList, tasks: TasksController) -> Bool {
        list.offer != nil || list.focus != nil || tasks.asksForFocus(list)
    }

    var body: some View {
        // A new focus crossfades onto the card, while the old one takes its
        // place in its group (docs/design/motion.md, decided 99).
        ZStack(alignment: .topLeading) {
            if let offer = list.offer {
                FocusOffer(list: list, offer: offer, tasks: tasks)
                    .onAppear { tasks.cardsShown += 1 }
                    .onDisappear { tasks.cardsShown -= 1 }
            } else if let focus = list.focus {
                // The front of the queue, or the item ‹ › have stepped to.
                let shown = tasks.cardItem(in: list) ?? focus
                FocusCard(item: shown, list: list, tasks: tasks)
                    .id(TaskList.Key(shown))
                    .transition(.opacity)
                    .onAppear { tasks.cardsShown += 1 }
                    .onDisappear { tasks.cardsShown -= 1 }
            } else if tasks.asksForFocus(list) {
                FocusPrompt(list: list, tasks: tasks, selectTodo: selectTodo)
            }
        }
        .animation(.easeOut(duration: 0.2), value: (tasks.cardItem(in: list) ?? list.focus).map(TaskList.Key.init))
    }
}

extension FocusLead {
    /// Search leaves the card alone, so nothing on it is marked as found.
    func unmarked() -> some View { environment(\.search, SearchQuery("")) }
}

/// The focus card leading a tab that has no tasks of its own: the focus is
/// what the app is for. Today's, or a project's when the tab is scoped to
/// one (a site in Posts), the same card Tasks shows for it. Select your
/// #focus picks in place on Posts, from its posts; elsewhere it goes to
/// that scope in Tasks to pick.
struct TodaysFocus: View {
    let state: PanelState
    let tasks: TasksController

    var body: some View {
        // The current focus, the same card as Today's, on every view
        // (T256: it never folds into the header, and a project's or a
        // site's view leads with it rather than its own).
        let scope: TaskList.Scope = .today
        if let live = tasks.list(scope), case let list = tasks.displayed(live), FocusLead.shows(list, tasks: tasks) {
            PinnedCard {
            FocusLead(list: list, tasks: tasks) {
                if state.tab != .posts {
                    state.tab = .tasks
                    state.setScope(tasks.scopeName(scope) ?? PanelState.today)
                }
                tasks.selectTodo(list)
            }
            .unmarked()
            }
            .snapshotPart("focus#card")
        }
    }
}

/// A project's page below its health: Today's sections for that project,
/// its next tasks, its draft in progress and its latest copy, each ending in
/// a link to its tab's full list with the project still picked. A section
/// with nothing to show drops out (docs/design/projects.md, A project's page
/// shows what's next). Today's Settings and Quiet Mode are about Today, so
/// they don't take these away from a page you opened on purpose.
struct ProjectNext: View {
    let project: RootPath
    let state: PanelState
    let tasks: TasksController
    var clipboard: ClipboardController?
    @Environment(\.posts) private var posts

    var body: some View {
        let focus = tasks.focus(of: project)
        if let focus {
            focusTasks(focus)
        } else {
            nextTasks
        }
        if let posts, let draft = posts.draftInProgress(within: project) {
            let count = posts.allDrafts(within: project).reduce(0) { $0 + $1.drafts.count }
            ProjectNextLine(link: count == 1 ? "1 draft" : "All \(count) drafts", help: "Show this project's posts on Posts") {
                // Posts' All: its Drafts leaves out a draft that's live, which this counts.
                state.show(PanelState.PostsShow.both)
                state.tab = .posts
            } line: {
                TodayLine(tab: .posts, text: draft.title, date: draft.modified ?? .now, label: "Draft in progress") {
                    posts.open(draft, state: state)
                }
            }
        }
        if let clipboard {
            let copies = clipboard.entries.filter { $0.project.flatMap(clipboard.filed) == project }
            if let latest = copies.first {
                ProjectNextLine(link: copies.count == 1 ? "1 copy" : "All \(copies.count) copies", help: "Show this project's copies on Clipboard") {
                    state.show(PanelState.ClipShow.all)
                    state.tab = .clipboard
                } line: {
                    TodayLine(tab: .clipboard, text: latest.display, date: latest.date, label: "Latest copy") {
                        clipboard.expanded = latest.id
                        state.tab = .clipboard
                    }
                }
            }
        }
        if let focus {
            HStack {
                Spacer(minLength: 0)
                Button("Remove Focus") { tasks.unfocus(focus) }
                    .buttonStyle(.bordered)
                    .help("End the focus; its tasks stay open")
            }
            .padding(.horizontal, 12)
        }
    }

    /// The project as the focus (T251): the box that ticks every open task
    /// with the total beside it, then every task as its Tasks view lists
    /// them, by phase with the bars and the done-phases fold, in place of
    /// Next and its "All N tasks →".
    @ViewBuilder private func focusTasks(_ focus: IndexedItem) -> some View {
        if let live = tasks.list(.project(project)) {
            let list = tasks.shown(live, view: "focus-page|\(project.path)")
            TaskGroupLines(state: state, tasks: tasks, list: list, scope: .project(project), selection: tasks.selection(in: list))
        }
    }

    /// The tasks next up, on a card as Today's are, with Today's rows.
    @ViewBuilder private var nextTasks: some View {
        if let next = tasks.next(in: project) {
            let list = tasks.shown(next.list, view: "next|\(project)")
            let rows = list.groups.flatMap { group in group.sections.flatMap(\.rows).map { (key: TaskList.Key($0), item: $0, group: group) } }
            if !rows.isEmpty {
                let shown = tasks.shown(list)
                let selection = tasks.selection(in: list)
                GroupCard {
                    Text("Next")
                        .font(Typeface.body(.semibold))
                        .foregroundStyle(Palette.text)
                    Spacer(minLength: 0)
                } content: {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(rows, id: \.key) { row in
                            TaskRow(item: row.item, tasks: tasks, shown: shown, groupID: row.group.id,
                                    selected: TasksController.Row(row.item, in: row.group) == selection)
                        }
                    }
                    // The count the Tasks tab's lead shows (T254).
                    let open = tasks.projectTally(project).map { tasks.openTasks($0).count } ?? next.open
                    ProjectAllLink(title: open == 1 ? "1 task" : "All \(open) tasks", help: "Show this project's tasks on Tasks") {
                        state.show(Set(PanelState.Filter.allCases))
                        state.tab = .tasks
                    }
                }
            }
        }
    }
}

/// One of Today's lines, with its link to the full list under it.
struct ProjectNextLine<Line: View>: View {
    let link: String
    let help: String
    let action: () -> Void
    @ViewBuilder let line: () -> Line

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            line()
            ProjectAllLink(title: link, help: help, action: action)
                // Under the line's words, past its symbol.
                .padding(.leading, 12 + 18 + 8)
        }
    }
}

/// "All 12 tasks →": a section's way to its tab's full list.
struct ProjectAllLink: View {
    let title: String
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                Image(systemName: "arrow.right")
                    .font(.system(size: 11, weight: .semibold))
                    .accessibilityHidden(true)
            }
            .font(Typeface.control())
            .foregroundStyle(hovering ? Palette.text : Palette.dim)
            .frame(minHeight: 24)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
    }
}

/// The focus card where it's pinned, over a tab's list, at its natural
/// height. An open card's text stops at about half the panel and scrolls
/// inside the card (`CappedText`), so its edge, box and source line always
/// show (docs/design/focus.md, The open card stops at half the panel).
struct PinnedCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
    }
}

/// An open card's text: its natural height until the card would pass
/// about half the panel, then it scrolls in place, with a faint fade at
/// its foot while there's more below. No scroll bar. Folded, it's as given.
struct CappedText<Content: View>: View {
    let open: Bool
    @ViewBuilder let content: Content
    @Environment(\.panelHeight) private var panelHeight
    @State private var height: CGFloat = 0
    @State private var atEnd = true

    var body: some View {
        if open {
            // Half the panel, less the card's label, source line and padding.
            let cap = max(Typeface.scaled(60), panelHeight / 2 - Typeface.scaled(96))
            ScrollView {
                content
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.containerSize.height >= geometry.contentSize.height - 1
            } action: { _, end in atEnd = end }
            .frame(height: min(height, cap))
            .mask {
                VStack(spacing: 0) {
                    Color.black
                    if height > cap && !atEnd {
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 18)
                    }
                }
            }
        } else {
            content
        }
    }
}

extension View {
    /// What stays fixed over a tab's scrolling list: the focus card, and on
    /// Tasks the progress line. Nothing there leaves no gap.
    func pinned<Lead: View>(@ViewBuilder _ lead: () -> Lead) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            lead()
            self
        }
    }
}

extension EnvironmentValues {
    /// The panel's height, for what's sized against it.
    @Entry var panelHeight: CGFloat = 720
}

/// "3 / 9" beside a thin Moss bar: progress through what's in scope, not
/// tied to the day. Hidden when the scope has no tasks.
/// New Round, in the edit card at the top of the test section: "New round
/// of TESTING.md, after 0.144.5", the version the round is for, Clear
/// Result lines, the failures to log, then Cancel and New Round
/// (docs/design/mocks/test-rounds.html; Inline edits share one card).
struct NewRoundRow: View {
    let round: TasksController.RoundDraft
    let tasks: TasksController

    var body: some View {
        let summary = round.summary
        let total = summary.tests.count
        let unticks = summary.passed
        let bugsName = (round.bugs.path as NSString).lastPathComponent
        let name = (round.file.path as NSString).lastPathComponent
        let ready = !round.version.trimmingCharacters(in: .whitespaces).isEmpty
        EditCard(action: "New round of",
                 destination: Text("\(Text(name).font(Typeface.code(byMeta: true)))\(summary.ran.map { ", after \($0)" } ?? "")"),
                 note: Text("Unticks \(unticks) of \(total) tests and logs the round. ⌘Z puts it all back."),
                 verb: "New Round", verbHelp: "Start the round with the tests picked", canSubmit: ready,
                 refusal: round.refusal?.message,
                 cancel: { tasks.cancelRound() }, submit: { if ready { tasks.confirmRound() } },
                 field: AnyView(HStack(spacing: 8) {
                     CardField(text: Binding(get: { round.version }, set: { value in tasks.editRound { $0.version = value } }),
                               placeholder: "Version", label: "Version for the next round", mono: true,
                               onSubmit: { _ in if ready { tasks.confirmRound() } }, onCancel: { tasks.cancelRound() })
                     if round.fromChangelog {
                         Text("from CHANGELOG.md").font(Typeface.meta()).foregroundStyle(Palette.faint).fixedSize()
                     }
                 }),
                 extra: AnyView(VStack(alignment: .leading, spacing: 6) {
                     Toggle("Clear Result lines", isOn: Binding(get: { round.clearResults },
                                                                set: { value in tasks.editRound { $0.clearResults = value } }))
                         .toggleStyle(.checkbox)
                     if !summary.failed.isEmpty {
                         Text("Log failures in \(bugsName)\(round.bugsExists ? "" : " (new)"):")
                             .foregroundStyle(Palette.text)
                         ForEach(summary.failed, id: \.line) { test in
                             let logged = round.logged.contains(test.label)
                             HStack(spacing: 6) {
                                 Toggle(test.id.map { "\($0). \(test.name)" } ?? test.name, isOn: Binding(
                                     get: { round.picked.contains(test.label) },
                                     set: { on in tasks.editRound { if on { $0.picked.insert(test.label) } else { $0.picked.remove(test.label) } } }))
                                     .toggleStyle(.checkbox)
                                     .lineLimit(1)
                                     .disabled(logged)
                                 if logged {
                                     Text("already there").font(Typeface.meta()).foregroundStyle(Palette.faint).fixedSize()
                                 }
                             }
                             .padding(.leading, 16)
                         }
                     }
                 }
                 .font(Typeface.prose())
                 .foregroundStyle(Palette.dim)))
            .padding(.bottom, 2)
    }
}

struct ProgressLine: View {
    let progress: (done: Int, total: Int)

    var body: some View {
        if progress.total > 0 {
            HStack(spacing: 10) {
                ProgressBar(fraction: Double(progress.done) / Double(progress.total))
                Text("\(progress.done) / \(progress.total)")
                    .font(Typeface.meta())
                    .monospacedDigit()
                    .foregroundStyle(Palette.dim)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.3), value: progress.done)
            }
            .padding(.horizontal, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(progress.done) of \(progress.total) done")
        }
    }
}
