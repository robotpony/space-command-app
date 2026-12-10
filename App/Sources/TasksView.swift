import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The Tasks tab: the focus card (or the day's prompt), any interrupted
/// writes, then the scope's groups by project.
struct TasksView: View {
    /// Today with nothing in it says what it lists.
    static let emptyToday = "Nothing for today. Today lists your focus, #p0 and #p1, and lines added or changed in the last two days."

    let state: PanelState
    let tasks: TasksController
    /// For Today's line showing the latest copy.
    var clipboard: ClipboardController?
    @Environment(\.posts) private var posts
    /// How many lines the list holds past the first `TaskLines.first`, for
    /// the view it was grown in: another scope, search or Show starts over.
    @State private var grown: (view: String, count: Int) = ("", 0)
    /// Stale's Snooze All › Pick a Date…'s calendar.
    @State private var pickingAllDate = false
    #if DEBUG
    @MainActor private static var openedAddTask = false
    #endif

    /// What the list's length is kept for: its scope, search and Show.
    private var lineView: String {
        "\(state.tab)\u{0}\(state.tasksScope)\u{0}\(state.query)\u{0}\(String(describing: state.listFile))\u{0}\(state.showsTasks)\(state.showsIdeas)\(state.showsSnoozed)"
    }

    /// The lines laid out: the first `TaskLines.first`, plus however many
    /// scrolling near the end, or the arrow keys, have added.
    private var lineLimit: Int {
        TaskLines.first + (grown.view == lineView ? grown.count : 0)
    }

    private func grow(to count: Int) {
        let more = max(count - TaskLines.first, 0)
        if grown.view != lineView || grown.count < more { grown = (lineView, more) }
    }

    var body: some View {
        #if DEBUG
        let _ = TaggedText.bodies["TasksView", default: 0] += 1
        #endif
        let library = tasks.library
        if library.nothingGranted {
            EmptyNote(text: "Add a folder to see its tasks.", action: ("Open Settings…", state.showSettings))
        } else {
            chosen
        }
    }

    @ViewBuilder private var chosen: some View {
        if state.onBoard {
            ProjectBoard(state: state, tasks: tasks)
        } else {
            content(scope)
                // Select your #focus: headings, phases and project names pick too.
                .environment(\.focusPick, tasks.picking == nil ? nil : { tasks.pickBlock($0) })
        }
    }

    /// A project that's gone falls back to Today.
    private var scope: TaskList.Scope {
        tasks.scope(named: state.tasksScope) ?? .today
    }

    @ViewBuilder private func content(_ scope: TaskList.Scope) -> some View {
        let search = SearchQuery(state.query)
        // Today's filter bar choice (docs/design/tasks.md, Today's filters).
        // Tasks' Snoozed choice draws as Today's does, in blocks.
        let choice: PanelState.TodayShow = scope == .today ? state.todayShow : state.showsSnoozed ? .snoozed : .all
        // Today with a project picked: what's next, under its card.
        let home = choice == .all && search.isEmpty ? state.todayProject : nil
        // Snoozed, and New with its Unsnoozed today, are lists in blocks.
        if let live = choice == .snoozed || choice == .new ? tasks.list(in: state)
            : tasks.list(scope, tasks: state.showsTasks, ideas: state.showsIdeas, search: search,
                         files: state.listFile, within: state.todayProject, pick: TasksController.pick(choice))
            .map({ TasksController.showsP0Card(scope, state: state) ? tasks.withP0($0, tasks: state.showsTasks, ideas: state.showsIdeas) : $0 }) {
            // A ticked row that moves holds its place a moment first, and a
            // row a file change took out fades before the list closes up.
            let list = home != nil ? live : tasks.shown(live, view: "\(state.tab)|\(state.tasksScope)|\(state.showsTasks)|\(state.showsIdeas)|"
                                       + "\(state.query)|\(String(describing: state.listFile))|\(choice)")
            let selection = home != nil ? nil : tasks.selection(in: list)
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // The tour finished: onboarding's last word, leading Tasks
                        // on All or the tour's project.
                        if search.isEmpty, Tour.shared.cardBelongs(in: scope), let snapshot = tasks.library.snapshot,
                           Tour.shared.showsCard(in: snapshot) {
                            TourDoneCard()
                        }
                        // While searching, only the results show, under the
                        // focus card: the other cards wait (question 40).
                        if search.isEmpty {
                            ForEach(tasks.library.interrupted, id: \.id) { write in
                                InterruptedCard(write: write, tasks: tasks)
                            }
                        }
                        if search.isEmpty, choice == .all {
                            ObsidianHintCard()
                            // Under the focus card and progress, so focus still
                            // leads; its rows stay in their groups too.
                            // Its rows come from the list, so they hold and select as rows do.
                            if !list.p0.isEmpty { P0Card(list: list, selection: selection, tasks: tasks) }
                            if scope == .today || scope == .all, let snapshot = tasks.library.snapshot {
                                ForEach(snapshot.tagChoices, id: \.self) { tag in
                                    TagChoiceCard(tag: tag, candidates: snapshot.tagCandidates(tag), tasks: tasks)
                                }
                            }
                        }
                        // Tests go with the tasks they'd be run for (panel.md).
                        if search.isEmpty, choice == .all, case .project(let ref) = scope,
                           let found = tasks.library.snapshot?.testFolders.first(where: { $0.project == ref }) {
                            TestFoldersCard(suggestion: found, tasks: tasks)
                        }
                        if let home {
                            ProjectNext(project: home, state: state, tasks: tasks, clipboard: clipboard)
                        } else {
                        switch choice {
                        case .drafts:
                            todayDrafts()
                        case .stale:
                            staleBlocks(list, scope: scope, selection: selection)
                        case .snoozed:
                            snoozedBlocks(list, scope: scope, selection: selection)
                        case .new where list.block(TasksController.unsnoozedBlock) != nil:
                            newBlocks(list, scope: scope, selection: selection)
                        case .all, .top, .new, .projects:
                            // While catching up, last launch's lists can be short of
                            // what this one finds: no "nothing here" note (T218).
                            if list.groups.isEmpty, list.quietGroups == 0, list.foldedGroups.isEmpty,
                               !search.isEmpty || !tasks.library.catchingUp {
                                EmptyNote(text: !search.isEmpty ? "No matching tasks."
                                              : choice == .top ? "Nothing is #p0 or #p1."
                                              : choice == .new ? "Nothing new or changed since this morning."
                                              : scope == .today ? Self.emptyToday : "Nothing to do here.")
                            } else if scope == .today, choice == .all, search.isEmpty, list.filledFromRecent {
                                // Why lines that aren't new are here (BUGS.md, Today after a first run).
                                EmptyNote(text: "Little is new yet, so these are from your most recently changed files.")
                            }
                            // One lazy list of every group's lines, so only those on
                            // screen are built and laid out, however many match.
                            groupLines(list, scope: scope, selection: selection)
                        }
                        }
                    }
                    // Room for the focus card's glow, which the scroll view clips.
                    .padding(.vertical, 8)
                    // A click on a result gives the list the keyboard, with
                    // search left open, so the row keys act on the row.
                    .simultaneousGesture(TapGesture().onEnded { state.leaveSearchField() }, isEnabled: state.searchFocused)
                    .dragsPanelBehind()
                }
                .scrollIndicators(.never)
                .fadesWhereCutOff()
                .padding(.top, -8)
                .onHover { tasks.pointerInList = $0 }
                #if DEBUG
                // --add-task opens the first group's new-task row, for --snapshot.
                .task {
                    guard CommandLine.arguments.contains("--add-task"), !Self.openedAddTask,
                          let group = list.groups.first(where: { tasks.newTaskTarget($0) != nil }) else { return }
                    Self.openedAddTask = true
                    tasks.toggleAdding(group)
                }
                // --squash-phase <name> opens Squash Phase's card on that phase, for --snapshot.
                .task {
                    let arguments = CommandLine.arguments
                    guard let at = arguments.firstIndex(of: "--squash-phase"), at + 1 < arguments.count, tasks.squashing == nil,
                          let section = list.groups.lazy.flatMap(\.sections).first(where: { $0.phases != nil }),
                          let index = section.phases?.firstIndex(where: { $0.name == arguments[at + 1] }) else { return }
                    // A finished phase in the fold: the fold opens too.
                    if section.phases?[index].isComplete == true, !tasks.isPlanFoldOpen(section.file) { tasks.togglePlanFold(section.file) }
                    tasks.openPhaseSquash(index, of: section)
                }
                #endif
                // Only as far as it takes to show the selected row.
                .onChange(of: selection) { old, row in
                    guard let row else { return }
                    let lines = TaskLines(list).lines
                    let id = TaskLines.ID.row(row)
                    guard let at = lines.firstIndex(where: { $0.id == id }) else { return }
                    // A row past the lines laid out brings them, and a few after it.
                    if at >= lineLimit { grow(to: at + TaskLines.step / 4) }
                    // Going up, the line two above it comes into view, so the
                    // row clears the fade under the pinned card (question 101).
                    let before = old.flatMap { old in lines.firstIndex { $0.id == .row(old) } }
                    let target = before.map { $0 > at } == true ? lines[max(at - 2, 0)].id : id
                    // Again once it's laid out: the lazy stack scrolls by
                    // estimated heights for rows it hasn't built yet, which
                    // can leave the row just out of view.
                    DispatchQueue.main.async {
                        scroller.scrollTo(target)
                        DispatchQueue.main.async { scroller.scrollTo(target) }
                    }
                }
            }
            // The card and the progress line stay put; only the list scrolls
            // (docs/design/focus.md, pinned).
            .pinned {
                // A project's view, its page on Today or Tasks with it
                // picked, leads with the current focus, wherever it is, so
                // you don't lose sight of it (T256, docs/design/focus.md ›
                // The focus card never folds).
                if state.todayProject != nil || scope != .today && scope != .all {
                    TodaysFocus(state: state, tasks: tasks)
                } else if FocusLead.shows(list, tasks: tasks) {
                    PinnedCard { FocusLead(list: list, tasks: tasks).unmarked() }
                        .snapshotPart("focus#card")
                }
                if let project = state.cardProject {
                    ProjectCard(project: project, state: state, tasks: tasks)
                        .id(project)
                }
                // Today's home: the draft in progress and the latest copy,
                // lines under the focus card (questions 2, 47); Quiet Mode
                // hides them. With a project picked, `ProjectNext` has them.
                if state.tab == .today, home == nil, choice == .all, search.isEmpty, !Preferences.shared.quietMode {
                    let pick = state.todayProject
                    // It drops off on Squash clipboard copies' delay, redrawn
                    // when that comes (question 46).
                    if Preferences.shared.draftInToday, let posts, let shown = posts.draftInProgress(within: pick) {
                        TimelineView(.explicit([PostsController.dropsOff(shown.modified ?? .now)])) { context in
                            if let draft = posts.todayDraft(within: pick, now: context.date) {
                                TodayLine(tab: .posts, text: draft.title, date: draft.modified ?? .now, label: "Draft in progress") {
                                    switch draft {
                                    case .post(let post, _):
                                        state.tab = .posts
                                        posts.enter(post, state: state)
                                    // A note opens in its editor, as its row's click does.
                                    case .note(let note):
                                        posts.open(note.file)
                                    }
                                }
                            }
                        }
                    }
                    if Preferences.shared.latestCopyInToday, let clipboard,
                       let latest = clipboard.entries.first(where: { entry in
                           pick == nil || entry.project.flatMap(clipboard.filed) == pick }) {
                        TodayLine(tab: .clipboard, text: latest.display, date: latest.date, label: "Latest copy") {
                            clipboard.expanded = latest.id
                            state.tab = .clipboard
                        }
                    }
                }
                // It counts the scope, not what search found. With a project
                // picked, Tasks leads with its page's line and count, the
                // box too while it's the focus (T254).
                if state.showsTasks, search.isEmpty, choice == .all, home == nil {
                    if state.tab == .tasks, state.listFile == nil, case .project(let ref) = scope,
                       let tally = tasks.projectTally(ref) {
                        // While it's the focus, the card's box and count lead instead (T256).
                        if tasks.focus(of: ref) == nil {
                            ProjectCountLine(item: tally, tasks: tasks)
                                .snapshotPart("focus#progress")
                        }
                    } else {
                        ProgressLine(progress: TasksController.progress(of: list))
                            .snapshotPart("focus#progress")
                    }
                }
                // What a squash took, above the list (question 69); on
                // Today, Squash in Today's too (question 17).
                if let notices = tasks.notices {
                    if state.tab == .today {
                        SquashNoticeLine(kind: .today, notices: notices)
                        SquashNoticeLine(kind: .stale, notices: notices)
                    }
                    SquashNoticeLine(kind: .tasks, notices: notices)
                    SquashNoticeLine(kind: .phase, notices: notices)
                }
            }
        } else {
            EmptyNote(text: "Reading your folders…")
        }
    }

    /// Today's Drafts: every open draft, by place, last edited first.
    @ViewBuilder private func todayDrafts() -> some View {
        let groups = posts?.allDrafts(within: state.todayProject) ?? []
        if let posts, !groups.isEmpty {
            DraftCards(groups: groups, posts: posts, state: state)
        } else if !tasks.library.catchingUp {
            EmptyNote(text: "No drafts.")
        }
    }

    /// Today's Stale, block by block, each with its action on its line
    /// (docs/design/tasks.md, Today's filters, questions 28–36): tasks gone
    /// stale, snoozed long, drafts gone cold, failed tests, and what's
    /// finished but still showing.
    @ViewBuilder private func staleBlocks(_ list: TaskList, scope: TaskList.Scope, selection: TasksController.Row?) -> some View {
        let project = state.todayProject
        let why = "over \(Preferences.shared.staleDays) days"
        let stale = TasksController.listRows(of: list)
        let failed = tasks.failedBlock(within: project)
        let cold = posts?.allDrafts(within: project, before: TasksController.staleBefore()) ?? []
        let finished = tasks.todayFinished(within: project)
        let copies = clipboard?.oldCopies(in: project).count ?? 0
        if stale.isEmpty, failed == nil, cold.isEmpty, finished.isEmpty, copies == 0,
           !state.query.isEmpty || !tasks.library.catchingUp {
            EmptyNote(text: state.query.isEmpty ? "Nothing has gone stale." : "No matching tasks.")
        }
        if !stale.isEmpty {
            StaleBlockHead(title: "Stale", why: why, actions: [
                Choice(title: "Snooze All", action: {}, help: "Snooze each of these tasks",
                       menu: AnyView(SnoozeMenuItems(snooze: { tasks.snoozeAll(stale, until: $0) },
                                                     pickDate: { pickingAllDate = true }))),
                Choice(title: "Squash Stale", action: { tasks.squashStale(stale) },
                       help: "Hide these from Today until their lines change"),
            ])
            .popover(isPresented: $pickingAllDate, arrowEdge: .bottom) {
                SnoozeDatePicker { day in
                    pickingAllDate = false
                    if let day { tasks.snoozeAll(stale, until: day) }
                }
            }
            groupLines(list, scope: scope, selection: selection)
        }
        if let posts, !cold.isEmpty {
            // A draft is never squashed (question 17): no action.
            StaleBlockHead(title: "Gone cold", why: "drafts, \(why)", actions: [])
            DraftCards(groups: cold, posts: posts, state: state, cold: true)
                .padding(.horizontal, 12)
        }
        if let failed {
            let rows = TasksController.listRows(of: failed)
            StaleBlockHead(title: "Failed tests", why: nil, actions: [
                Choice(title: "Focus", action: { tasks.focusFailed(rows) }),
            ])
            groupLines(failed, scope: scope, selection: nil)
        }
        if !finished.isEmpty || copies > 0, let clipboard {
            let what = [finished.isEmpty ? nil : "\(finished.count) done \(finished.count == 1 ? "task" : "tasks")",
                        copies == 0 ? nil : "\(copies) old \(copies == 1 ? "copy" : "copies")"].compactMap(\.self)
            StaleBlockHead(title: "Finished", why: what.joined(separator: ", "), actions: [
                Choice(title: "Squash", action: { tasks.squashToday(finished, clipboard: clipboard, in: project) },
                       help: "Squash these, as Squash in Today does"),
            ])
        }
    }

    /// Snoozed, in two blocks (docs/design/tasks.md, Snooze dates, round 2):
    /// Waking, dated, soonest first, each with its day; then No date,
    /// oldest first, each with its age, in Amber past Stale after. On
    /// Today it's a sample, and each block's title goes to Tasks › Snoozed.
    @ViewBuilder private func snoozedBlocks(_ list: TaskList, scope: TaskList.Scope, selection: TasksController.Row?) -> some View {
        let today = state.tab == .today
        let waking = list.block(nil)
        let undated = list.block(TasksController.noDateBlock)
        let open: (() -> Void)? = today ? { state.openSnoozedTasks() } : nil
        if let text = tasks.unsnoozed?.text {
            UnsnoozedLine(text: text, tasks: tasks)
        }
        if waking == nil, undated == nil, !state.query.isEmpty || !tasks.library.catchingUp {
            EmptyNote(text: !state.query.isEmpty ? "No matching tasks."
                      : "Nothing snoozed.")
        }
        if let waking {
            StaleBlockHead(title: today ? "Waking this week" : "Waking", why: today ? nil : "soonest first", actions: [], open: open)
            groupLines(waking, scope: scope, selection: selection)
        }
        if let undated {
            let rows = TasksController.listRows(of: undated)
            StaleBlockHead(title: today ? "Snoozed long" : "No date",
                           why: today ? "no date, over \(Preferences.shared.staleDays) days" : "oldest first",
                           actions: today ? [Choice(title: "Squash Stale", action: { tasks.squashStale(rows) },
                                                    help: "Hide these from Snoozed until their lines change")] : [],
                           open: open)
            groupLines(undated, scope: scope, selection: selection)
        }
    }

    /// New, led by Unsnoozed today: what woke from a dated snooze this
    /// morning, then what changed today (Snooze dates, round 2, B).
    @ViewBuilder private func newBlocks(_ list: TaskList, scope: TaskList.Scope, selection: TasksController.Row?) -> some View {
        if let woke = list.block(TasksController.unsnoozedBlock) {
            StaleBlockHead(title: "Unsnoozed today", why: nil, actions: [], symbol: "sunrise", tint: Palette.sage)
            groupLines(woke, scope: scope, selection: selection)
        }
        if let changed = list.block(nil) {
            StaleBlockHead(title: "Changed today", why: nil, actions: [])
            groupLines(changed, scope: scope, selection: selection)
        }
    }

    /// Every group's lines, drawn by `TaskGroupLines`, which a project's
    /// focus detail shares (T230).
    private func groupLines(_ list: TaskList, scope: TaskList.Scope, selection: TasksController.Row?) -> some View {
        TaskGroupLines(state: state, tasks: tasks, list: list, scope: scope, selection: selection,
                       limit: lineLimit, grow: { grow(to: $0) })
    }

    static func colour(_ tone: HealthSignal.Tone) -> Color {
        switch tone {
        case .healthy: Palette.moss
        case .attention: Palette.amber
        case .suggestion: Palette.sage
        }
    }
}
