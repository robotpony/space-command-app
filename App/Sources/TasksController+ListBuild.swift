import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

extension TasksController {
    /// A focus seen today puts its prompt away for the day, and the one
    /// leading Today or All tasks is remembered, to lead again tomorrow.
    /// `tasks` and `ideas` are the scope menu's filters, and `search` what's
    /// typed in search. `looking` builds it for a look only (the picker's
    /// Today), leaving the prompts, arrivals and held rows as they were.
    func list(_ scope: TaskList.Scope, tasks: Bool = true, ideas: Bool = false, search: SearchQuery = SearchQuery(""),
              files: ShowFile? = nil, within project: RootPath? = nil, pick: TaskList.Pick? = nil,
              looking: Bool = false, now: Date = Date()) -> TaskList? {
        #if DEBUG
        TaggedText.bodies["list()", default: 0] += 1
        #endif
        guard let snapshot = library.snapshot else { return nil }
        // Skip and Focus Now on a peeked item write nothing, so the list
        // follows the prompts' changes, not only the files'.
        _ = promptsChanged
        let day = FocusPrompts.day(now)
        var seen = prompts
        let open = snapshot.openFocusItems()
        var kept = kept.within(Set(snapshot.roots.map(\.id)))
        var ended: TaskList.EndedBlock?
        #if DEBUG
        // `--focus-project <name>`: that project is the focus for the run, unsaved.
        let arguments = CommandLine.arguments
        if let at = arguments.firstIndex(of: "--focus-project"), at + 1 < arguments.count {
            kept.projects.formUnion(snapshot.projects.filter { $0.project.name == arguments[at + 1] }.map(\.ref))
        }
        // `--focus-p0s`: every open #p0 is the focus for the run, unsaved.
        if arguments.contains("--focus-p0s") { kept.p0s = true }
        // `--focus-failed <name>` and `--offer-failed <name>`: that project's
        // test file's failed tests as the focus, or offered as a section of
        // them ending would, for the run, unsaved.
        for flag in ["--focus-failed", "--offer-failed"] {
            guard let at = arguments.firstIndex(of: flag), at + 1 < arguments.count,
                  let project = snapshot.projects.first(where: { $0.project.name == arguments[at + 1] })?.ref,
                  let file = snapshot.items.first(where: { $0.project == project && $0.item.testState == .fail })?.file else { continue }
            let failed = TaskList.failedTests(in: file, of: snapshot)
            if flag == "--focus-failed" {
                kept.tests.append(FailedTests(file: file, tests: failed))
            } else if scope == .project(project) {
                ended = TaskList.EndedBlock(key: TaskList.sectionKey(file, heading: "\u{0}none"), group: TaskList.promptID(scope),
                                                 file: file, line: 0, failed: failed)
            }
        }
        #endif
        let setToday = seen.saw(Set(open.map(TaskList.Key.init)).union(kept.keys), on: day)
        let group = scope == .today || scope == .all ? leadOffer : TaskList.promptID(scope)
        let offer = group.flatMap { offers[$0] }
        if let block = offer?.ended { ended = block }
        let offered = offer.flatMap { offer in snapshot.items.first { TaskList.Key($0) == offer.key } }
        // Read so the list is built again when a finished row's time comes.
        _ = clock
        _ = editingReleased
        let live = TaskList.editing(in: snapshot, now: now)
        let editing: [RootPath: Date]
        if looking {
            editing = pointerInList ? heldEditing ?? lastEditing : live
        } else if pointerInList {
            editing = heldEditing ?? lastEditing
            heldEditing = editing
            if live != editing { editingMoved = true }
        } else {
            editing = live
            lastEditing = live
        }
        let request = SearchRequest(refresh: library.refreshes, scope: scope, tasks: tasks, ideas: ideas, search: search,
                                    finished: finished, opened: moreOpen, foldOpen: foldOpen || project != nil,
                                    heldBefore: scope == .today && search.isEmpty ? heldBack : [], setToday: setToday,
                                    carried: prompts.carried(on: day), queue: prompts.queue, skipped: prompts.skipped(on: day),
                                    offered: offered, fromRow: offer?.fromRow ?? false, ended: ended, notNow: notNow,
                                    clearFinished: Preferences.shared.clearFinished, rolledBack: rolledBack,
                                    phaseStates: planPhaseStates, files: files, kept: kept, editing: editing,
                                    pick: pick, project: project)
        // A search is built off the main thread (question 147); the rest here.
        // A search put away is forgotten, so the next never opens on its results.
        if looking { return cachedBuild(request, snapshot, now: now).built.list }
        if search.isEmpty { searchDone = nil; searchNext = nil }
        let (built, fresh) = search.isEmpty ? cachedBuild(request, snapshot, now: now) : (searched(request, snapshot, now: now), true)
        let list = built.list
        // Only for a list built afresh: a body pass that draws the same list
        // again changes nothing (CR-19).
        if fresh {
            scheduleClear(list.nextClear)
            if scope == .today, search.isEmpty { noteArrivals(list, now: now) }
        }
        var shown = list
        // Quiet Mode: All tasks ends with its quiet projects folded away;
        // search still finds everything (docs/design/projects.md).
        if scope == .all, search.isEmpty, Preferences.shared.quietMode {
            let quiet = quietProjects
            let quietGroups = list.groups.filter { $0.project.map(quiet.contains) == true }
            if !quietGroups.isEmpty {
                shown.groups = list.groups.filter { $0.project.map(quiet.contains) != true } + (quietOpen ? quietGroups : [])
                shown.quietGroups = quietGroups.count
                shown.firstQuietGroup = quietOpen ? quietGroups.first?.id : nil
            }
        }
        // Today with a project picked: that project's groups (step 1 of
        // the picker; Today's own home comes next).
        if let project {
            shown.groups = shown.groups.filter { $0.project == project }
            shown.foldedGroups = []
            shown.foldedProjects = []
            shown.foldedRows = 0
        }
        // A choice on Today's filter bar: its own rows under Today's card
        // (docs/design/tasks.md, Today's filters).
        if let picked = built.picked {
            shown.groups = picked.groups
            shown.stamps = picked.stamps
            shown.foldedGroups = []
            shown.foldedProjects = []
            shown.foldedRows = 0
            shown.firstFoldedGroup = nil
            shown.foldedFinished = []
            shown.quietGroups = 0
            shown.firstQuietGroup = nil
            shown.filledFromRecent = false
        }
        for group in list.groups where group.focus != nil && group.project != nil {
            seen.putAway(group.id, on: day)
        }
        if let focus = list.focus {
            if let id = list.promptID { seen.putAway(id, on: day) }
            if scope == .today || scope == .all { seen.led(by: TaskList.Key(focus), on: day) }
        }
        if seen != prompts {
            prompts = seen
            savePromptsSoon()
        }
        return shown
    }

    /// The lists built lately, by what they were built from, the minute and
    /// the clear clock: a body pass that asks for one again gets it without
    /// building (CR-25). A few, since one pass can build several scopes.
    struct BuildKey: Equatable {
        var request: SearchRequest
        var minute: Int
        var clock: Date
    }
    private static let buildsKept = 6

    private func cachedBuild(_ request: SearchRequest, _ snapshot: IndexSnapshot, now: Date) -> (built: Built, fresh: Bool) {
        let key = BuildKey(request: request, minute: Int(now.timeIntervalSinceReferenceDate / 60), clock: clock)
        if let found = builds.first(where: { $0.key == key }) { return (found.built, false) }
        let built = Self.build(request, snapshot, now: now)
        // A new snapshot makes every older build stale.
        builds.removeAll { $0.key.request.refresh != request.refresh }
        builds.insert((key, built), at: 0)
        if builds.count > Self.buildsKept { builds.removeLast(builds.count - Self.buildsKept) }
        return (built, true)
    }

    private func savePromptsSoon() {
        guard !promptsSaveQueued else { return }
        promptsSaveQueued = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            promptsSaveQueued = false
            savePrompts()
        }
    }

    /// What a list is built from, but the snapshot and the time: a search's
    /// result is kept for the request it answers.
    struct SearchRequest: Equatable, Sendable {
        var refresh: Int
        var scope: TaskList.Scope
        var tasks: Bool
        var ideas: Bool
        var search: SearchQuery
        var finished: Set<TaskList.Key>
        var opened: Set<String>
        var foldOpen: Bool
        var heldBefore: Set<TaskList.Key>
        var setToday: Set<TaskList.Key>
        var carried: TaskList.Key?
        var queue: [FocusPrompts.Placement]
        var skipped: [TaskList.Key]
        var offered: IndexedItem?
        var fromRow: Bool
        var ended: TaskList.EndedBlock?
        var notNow: Set<TaskList.Key>
        var clearFinished: ClearFinished
        var rolledBack: Set<TaskList.Key>
        var phaseStates: [RootPath: [String: Bool]]
        var files: ShowFile?
        var kept: KeptFocus
        var editing: [RootPath: Date]
        var pick: TaskList.Pick?
        var project: RootPath?

        /// The same list in view, whatever's typed and whatever changed.
        func sameView(_ other: SearchRequest) -> Bool {
            scope == other.scope && tasks == other.tasks && ideas == other.ideas && files == other.files
                && pick == other.pick && project == other.project
        }
    }

    struct Built: Sendable {
        var request: SearchRequest
        var list: TaskList
        /// Today's filter bar choice's own rows, when one is picked.
        var picked: TaskList?
        /// How long it took, in ms, for `--search-bench`.
        var took: Double
        /// Its place in the order the lists were asked for.
        var asked = 0
    }

    nonisolated static func build(_ r: SearchRequest, _ snapshot: IndexSnapshot, now: Date) -> Built {
        let start = CFAbsoluteTimeGetCurrent()
        let list = Timing.measure(r.search.isEmpty ? "List build" : "Search build", "\(r.scope)") { TaskList.build(snapshot, scope: r.scope, tasks: r.tasks, ideas: r.ideas, search: r.search, keep: r.finished,
                                  budget: .today, opened: r.opened, foldOpen: r.foldOpen, heldBefore: r.heldBefore,
                                  setToday: r.setToday, carried: r.carried, queue: r.queue, skipped: r.skipped,
                                  finished: r.offered, fromRow: r.fromRow, ended: r.ended, notNow: r.notNow,
                                  clearFinished: r.clearFinished, rolledBack: r.rolledBack, phaseStates: r.phaseStates,
                                  files: r.files, kept: r.kept, editing: r.editing, now: now) }
        let picked = r.pick.map { pick in
            TaskList.build(snapshot, scope: .all, search: r.search, keep: r.finished, clearFinished: r.clearFinished,
                           rolledBack: r.rolledBack, kept: r.kept, pick: pick, within: r.project, now: now)
        }
        return Built(request: r, list: list, picked: picked, took: (CFAbsoluteTimeGetCurrent() - start) * 1000)
    }

    /// A search whose last build in the same view took this long, in ms,
    /// or more builds in the background.
    static let backgroundAfter = 20.0

    /// A search's list: its own when built, else the last one in the same
    /// view while this one builds in the background, one build at a time,
    /// the newest asked for next. Only a search's first keystroke, with
    /// nothing to show yet, builds here.
    private func searched(_ request: SearchRequest, _ snapshot: IndexSnapshot, now: Date) -> Built {
        _ = searchArrivals
        if let done = searchDone, done.request == request { return done }
        // A build quicker than a frame is made here: built in the background,
        // the list would be drawn twice, with the last results and then its
        // own, which costs more than the build (question 148).
        if let done = searchDone, done.request.sameView(request), done.took >= Self.backgroundAfter {
            if searchNext?.request != request {
                searchAsked += 1
                searchNext = (request, snapshot, now, searchAsked)
                startSearch()
            }
            return done
        }
        var made = Self.build(request, snapshot, now: now)
        searchAsked += 1
        made.asked = searchAsked
        searchNext = nil
        searchDone = made
        lastSearchBuild = made.took
        return made
    }

    private func startSearch() {
        guard !searchRunning, let next = searchNext else { return }
        searchRunning = true
        Task.detached(priority: .userInitiated) { [weak self] in
            var made = TasksController.build(next.request, next.snapshot, now: next.now)
            made.asked = next.asked
            await self?.searchBuilt(made)
        }
    }

    private func searchBuilt(_ made: Built) {
        searchRunning = false
        if searchNext?.request == made.request { searchNext = nil }
        // One built here since it was asked for is newer.
        guard made.asked > (searchDone?.asked ?? 0) else { return startSearch() }
        searchDone = made
        lastSearchBuild = made.took
        searchArrivals += 1
        startSearch()
    }

    func toggleMore(_ group: TaskList.Group) {
        if moreOpen.contains(group.id) { moreOpen.remove(group.id) } else { moreOpen.insert(group.id) }
    }

    private func noteArrivals(_ list: TaskList, now: Date) {
        for key in list.budgeted.intersection(heldBack) { arrivals[key] = now }
        arrivals = arrivals.filter { now.timeIntervalSince($0.value) < 2 }
        heldBack = list.heldBack
    }

    /// Whether the budget just let `item` in, or a file change brought it.
    func arrived(_ item: IndexedItem) -> Bool {
        arrivals[TaskList.Key(item)].map { Date().timeIntervalSince($0) < 2 } == true
    }

    // MARK: Rows a file change brings in and takes out

    /// Past this many rows at once (a checkout, a folder added) the list
    /// just changes: motion is for noticing a few.
    private static let noticed = 12

    /// The list the Tasks tab draws for `view`: a completion's hold, or a
    /// file change's leaving rows, or the live list. A refresh that brings
    /// rows in marks them arrived, so they open from nothing; one that takes
    /// rows out keeps the list as it was while they fade over 0.2 s, then
    /// the rows around close the gap (Items arriving from a file change).
    func shown(_ live: TaskList, view: String) -> TaskList {
        _ = leaveSteps
        let list = displayed(live)
        let refresh = library.refreshes
        defer { lastShown = (view, refresh, live) }
        if let leaving, leaving.view != view { self.leaving = nil }
        // A completion's own motion leads, and the first scan isn't news.
        guard hold == nil, library.adding.isEmpty,
              let last = lastShown, last.view == view, last.refresh != refresh else {
            return leaving?.list ?? list
        }
        let before = Self.groupRows(last.list), after = Self.groupRows(live)
        let came = Self.new(after, since: before), went = Self.new(before, since: after)
        if (1...Self.noticed).contains(came.count) {
            let now = Date()
            for key in came { arrivals[key] = now }
        }
        if (1...Self.noticed).contains(went.count), leaving == nil {
            leaves += 1
            let id = leaves
            leaving = (view, last.list, went, id)
            Task { [weak self] in
                // Drawn as they were first, then faded.
                try? await Task.sleep(for: .milliseconds(20))
                guard self?.leaving?.id == id else { return }
                withAnimation(Motion.fade) { self?.leavingFaded = true }
                try? await Task.sleep(for: .milliseconds(200))
                guard let self, self.leaving?.id == id else { return }
                self.leaving = nil
                withAnimation(Motion.move) {
                    self.leavingFaded = false
                    self.leaveSteps += 1
                }
            }
        }
        return leaving?.list ?? list
    }

    /// A file change's row, fading out of the list as it was.
    func isLeaving(_ item: IndexedItem) -> Bool {
        guard leavingFaded, let leaving else { return false }
        return leaving.keys.contains(TaskList.Key(item))
    }

    private static func groupRows(_ list: TaskList) -> [IndexedItem] {
        list.groups.flatMap { $0.sections.flatMap(\.rows) }
    }

    /// The rows in `rows` that `earlier` didn't have: not by text, as a
    /// line moved by an edit above it, nor edited in place (a priority set,
    /// a tag added), its line's earlier row gone.
    private static func new(_ rows: [IndexedItem], since earlier: [IndexedItem]) -> Set<TaskList.Key> {
        let keys = Set(earlier.map(TaskList.Key.init)), now = Set(rows.map(TaskList.Key.init))
        let byLine = Dictionary(earlier.map { ($0.rowID, TaskList.Key($0)) }, uniquingKeysWith: { first, _ in first })
        return Set(rows.filter { row in
            let key = TaskList.Key(row)
            if keys.contains(key) { return false }
            if let was = byLine[row.rowID], !now.contains(was) { return false }
            return true
        }.map(TaskList.Key.init))
    }

    /// The finished rows whose time to clear has come since the last
    /// count go to the notice (question 70). Called as the clear timer
    /// fires and as the panel comes up.
    func noteRollOff(now: Date = Date()) {
        guard let snapshot = library.snapshot else { return }
        let clear = Preferences.shared.clearFinished
        let from = rollCounted
        rollCounted = now
        let went = snapshot.items.filter { indexed in
            guard indexed.item.isDone, !indexed.squashed, !indexed.doneBeforeFirstRead, let done = indexed.doneSince,
                  [.todo, .bug, .idea, .triage].contains(indexed.item.kind) else { return false }
            let clears = clear.clears(doneAt: done)
            return clears > from && clears <= now && !rolledBack.contains(TaskList.Key(indexed))
        }
        guard !went.isEmpty, let notices else { return }
        // On the undo list in turn, as Squash Done is (question 73).
        let part = SquashNotices.Part(count: went.count, automatic: true, sorted: went.count { $0.item.kind == .triage })
        let keys = Set(went.map(TaskList.Key.init))
        notices.add(.tasks, part)
        let undo = library.recordAppSide { [weak self, notices] in
            self?.rolledBack.formUnion(keys)
            notices.undid(.tasks, part: part.id)
        }
        notices.attach(.tasks, part: part.id, appSide: undo)
    }
    /// Wakes when the soonest finished row shown is due to clear, and
    /// rebuilds the lists with a fade, so a row in view fades out. A
    /// completion still pausing holds its list until it's done.
    private func scheduleClear(_ at: Date?) {
        guard let at else { return }
        if let timer = clearTimer, timer.isValid, timer.fireDate <= at { return }
        clearTimer?.invalidate()
        clearTimer = Timer.scheduledTimer(withTimeInterval: max(at.timeIntervalSinceNow, 0) + 0.05, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.clearTimer = nil
                self.noteRollOff()
                withAnimation(.easeOut(duration: 0.3)) { self.clock = Date() }
            }
        }
    }

    /// The card asks "What is your focus today?": no focus, tasks to pick
    /// from, and not yet put away today.
    func asksForFocus(_ list: TaskList) -> Bool {
        _ = promptsChanged
        guard list.focus == nil, !list.groups.isEmpty, let id = list.promptID else { return false }
        return prompts.asks(id, on: FocusPrompts.day(Date()))
    }

    /// The title's scope by name: Today, All tasks, or a project (vaults included).
    /// All projects is the board, not a list.
    func scope(named name: String) -> TaskList.Scope? {
        if name == PanelState.today { return .today }
        if name == PanelState.allTasks { return .all }
        return library.snapshot.flatMap { TaskList.scopes(in: $0).first { $0.name == name }?.scope }
    }

    /// The project a row is filed with by its tag, when it's shown in a
    /// group that isn't that project's: there it's read-only, since it's
    /// tracked in the other project (docs/architecture.md, Projects). Nil
    /// where it can be changed.
    func trackedElsewhere(_ item: IndexedItem, in group: TaskList.Group) -> RootPath? {
        guard let snapshot = library.snapshot else { return nil }
        let linked = item.item.categoryTags.compactMap { snapshot.tagLinks[$0]?.project }
        guard let first = linked.first else { return nil }
        if let project = group.project, linked.contains(project) { return nil }
        return first
    }

    /// A click on a row tracked in another project: that project's scope,
    /// with the row selected and scrolled to.
    func goTo(_ item: IndexedItem, in project: RootPath) {
        guard let name = scopeName(.project(project)) else { return }
        showScope(name)
        selected = Row(item, inProject: project)
    }

    func projectName(_ project: RootPath) -> String {
        library.snapshot?.project(project)?.project.name ?? (project.path as NSString).lastPathComponent
    }

    /// The name a scope has in the Tasks scope menu.
    func scopeName(_ scope: TaskList.Scope) -> String? {
        switch scope {
        case .today: PanelState.today
        case .all: PanelState.allTasks
        default: library.snapshot.flatMap { TaskList.scopes(in: $0).first { $0.scope == scope }?.name }
        }
    }

    /// Quiet Mode's projects (`IndexSnapshot.quietProjects`), on the
    /// stale threshold in Settings › General.
    var quietProjects: Set<RootPath> {
        library.snapshot?.quietProjects(staleDays: Preferences.shared.staleDays) ?? []
    }

    /// The quiet projects' scope names, for the scope menus' Quiet fold.
    var quietScopeNames: Set<String> {
        Set(quietProjects.compactMap { scopeName(.project($0)) })
    }

    /// Just the projects, named as in Tasks: the Clipboard tab's scopes.
    var projectScopeNames: [String] {
        library.snapshot.map { TaskList.scopes(in: $0).compactMap { entry in
            if case .project = entry.scope { return entry.name } else { return nil }
        } } ?? []
    }

    /// How many listed projects each scope's project sits inside, by name,
    /// to indent it in the scope menu under its parent. A parent that isn't
    /// listed doesn't count, so nothing is indented under a stranger.
    func scopeDepths() -> [String: Int] {
        guard let snapshot = library.snapshot else { return [:] }
        let listed = TaskList.scopes(in: snapshot).compactMap { entry -> (String, RootPath)? in
            if case .project(let ref) = entry.scope { (entry.name, ref) } else { nil }
        }
        let refs = Set(listed.map(\.1))
        var depths: [String: Int] = [:]
        for (name, ref) in listed {
            var depth = 0
            var next = snapshot.project(ref)?.parent
            while let parent = next {
                if refs.contains(parent) { depth += 1 }
                next = snapshot.project(parent)?.parent
            }
            depths[name] = depth
        }
        return depths
    }

    /// The title's picker: every project, named as in the lists, under its
    /// folder, nested ones indented under their parent, with its kind and
    /// whether Quiet Mode folds it (questions 53–55).
    func pickerEntries() -> [PickerEntry] {
        guard let snapshot = library.snapshot else { return [] }
        let depths = scopeDepths()
        let quiet = Preferences.shared.quietMode ? quietProjects : []
        let listed = TaskList.scopes(in: snapshot).compactMap { entry -> RootPath? in
            if case .project(let ref) = entry.scope { ref } else { nil }
        }
        let entries = TaskList.scopes(in: snapshot).compactMap { entry -> PickerEntry? in
            guard case .project(let ref) = entry.scope else { return nil }
            let signals = snapshot.project(ref)?.project.signals ?? []
            let kind = signals.contains(.hugo) || signals.contains(.site) ? "site" : signals.contains(.git) ? "repo" : signals.contains(.vault) ? "vault" : "folder"
            // The nearest listed project it sits in, for its path under it.
            let parent = listed.filter { $0 != ref && $0.contains(ref) }.max { $0.path.count < $1.path.count }
            let short = parent.map { ref.path.dropFirst($0.path.isEmpty ? 0 : $0.path.count + 1) }.map(String.init)
            return PickerEntry(ref: ref, name: entry.name,
                               otherNames: snapshot.project(ref)?.project.allNames.filter { $0 != entry.name } ?? [],
                               folder: snapshot.roots.first { $0.id == ref.root }?.name ?? ref.root,
                               depth: depths[entry.name] ?? 0, kind: kind, quiet: quiet.contains(ref), short: short,
                               span: snapshot.health[ref]?.span)
        }
        // Folder by folder, in the order the folders were added.
        let order = Dictionary(snapshot.roots.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        return entries.enumerated().sorted { a, b in
            let (x, y) = (order[a.element.ref.root] ?? .max, order[b.element.ref.root] ?? .max)
            return x != y ? x < y : a.offset < b.offset
        }.map(\.element)
    }

    /// The picker's Today: the projects All today lists, in its order (the
    /// focus card's first), then those folded into its "N more in K
    /// projects" line, each once (docs/design/panel.md, Recent follows Today).
    func todayProjects(in state: PanelState) -> [RootPath] {
        // Today's, whatever Tasks' filter bar is set to.
        guard let list = list(.today, tasks: true, ideas: true, looking: true) else { return [] }
        var seen = Set<RootPath>()
        return (list.groups.compactMap(\.project) + list.foldedProjects).filter { seen.insert($0).inserted }
    }

    /// The list a Today or Tasks tab shows: its scope, filters, search and
    /// file choice, Today narrowed to the picked project.
    func list(in state: PanelState) -> TaskList? {
        // Today with a project picked lists its next tasks (`ProjectNext`).
        if let project = state.todayProject, state.todayShow == .all, state.query.isEmpty {
            // The focus's page lists every task, so the keys go through them all (T251).
            if focus(of: project) != nil { return list(.project(project)) }
            return next(in: project)?.list
        }
        let scope = scope(named: state.tasksScope) ?? .today
        // Snoozed lists in blocks, Waking then No date: Today's a sample,
        // Tasks' every snoozed item in its scope.
        if state.showsSnoozed {
            let project: RootPath? = if case .project(let ref) = scope { ref } else { nil }
            return snoozedList(within: state.tab == .today ? state.todayProject : project, sample: state.tab == .today,
                               search: SearchQuery(state.query))
        }
        let built = list(scope, tasks: state.showsTasks, ideas: state.showsIdeas,
             search: SearchQuery(state.query), files: state.listFile, within: state.todayProject,
             pick: state.tab == .today ? Self.pick(state.todayShow) : nil)
        if state.tab == .today, state.todayShow == .new {
            return withUnsnoozed(built, within: state.todayProject, search: SearchQuery(state.query))
        }
        guard let built, Self.showsP0Card(scope, state: state) else { return built }
        return withP0(built, tasks: state.showsTasks, ideas: state.showsIdeas)
    }

    /// Today's p0 card shows on Today's All, with nothing searched and no
    /// project picked.
    static func showsP0Card(_ scope: TaskList.Scope, state: PanelState) -> Bool {
        scope == .today && state.todayShow == .all && SearchQuery(state.query).isEmpty && state.todayProject == nil
    }

    /// `list` with the p0 card's rows, by the scope menu's filters.
    func withP0(_ list: TaskList, tasks: Bool, ideas: Bool) -> TaskList {
        guard let snapshot = library.snapshot else { return list }
        var list = list
        list.p0 = Self.p0(in: snapshot).filter { $0.item.kind == .idea ? ideas : tasks }
        return list
    }

    /// The group an item's row sits in, for a row on the p0 card: what its
    /// actions act on, as from the row itself. The card's own group when
    /// the item has no row in the list.
    func home(of item: IndexedItem, in group: TaskList.Group, of list: TaskList) -> TaskList.Group {
        guard group.id == TaskList.p0GroupID else { return group }
        let key = TaskList.Key(item)
        return list.groups.first { $0.sections.contains { $0.rows.contains { TaskList.Key($0) == key } } } ?? group
    }

    /// A project's next tasks, as a list of only those, with how many tasks
    /// are open in all.
    func next(in project: RootPath) -> (list: TaskList, open: Int)? {
        list(.project(project)).map { $0.narrowedToNext(keep: finished) }
    }

    /// The list Today's filter bar choice narrows to; nil for All and
    /// Drafts, which isn't tasks. Stale's blocks are built one by one.
    static func pick(_ show: PanelState.TodayShow, now: Date = Date()) -> TaskList.Pick? {
        switch show {
        case .all, .drafts, .projects, .snoozed: nil
        case .top: .top
        case .new: .new(since: Calendar.current.startOfDay(for: now))
        case .stale: .stale(before: staleBefore(now))
        }
    }

    /// Settings › General › Projects › Stale after, back from now.
    static func staleBefore(_ now: Date = Date()) -> Date {
        now.addingTimeInterval(-Double(Preferences.shared.staleDays) * 86_400)
    }

    /// The scope menu's projects, vaults among them, each name unique.
    var scopeNames: [String] {
        library.snapshot.map { TaskList.scopes(in: $0).map(\.name) } ?? []
    }

    /// The rows in view, for placing an undo's refusal: the card's, then
    /// the list's unless only the card is shown.
    func visibleRows(in scope: TaskList.Scope?, cardOnly: Bool = false, tasks: Bool = true,
                     ideas: Bool = false, search: SearchQuery = SearchQuery(""), files: ShowFile? = nil) -> [IndexedItem] {
        guard let scope, let list = list(scope, tasks: tasks, ideas: ideas, search: search, files: files) else { return [] }
        let card = list.focus.map { [$0] } ?? []
        return cardOnly ? card : card + list.groups.flatMap { $0.sections.flatMap(\.rows) }
    }

    // MARK: Ticks outside a held list

    /// `item` as drawn: in its ticked state while its tick holds.
    func drawn(_ item: IndexedItem) -> IndexedItem {
        guard let done = ticked[TaskList.Key(item)], done != item.item.isDone else { return item }
        var item = item
        item.item.status = done ? .done : .open
        return item
    }

    /// A tick outside a held list: drawn at once, written by `write` (a
    /// plain toggle unless given), held about 0.6 s and until the write is
    /// read back, two seconds at most, and then `after`, for a view the
    /// item leaves, such as a detail that closes. A test's box steps
    /// through three states, so it's written straight away.
    func tickInPlace(_ item: IndexedItem, write: (() -> Void)? = nil, after: (() -> Void)? = nil) {
        let key = TaskList.Key(item)
        guard item.item.testState == nil, item.fileFocus == nil else {
            (write ?? { self.toggle(item) })()
            after?()
            return
        }
        ticks += 1
        let id = ticks
        tickIDs[key] = id
        ticked[key] = !item.item.isDone
        let refreshes = library.refreshes
        (write ?? { self.toggle(item) })()
        Task { [weak self] in
            var waited = 0.0
            while let self, self.tickIDs[key] == id, self.library.refreshes == refreshes, waited < 2 {
                try? await Task.sleep(for: .milliseconds(100))
                waited += 0.1
            }
            try? await Task.sleep(for: .seconds(max(0.6 - waited, 0)))
            guard let self, self.tickIDs[key] == id else { return }
            self.tickIDs[key] = nil
            self.ticked[key] = nil
            if let after { withAnimation(.easeOut(duration: 0.2)) { after() } }
        }
    }

    // MARK: Holding a moved row

    /// The list to draw: the held one while a completion pauses or fades
    /// out, for the same view; otherwise `live`.
    func displayed(_ live: TaskList) -> TaskList {
        if hold?.list.promptID == live.promptID { latestLive = live }
        guard let hold, hold.phase != .arriving, hold.list.promptID == live.promptID else { return live }
        return hold.list
    }

    /// A held row or card while it's faded out, before it fades in at its
    /// new place.
    func isFading(_ item: IndexedItem) -> Bool {
        guard let hold, hold.phase != .holding else { return false }
        return hold.holds(item, in: hold.moving)
    }

    /// A finished row on the p0 card, fading out of it after the hold.
    func isLeavingCard(_ item: IndexedItem) -> Bool {
        guard let hold, hold.phase != .holding else { return false }
        return hold.holds(item, in: hold.leavingCard)
    }

    /// Ticking `item` (or, with nil, an undo whose items aren't known until
    /// it's read back): the list stays as shown, the item in its new state,
    /// for about 0.6 s and until the write is read back. Then, if the item
    /// sits elsewhere in the new list, it fades out over 0.2 s and in at
    /// its new place over 0.2 s, while the rows around it close the gap.
    /// The same under Reduce Motion, since fades are allowed.
    func holdInPlace(_ list: TaskList, flipping item: IndexedItem?) {
        holds += 1
        let id = holds
        let items = item.map { [($0.file, $0.item.anchor.text)] } ?? []
        hold = Hold(list: item.map { Self.flipping($0, in: list) } ?? list, items: items,
                    refreshes: library.refreshes, id: id)
        Self.traceHold(id, "starts on \(list.promptID ?? "?"), \(item.map { $0.item.anchor.text } ?? "an undo")")
        Task { [weak self] in
            // Until the write is read back, for two seconds at most.
            var waited = 0.0
            while let self, self.hold?.id == id, self.library.refreshes == self.hold?.refreshes, waited < 2 {
                try? await Task.sleep(for: .milliseconds(100))
                waited += 0.1
            }
            guard let self, var held = self.hold, held.id == id else { return }
            // An undo: what it changed is known now.
            if held.items.isEmpty {
                // Done or not, by file and text: one pass over the snapshot,
                // not one per row.
                struct Key: Hashable { var file: RootPath; var text: String }
                var done: [Key: Bool] = [:]
                for item in self.library.snapshot?.items ?? [] {
                    let key = Key(file: item.file, text: item.item.anchor.text)
                    if done[key] == nil { done[key] = item.item.isDone }
                }
                let changed = Self.rows(of: held.list).filter { row in
                    done[Key(file: row.file, text: row.item.anchor.text)].map { $0 != row.item.isDone } == true
                }
                guard !changed.isEmpty else { return self.hold = nil }
                held.items = changed.map { ($0.file, $0.item.anchor.text) }
                held.list = changed.reduce(held.list) { Self.flipping($1, in: $0) }
                self.hold = held
                waited = 0
            }
            try? await Task.sleep(for: .seconds(max(0.6 - waited, 0)))
            guard self.hold?.id == id else { return }
            guard let live = self.latestLive, case let (moving, card) = Self.moves(held, to: live),
                  !moving.isEmpty || !card.isEmpty else {
                Self.traceHold(id, "ends in place, read back after \(waited) s")
                return self.hold = nil
            }
            Self.traceHold(id, "\(moving.count) moving, \(card.count) leaving the p0 card")
            self.hold?.moving = moving
            self.hold?.leavingCard = card
            withAnimation(.easeOut(duration: 0.2)) { self.hold?.phase = .leaving }
            try? await Task.sleep(for: .milliseconds(200))
            guard self.hold?.id == id else { return }
            // The live list, the item still unseen, while the rows move
            // (at once under Reduce Motion; the fades stay).
            withAnimation(Motion.reduced ? nil : .snappy) { self.hold?.phase = .arriving }
            try? await Task.sleep(for: .milliseconds(250))
            guard self.hold?.id == id else { return }
            withAnimation(.easeIn(duration: 0.2)) { self.hold = nil }
            Self.traceHold(id, "ends")
        }
    }

    /// `--trace-windows`: each completion's hold, from its start to its end,
    /// so a hold that never ends shows (BUGS.md, Let Go in All tasks · Ideas).
    private static func traceHold(_ id: Int, _ step: String) {
        guard CommandLine.arguments.contains("--trace-windows") else { return }
        NSLog("[windows] hold %ld: %@", id, step)
    }

    /// The card's item and every row, in order.
    private static func rows(of list: TaskList) -> [IndexedItem] {
        (list.focus.map { [$0] } ?? []) + list.p0 + list.groups.flatMap { $0.sections.flatMap(\.rows) }
    }

    /// `list` with `item` drawn finished, or open again if it was finished.
    private static func flipping(_ item: IndexedItem, in list: TaskList) -> TaskList {
        func flipped(_ other: IndexedItem) -> IndexedItem {
            guard other.file == item.file, other.item.anchor.text == item.item.anchor.text else { return other }
            var other = other
            other.item.status = item.item.isDone ? .open : .done
            return other
        }
        var list = list
        list.focus = list.focus.map(flipped)
        list.p0 = list.p0.map(flipped)
        for g in list.groups.indices {
            list.groups[g].focus = list.groups[g].focus.map(flipped)
            for s in list.groups[g].sections.indices {
                list.groups[g].sections[s].rows = list.groups[g].sections[s].rows.map(flipped)
            }
        }
        return list
    }

    /// Where an item sits: on the card, or its group, section and place in it.
    private static func place(of item: (file: RootPath, text: String), in list: TaskList) -> String? {
        func matches(_ other: IndexedItem) -> Bool { other.file == item.file && other.item.anchor.text == item.text }
        if let focus = list.focus, matches(focus) { return "card" }
        for group in list.groups {
            for section in group.sections {
                if let at = section.rows.firstIndex(where: matches) { return "\(group.id)|\(section.id)|\(at)" }
            }
        }
        return nil
    }

    /// The held items that sit somewhere else in `live`, by their rows (and
    /// the focus card), and those that leave the p0 card, which a finished
    /// `#p0` does while its row in its group can stay put.
    private static func moves(_ hold: Hold, to live: TaskList) -> (rows: [Hold.Ref], card: [Hold.Ref]) {
        func onCard(_ item: Hold.Ref, _ list: TaskList) -> Bool {
            list.p0.contains { $0.file == item.file && $0.item.anchor.text == item.text }
        }
        return (hold.items.filter { place(of: $0, in: hold.list) != place(of: $0, in: live) },
                hold.items.filter { onCard($0, hold.list) && !onCard($0, live) })
    }
}
