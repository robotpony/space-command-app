import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The Tasks tab's actions and what it remembers while you're in it: items
/// finished here (they stay until you leave), refusals on rows, a focus
/// move waiting to be confirmed, and picking a focus from the list. The
/// daily focus prompts and which focus cards are open are remembered
/// across launches. Everything is written
/// through the Writer.
@MainActor @Observable
final class TasksController {
    let library: Library
    let opener: Opener

    /// Finished while the view has been open; cleared when you leave it.
    private(set) var finished: Set<TaskList.Key> = []
    /// One refusal at a time, on its row; cleared by the next action.
    private(set) var refusal: (key: TaskList.Key, text: RefusalText)?
    /// For a refusal over several matching lines: the change again, on the
    /// line picked. Nil where a pick can't help (a change to two files).
    private(set) var retryOnLine: ((Int) -> Void)?
    /// The item that would join its group's focus queue, waiting for
    /// Focus Now or Focus Next.
    private(set) var confirmingFocus: TaskList.Key?
    /// A section or file that would join its group's focus queue, asked
    /// under the section heading it was picked from (`Section.id`).
    private(set) var confirmingBlock: (section: String, block: Block, current: IndexedItem)?
    /// The prompt whose Select your #focus is waiting for a click.
    private(set) var picking: String?
    /// A focus checked off, and whether it was a row rather than a card.
    struct Finished: Codable {
        var key: TaskList.Key
        var fromRow: Bool
        /// A section, file or failed-tests focus its rows ended (question 21).
        var ended: TaskList.EndedBlock? = nil
    }

    /// A focus checked off, by its group's id: the group's card offers the
    /// next one until that's answered or ⌘Z reopens it. Kept across launches.
    private var offers: [String: Finished]
    /// The group whose focus was checked off on Today's or All tasks' card,
    /// whose offer leads those two.
    private var leadOffer: String?
    /// Focus items turned down with Not Now, kept off the cards until you leave.
    private var notNow: Set<TaskList.Key> = []
    /// How far ‹ › have stepped the card into its queue, and on what day:
    /// 0 is the front. Leaving the view or a new day returns to it
    /// (docs/design/focus.md, Peek and skip on the card).
    private var peek = (at: 0, day: "")
    /// Changed when a prompt is put away, so the card follows. The prompts
    /// themselves are also marked while a list is built, which mustn't
    /// redraw the view.
    private var promptsChanged = 0
    @ObservationIgnored private var prompts: FocusPrompts
    /// Projects and files made the focus from the app, nothing written.
    private(set) var kept: KeptFocus
    /// The focus card shows where its item lives: one state for every tab
    /// and scope, so the card keeps its shape as you move around, and kept
    /// across launches.
    private(set) var cardOpen: Bool
    /// Why "Ignore test folders?" couldn't write, if it couldn't.
    private(set) var testFoldersRefusal: RefusalText?
    /// Project Info's ask, from the project's menu: its card opens, with
    /// Project info, and takes the ask.
    var infoProject: RootPath?
    /// The group whose + is open, by id: its new-task row has the field.
    private(set) var adding: String?
    /// A project's rename card, while it's open.
    var renaming: RenameTarget?
    /// Add Task Here's section, which the row starts on.
    private(set) var addingHere: TaskList.Section?
    /// A plan phase's +: the phase, by name, that the row starts on.
    private(set) var addingPhase: String?
    /// Bumped each time a row opens, so it starts afresh.
    private(set) var addingSeed = 0
    /// The row the keys act on, picked with the arrow keys, and where it
    /// sat, so a row that leaves the list hands on to the one in its place.
    private var selected: Row?
    private var selectedIndex = 0

    /// A row by its item (file, anchor text and heading) and group, with
    /// its line to tell twins apart: a line number alone would pick another
    /// item once lines above it move. An item tagged for two projects has a
    /// row in each group.
    struct Row: Hashable {
        var group: String
        var key: TaskList.Key
        var line: Int

        var file: RootPath { key.file }

        init(_ item: IndexedItem, in group: TaskList.Group) {
            self.group = group.id
            key = TaskList.Key(item)
            line = item.item.line
        }

        /// In a project's group, before its list is built.
        init(_ item: IndexedItem, inProject project: RootPath) {
            group = "\(project.root)/\(project.path)"
            key = TaskList.Key(item)
            line = item.item.line
        }

        /// The row in `rows` that's this one: its item, nearest its old line
        /// when the text is there twice; else, its text changed, what's on
        /// its line in its file.
        func index(in rows: [(item: IndexedItem, group: TaskList.Group)]) -> Int? {
            let same = rows.indices.filter { rows[$0].group.id == group && TaskList.Key(rows[$0].item) == key }
            if let nearest = same.min(by: { abs(rows[$0].item.item.line - line) < abs(rows[$1].item.item.line - line) }) {
                return nearest
            }
            return rows.firstIndex { $0.group.id == group && $0.item.file == file && $0.item.item.line == line }
        }
    }

    /// A completion, or its undo, held in place for a moment before its row
    /// moves (docs/design/motion.md, Completing an item that moves).
    private(set) var hold: Hold? {
        didSet { Timing.holdChanged(to: hold?.id) }
    }

    struct Hold {
        enum Phase { case holding, leaving, arriving }
        /// The list as it was shown, with the items' new state drawn in.
        var list: TaskList
        /// The items it's about, by file and text: the done state isn't
        /// part of either, and a report moved to Fixed changes its heading.
        typealias Ref = (file: RootPath, text: String)
        var items: [Ref]
        /// Once the hold ends: the items whose rows move, which fade out and
        /// in at their new places, and those leaving the p0 card, which fade
        /// out of it.
        var moving: [Ref] = []
        var leavingCard: [Ref] = []
        var phase = Phase.holding
        /// The library's refreshes when it began: the write is read back
        /// once they've moved on.
        var refreshes: Int
        /// Bumped by each new hold, so an older one's steps stop.
        var id: Int

        func holds(_ item: IndexedItem, in refs: [Ref]) -> Bool {
            refs.contains { $0.file == item.file && $0.text == item.item.anchor.text }
        }
    }

    private var holds = 0
    /// The held view's list as it now reads, from its last draw.
    @ObservationIgnored private var latestLive: TaskList?
    /// The list the rows on screen share, kept while the list is the same.
    @ObservationIgnored private var sharedList: ShownList?

    /// The list in view, for its rows: the same one while nothing in it
    /// changed, so a row compares one reference to tell it's unchanged
    /// rather than the whole list.
    func shown(_ list: TaskList) -> ShownList {
        if let sharedList, sharedList.list == list { return sharedList }
        let shown = ShownList(list)
        sharedList = shown
        return shown
    }

    /// Switches the Tasks tab to a scope, for a row tracked in another project.
    @ObservationIgnored var showScope: (String) -> Void = { _ in }
    /// Opens a project's page: Today, All, the project picked, search
    /// ended (T251, T253).
    @ObservationIgnored var showPage: (RootPath) -> Void = { _ in }

    private static let promptsKey = "focusPrompts"
    /// Focuses set from the app on a project or file. Not panel state, so
    /// Reset leaves them (question 93); only `--reset-all` forgets them.
    private static let keptKey = "focusKept"
    static let keptKeys = [keptKey]
    /// Not panel state, so Reset Panel State leaves it.
    private static let takenOutKey = "postTasksTakenOut"
    private static let openCardsKey = "focusCardOpen"
    /// Per-scope open cards, before 0.36.3: any open counts as open.
    private static let oldOpenCardsKey = "focusCardsOpen"
    private static let offersKey = "focusOffers"
    private static let leadOfferKey = "focusOfferLeading"
    private static let newTaskSectionsKey = "newTaskSections"
    private static let openPlanFoldsKey = "openPlanFolds"
    /// What's kept across launches, for the panel's reset.
    private static let phaseStatesKey = "planPhaseStates"
    static let keys = [promptsKey, openCardsKey, oldOpenCardsKey, offersKey, leadOfferKey, newTaskSectionsKey, openPlanFoldsKey,
                       phaseStatesKey]
        + healthKeys

    init(library: Library, opener: Opener) {
        self.library = library
        self.opener = opener
        prompts = UserDefaults.app.data(forKey: Self.promptsKey)
            .flatMap { try? JSONDecoder().decode(FocusPrompts.self, from: $0) } ?? FocusPrompts()
        kept = UserDefaults.app.data(forKey: Self.keptKey)
            .flatMap { try? JSONDecoder().decode(KeptFocus.self, from: $0) } ?? KeptFocus()
        cardOpen = UserDefaults.app.object(forKey: Self.openCardsKey) as? Bool
            ?? !(UserDefaults.app.stringArray(forKey: Self.oldOpenCardsKey) ?? []).isEmpty
        offers = UserDefaults.app.data(forKey: Self.offersKey)
            .flatMap { try? JSONDecoder().decode([String: Finished].self, from: $0) } ?? [:]
        leadOffer = UserDefaults.app.string(forKey: Self.leadOfferKey)
        takenOut = UserDefaults.app.data(forKey: Self.takenOutKey)
            .flatMap { try? JSONDecoder().decode([TaskList.Key].self, from: $0) }.map(Set.init) ?? []
    }

    /// Tasks ticked in a post, by key, kept while it's a draft: one kept in
    /// an HTML comment is taken out of the file when it's ticked, so this
    /// is all that's left to count it as done (`PostsController.taskCounts`).
    /// A ticked task still in the file, or put back by ⌘Z, isn't counted
    /// from here.
    private(set) var takenOut: Set<TaskList.Key> = []

    private func saveTakenOut() {
        UserDefaults.app.set(try? JSONEncoder().encode(Array(takenOut)), forKey: Self.takenOutKey)
    }

    /// Published: its ticked tasks are no longer counted.
    func forgetTakenOut(in file: RootPath) {
        guard takenOut.contains(where: { $0.file == file }) else { return }
        takenOut = takenOut.filter { $0.file != file }
        saveTakenOut()
    }

    /// Plans whose "✓ N phases done" line is open, by plan file: UI
    /// state, kept per project across launches.
    private(set) var openPlanFolds = Set(UserDefaults.app.stringArray(forKey: TasksController.openPlanFoldsKey) ?? [])

    func togglePlanFold(_ file: RootPath) {
        let key = "\(file.root)/\(file.path)"
        if openPlanFolds.contains(key) { openPlanFolds.remove(key) } else { openPlanFolds.insert(key) }
        UserDefaults.app.set(openPlanFolds.sorted(), forKey: Self.openPlanFoldsKey)
    }

    func isPlanFoldOpen(_ file: RootPath) -> Bool { openPlanFolds.contains("\(file.root)/\(file.path)") }

    /// Whether opening a phase folds the plan's other open phases. Off:
    /// many can be open at once, until playtest says otherwise
    /// (docs/design/tasks.md, Any phase opens in place).
    static let opensOnePhase = false

    /// Plan phases opened (true) or folded (false) by hand, by plan file and
    /// phase name: UI state, kept per project across launches. A phase with
    /// no entry goes by default, the current one open, so a phase folded
    /// before its turn still opens once it's under way.
    private(set) var phaseStates: [String: [String: Bool]] =
        UserDefaults.app.dictionary(forKey: TasksController.phaseStatesKey) as? [String: [String: Bool]] ?? [:]

    /// A plan's phases opened or folded by hand, for building the list.
    var planPhaseStates: [RootPath: [String: Bool]] {
        guard let snapshot = library.snapshot else { return [:] }
        var states: [RootPath: [String: Bool]] = [:]
        for file in snapshot.plans.keys {
            if let state = phaseStates["\(file.root)/\(file.path)"] { states[file] = state }
            #if DEBUG
            // --open-phase <name> opens that phase in every plan, for --snapshot.
            let arguments = CommandLine.arguments
            if let at = arguments.firstIndex(of: "--open-phase"), at + 1 < arguments.count {
                states[file, default: [:]][arguments[at + 1]] = true
            }
            #endif
        }
        return states
    }

    /// A phase line's click: opens the phase in place, or folds it.
    func togglePhase(_ index: Int, of section: TaskList.Section) {
        guard let phases = section.phases, phases.indices.contains(index) else { return }
        let key = "\(section.file.root)/\(section.file.path)"
        let opening = !section.openPhases.contains(index)
        var states = phaseStates[key] ?? [:]
        // Open by default: the current phase, and a focused one (question 80).
        func opensByDefault(_ phase: Int) -> Bool { phase == section.currentPhase || section.focusedPhases.contains(phase) }
        if opening, Self.opensOnePhase {
            for other in section.openPhases {
                states[phases[other].name] = opensByDefault(other) ? false : nil
            }
        }
        // Only what differs from the default is kept.
        let isDefault = opening == opensByDefault(index)
        states[phases[index].name] = isDefault ? nil : opening
        phaseStates[key] = states.isEmpty ? nil : states
        UserDefaults.app.set(phaseStates, forKey: Self.phaseStatesKey)
    }

    func toggleCard() {
        cardOpen.toggle()
        UserDefaults.app.set(cardOpen, forKey: Self.openCardsKey)
        UserDefaults.app.removeObject(forKey: Self.oldOpenCardsKey)
    }

    /// Focus cards and offers on screen, so Esc folds only one you can see.
    @ObservationIgnored var cardsShown = 0

    /// Esc: folds an open focus card, or offer, back. False when it was
    /// closed, or none is on screen.
    func closeCard() -> Bool {
        guard cardOpen, cardsShown > 0 else { return false }
        withAnimation(Motion.open) { toggleCard() }
        return true
    }

    /// Reset Panel State…: the daily prompts, open cards and offers start over.
    func reset() {
        leave()
        prompts = FocusPrompts()
        promptsChanged += 1
        cardOpen = false
        offers = [:]
        leadOffer = nil
        openPlanFolds = []
        phaseStates = [:]
    }

    /// Leaving the view: tab, scope, or the panel going away.
    func leave() {
        pointerInList = false
        squashing = nil
        hold = nil
        finished = []
        refusal = nil
        retryOnLine = nil
        confirmingFocus = nil
        confirmingBlock = nil
        picking = nil
        notNow = []
        peek = (0, "")
        selected = nil
        adding = nil
        addingHere = nil
        addingPhase = nil
        moreOpen = []
        foldOpen = false
        heldBack = []
        arrivals = [:]
        lastShown = nil
        leaving = nil
        leavingFaded = false
    }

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
    @ObservationIgnored private var builds: [(key: BuildKey, built: Built)] = []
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

    /// Saves the prompts once the view update is over, not in it (CR-19);
    /// several changes in one pass save once.
    @ObservationIgnored private var promptsSaveQueued = false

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

    /// The last search built, and the newest asked for while one builds.
    @ObservationIgnored private var searchDone: Built?
    @ObservationIgnored private var searchNext: (request: SearchRequest, snapshot: IndexSnapshot, now: Date, asked: Int)?
    @ObservationIgnored private var searchAsked = 0
    @ObservationIgnored private var searchRunning = false
    /// Counts the searches built off the main thread, so the list is read again.
    private var searchArrivals = 0
    /// A search whose last build in the same view took this long, in ms,
    /// or more builds in the background.
    static let backgroundAfter = 20.0

    /// The last search build's time, in ms, for `--search-bench`.
    @ObservationIgnored private(set) var lastSearchBuild = 0.0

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

    /// All tasks' Quiet fold, open: in memory, so it's folded again next launch.
    var quietOpen = false

    /// Today's groups whose "N more" is open, by id, and its closing "N more
    /// in K projects" line: open until you leave Today.
    private(set) var moreOpen: Set<String> = []
    var foldOpen = false

    func toggleMore(_ group: TaskList.Group) {
        if moreOpen.contains(group.id) { moreOpen.remove(group.id) } else { moreOpen.insert(group.id) }
    }

    /// The rows Today's budget held back at its last build, and when each
    /// row it has since let in arrived, for the Sage tint that fades.
    @ObservationIgnored private var heldBack: Set<TaskList.Key> = []
    @ObservationIgnored private var arrivals: [TaskList.Key: Date] = [:]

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

    /// The list the Tasks tab last drew, the view it was for (scope,
    /// filters and search) and the refresh it came from, to tell what the
    /// next refresh brought in and took out.
    @ObservationIgnored private var lastShown: (view: String, refresh: Int, list: TaskList)?
    /// Rows a file change took out, drawn from the list before it while they
    /// fade (docs/design/motion.md, Item leaving a view).
    @ObservationIgnored private var leaving: (view: String, list: TaskList, keys: Set<TaskList.Key>, id: Int)?
    private var leavingFaded = false
    /// Bumped as a leave ends, so the live list is drawn again.
    private var leaveSteps = 0
    @ObservationIgnored private var leaves = 0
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

    /// Bumped when a finished row is due to clear (Settings › Tasks › Clear
    /// finished items), so the lists are built again without it.
    private var clock = Date()
    /// The pointer is over the list: the files being edited keep the
    /// places they had, so a row never moves under a click, and catch up
    /// when it leaves (docs/design/tasks.md, A file being edited leads).
    @ObservationIgnored var pointerInList = false {
        didSet {
            guard !pointerInList, heldEditing != nil else { return }
            heldEditing = nil
            if editingMoved { editingMoved = false; editingReleased += 1 }
        }
    }
    @ObservationIgnored private var heldEditing: [RootPath: Date]?
    @ObservationIgnored private var lastEditing: [RootPath: Date] = [:]
    /// An edit came in while the order was held.
    @ObservationIgnored private var editingMoved = false
    /// Bumped as the pointer leaves after one did, to build the list again.
    private var editingReleased = 0
    /// The squash notice, for Squash Done and the roll-off.
    @ObservationIgnored var notices: SquashNotices?
    /// Finished rows the notice's Undo brought back: they stay this run.
    var rolledBack: Set<TaskList.Key> = []
    /// Up to when the roll-off has been counted for the notice; what went
    /// before launch isn't news.
    @ObservationIgnored private var rollCounted = Date()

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
    @ObservationIgnored private var clearTimer: Timer?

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

    /// Items ticked where no held list draws them (a focus's detail, a
    /// post's tasks), by their new state: drawn so from the tick, the box
    /// filling at once, until the write is read back and the hold is over
    /// (docs/design/motion.md, One completion everywhere). Those views keep
    /// a row they ticked, struck through, so nothing moves.
    private(set) var ticked: [TaskList.Key: Bool] = [:]
    @ObservationIgnored private var tickIDs: [TaskList.Key: Int] = [:]
    @ObservationIgnored private var ticks = 0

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

    // MARK: Actions

    func toggle(_ item: IndexedItem) {
        // A file's focus has no box: it's done when its tasks are.
        guard item.fileFocus == nil else { return }
        if let state = item.item.testState { return stepTest(item, from: state) }
        let key = TaskList.Key(item)
        if item.item.isDone {
            finished.remove(key)
            dropOffers { $0 == key }
            write("Reopen", item, .reopen)
        } else {
            finished.insert(key)
            // In a post, a task kept in an HTML comment is taken out (`CommentTask`),
            // so the post's count remembers it.
            if isPost(item.file) {
                takenOut.insert(key)
                saveTakenOut()
            }
            // Refused, it isn't finished: its row goes back to open.
            write("Complete", item, isPost(item.file) ? .completeInPost : .complete,
                  onRefusal: { [weak self] in self?.finished.remove(key) })
        }
    }

    /// A test's box: a click steps through not run, pass and fail, and a
    /// fail's click passes it; ⌥-click fails it in one go, or clears a fail
    /// (docs/design/mocks/test-rounds.html, question 27).
    /// ⌥ as the click had it, not the keyboard's state now.
    private func stepTest(_ item: IndexedItem, from state: TestState) {
        let option = (NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags).contains(.option)
        let next = option ? (state == .fail ? .notRun : .fail) : state.next
        let key = TaskList.Key(item)
        // A passed test stays in view, as a finished task does, until it rolls off.
        if next == .pass { finished.insert(key) } else { finished.remove(key) }
        let title = switch next {
        case .notRun: "Clear Test"
        case .pass: "Pass Test"
        case .fail: "Fail Test"
        }
        write(title, item, .setTest(next), onRefusal: { [weak self] in
            if next == .pass { self?.finished.remove(key) }
        })
    }

    // MARK: New Round

    /// New Round's confirm row, open on one test file (docs/design/mocks/test-rounds.html).
    struct RoundDraft {
        let file: RootPath
        /// For the next round, from the top CHANGELOG.md entry; editable.
        var version: String
        let fromChangelog: Bool
        var clearResults = true
        let summary: TestRound.Summary
        /// Where failures are logged: BUGS.md (or ISSUES.md), else TODO.md.
        let bugs: RootPath
        let bugsExists: Bool
        /// Failures already logged there and still open, by label.
        let logged: Set<String>
        /// The failures to log, by label: all but the logged ones, at first.
        var picked: Set<String>
        var refusal: RefusalText?
    }

    private(set) var round: RoundDraft?

    /// Opens New Round on a test file, reading it and its neighbours as they stand.
    func openRound(_ file: RootPath) {
        guard let url = url(of: file), let text = try? String(contentsOf: url, encoding: .utf8) else { return NSSound.beep() }
        let summary = TestRound.summary(of: text, path: file.path)
        guard !summary.tests.isEmpty else { return NSSound.beep() }
        let folder = url.deletingLastPathComponent()
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
        func existing(_ known: WellKnownFile) -> String? { names.first { known.matches($0) } }
        let bugsName = existing(.bugs) ?? existing(.todo)
        let dir = (file.path as NSString).deletingLastPathComponent
        let bugs = RootPath(root: file.root, path: (dir as NSString).appendingPathComponent(bugsName ?? "TODO.md"))
        let bugsText = bugsName.flatMap { try? String(contentsOf: folder.appending(path: $0), encoding: .utf8) }
        let logged = Set(summary.failed.filter { test in bugsText.map { TestRound.isLogged(test, in: $0, path: bugs.path) } ?? false }
            .map(\.label))
        let changelog = Self.changelogVersion(above: folder, root: library.url(of: file.root))
        round = RoundDraft(file: file, version: changelog ?? summary.ran ?? "", fromChangelog: changelog != nil,
                           summary: summary, bugs: bugs, bugsExists: bugsName != nil, logged: logged,
                           picked: Set(summary.failed.map(\.label)).subtracting(logged))
    }

    /// The top CHANGELOG.md entry's version, from the folder or the nearest one above it in the root.
    private static func changelogVersion(above folder: URL, root: URL?) -> String? {
        var folder = folder.standardizedFileURL
        let top = root?.standardizedFileURL.path(percentEncoded: false)
        while true {
            if let text = try? String(contentsOf: folder.appending(path: "CHANGELOG.md"), encoding: .utf8),
               let version = ChangelogEntry.latest(in: text)?.version { return version }
            guard let top, folder.path(percentEncoded: false).count > top.count else { return nil }
            folder = folder.deletingLastPathComponent()
        }
    }

    func editRound(_ change: (inout RoundDraft) -> Void) {
        guard var draft = round else { return }
        change(&draft)
        round = draft
    }

    func cancelRound() {
        round = nil
    }

    /// One write, one undo: the test file for the next round, and the picked
    /// failures logged as open bugs, both or neither.
    func confirmRound() {
        guard let draft = round else { return }
        let version = draft.version.trimmingCharacters(in: .whitespaces)
        let date = Self.roundDate.string(from: .now)
        let (clear, path) = (draft.clearResults, draft.file.path)
        var changes = [FileChange(draft.file, .edit { text in
            TestRound.newRound(text, path: path, version: version, date: date, clearResults: clear)
        })]
        let failures = draft.summary.failed.filter { draft.picked.contains($0.label) && !draft.logged.contains($0.label) }
        if !failures.isEmpty {
            let (ran, bugsPath) = (draft.summary.ran, draft.bugs.path)
            changes.append(draft.bugsExists
                ? FileChange(draft.bugs, .edit { .success(TestRound.logging(failures, ran: ran, in: $0, path: bugsPath)) })
                : FileChange(draft.bugs, .create(TestRound.logging(failures, ran: ran, in: nil, path: bugsPath))))
        }
        Task {
            if let refused = await library.perform("New Round", changes) {
                editRound { $0.refusal = RefusalText(refused, rootName: rootName, rootURL: rootURL) }
            } else {
                round = nil
            }
        }
    }

    // MARK: Squash Phase

    /// Squash Phase's card, open under one phase's line: the line it would
    /// write, to edit first (docs/design/tasks.md, Auto-squash finished phases).
    struct PhaseSquashDraft {
        let file: RootPath
        let phase: String
        /// The phase heading's line when the card opened.
        let line: Int
        var text: String
        let replaces: Int
        var refusal: RefusalText?
    }

    private(set) var squashing: PhaseSquashDraft?

    /// A finished phase with more than one done line to fold.
    static func canSquash(_ phase: Plan.Phase) -> Bool {
        phase.isComplete && phase.done > 1
    }

    /// Opens the card on a phase, from the file as it stands.
    func openPhaseSquash(_ index: Int, of section: TaskList.Section) {
        guard let phases = section.phases, phases.indices.contains(index), let url = url(of: section.file),
              let text = try? String(contentsOf: url, encoding: .utf8),
              let preview = PhaseSquash.preview(text, phase: phases[index].name, near: phases[index].line)
        else { return NSSound.beep() }
        squashing = PhaseSquashDraft(file: section.file, phase: phases[index].name, line: phases[index].line,
                                     text: preview.line, replaces: preview.replaces)
    }

    func editPhaseSquash(_ text: String) {
        squashing?.text = text
        squashing?.refusal = nil
    }

    func cancelPhaseSquash() {
        squashing = nil
    }

    /// One write, one undo: ⌘Z takes it back in turn, and the notice's
    /// Undo out of turn.
    func confirmPhaseSquash() {
        guard let draft = squashing, !draft.text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let (phase, line, written) = (draft.phase, draft.line, draft.text)
        let change = FileChange(draft.file, .edit { text in PhaseSquash.squash(text, phase: phase, near: line, to: written) })
        Task {
            switch await library.performing("Squash Phase", [change]) {
            case .failure(let refused):
                squashing?.refusal = RefusalText(refused, rootName: rootName, rootURL: rootURL)
            case .success(let id):
                squashing = nil
                guard let notices else { return }
                let part = SquashNotices.Part(count: draft.replaces, automatic: false, change: id, phase: phase)
                notices.add(.phase, part)
                // On the undo list as the write is, so ⌘Z takes the notice too.
                let undo = library.recordAppSide(withWrite: true) { [notices] in notices.undid(.phase, part: part.id) }
                notices.attach(.phase, part: part.id, appSide: undo)
            }
        }
    }

    private static let roundDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    /// Checking off the card's focus, which then offers the next one, on
    /// its group's card and, from Today or All tasks, on theirs.
    func finishFocus(_ item: IndexedItem, in list: TaskList) {
        holdInPlace(list, flipping: item)
        if let group = list.focusGroup, !item.item.isDone {
            offers[group] = Finished(key: TaskList.Key(item), fromRow: false)
            if list.promptID == "today" || list.promptID == "all" { leadOffer = group }
            saveOffers()
        }
        toggle(item)
    }

    /// Checking off a row that's its group's focus offers too, on the
    /// group's card, as checking off the card does, and in All tasks on
    /// its card. A second focus offers nothing, since the card has one.
    func finishRow(_ item: IndexedItem, in group: TaskList.Group, of list: TaskList) {
        // From the p0 card: as from the item's row in its group.
        if group.id == TaskList.p0GroupID, case let home = home(of: item, in: group, of: list), home.id != group.id {
            return finishRow(item, in: home, of: list)
        }
        // The card's own item, as a row: the same tick as the card's, so
        // the pause and the offer run once.
        if let focus = list.focus, TaskList.Key(focus) == TaskList.Key(item) { return finishFocus(item, in: list) }
        holdInPlace(list, flipping: item)
        if let focus = group.focus, TaskList.Key(focus) == TaskList.Key(item), !item.item.isDone {
            offers[group.id] = Finished(key: TaskList.Key(item), fromRow: true)
            if list.promptID == "all" { leadOffer = group.id }
            saveOffers()
        }
        toggle(item)
    }

    private func dropOffers(where drop: (TaskList.Key) -> Bool) {
        offers = offers.filter { !drop($0.value.key) }
        if let lead = leadOffer, offers[lead] == nil { leadOffer = nil }
        saveOffers()
    }

    private func saveOffers() {
        UserDefaults.app.set(try? JSONEncoder().encode(offers), forKey: Self.offersKey)
        UserDefaults.app.set(leadOffer, forKey: Self.leadOfferKey)
    }

    func setPriority(_ item: IndexedItem, _ priority: Priority?) {
        write("Set Priority", item, .setPriority(priority))
    }

    /// Every open, unsnoozed `#p0` item, a heading's `#p0` included: what
    /// the menu bar's dot and Today's p0 card show, by folder, then file
    /// and line. Test lines aren't counted, as in the #p0s focus
    /// (questions 57 and 74). The tagged heading itself isn't one: it's the section its
    /// items show under, as for focus.
    static func p0(in snapshot: IndexSnapshot) -> [IndexedItem] {
        snapshot.items
            .filter { $0.item.priority == .p0 && !$0.item.isDone && !$0.item.isSnoozed && $0.item.source != .taggedHeading
                && $0.item.testState == nil }
            .sorted { ($0.root, $0.item.path, $0.item.lineNumber) < ($1.root, $1.item.path, $1.item.lineNumber) }
    }

    /// Snooze for Settings › Tasks › Snooze for's length, or Unsnooze on a
    /// snoozed item (S toggles; docs/design/tasks.md, Snooze dates, round 2).
    func toggleSnooze(_ item: IndexedItem) {
        if item.item.isSnoozed {
            unsnooze(item)
        } else {
            snooze(item, for: Preferences.shared.snoozeFor)
        }
    }

    /// Snooze for a length from the Snooze menus.
    func snooze(_ item: IndexedItem, for length: SnoozeLength) {
        snooze(item, until: length.day())
    }

    /// Snooze until the start of `day`, or with nil until it's taken off.
    /// A snooze already on the line is replaced.
    func snooze(_ item: IndexedItem, until day: SnoozeDay?) {
        write("Snooze", item, .snooze(until: day))
    }

    /// Unsnooze: the line's snooze tag goes, its date with it, and the row
    /// leaves the snoozed lists with a line and Undo.
    func unsnooze(_ item: IndexedItem) {
        write("Unsnooze", item, .unsnooze) { [weak self] in
            guard let self else { return }
            unsnoozes += 1
            unsnoozed = (item.item.anchor.text, unsnoozes)
        }
    }

    /// The last Unsnooze, while it's the last write: its line's words, for
    /// the "Unsnoozed" line and its Undo. Any later write takes it away.
    private(set) var unsnoozed: (text: String, id: Int)?
    @ObservationIgnored private var unsnoozes = 0

    /// The Unsnoozed line's ✕, or the view it was in left behind.
    func dismissUnsnoozed() { unsnoozed = nil }

    /// The Unsnoozed line's Undo: the snooze back, as ⌘Z would.
    func undoUnsnooze() {
        unsnoozed = nil
        undo(visible: [], elsewhere: { _, _ in NSSound.beep() })
    }

    /// The Snooze menu's lengths, the default (S) among them: Tomorrow, In
    /// a Week, In a Month, then No Date; 2 Days only when it's the default.
    static var snoozeLengths: [SnoozeLength] {
        let fixed: [SnoozeLength] = [.oneDay, .oneWeek, .oneMonth]
        let chosen = Preferences.shared.snoozeFor
        return chosen == .twoDays ? [.oneDay, .twoDays, .oneWeek, .oneMonth] : fixed
    }

    /// The day a length wakes, as the Snooze menus show it: "Tue, Dec 8".
    static func snoozeDayText(_ day: SnoozeDay) -> String {
        day.start().formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// Pick a Date…'s popover is open on this row.
    var pickingSnoozeDate: TaskList.Key?

    /// "Snooze" or "Unsnooze", or nil for an item snoozed only by its
    /// heading: the heading's `#snooze` is the one to take off.
    func snoozeTitle(_ item: IndexedItem) -> String? {
        guard item.item.isSnoozed else { return "Snooze" }
        return item.item.tags.contains { $0.role == .snooze } ? "Unsnooze" : nil
    }

    /// Make a Task: `#idea` becomes `#todo` in place, and the ring a box.
    func makeTask(_ item: IndexedItem) {
        write("Make a Task", item, .makeTask)
    }

    // MARK: Triage

    /// Sorted triage lines opened again from their folded line: a view only.
    private(set) var triageOpened: Set<TaskList.Key> = []

    func openTriage(_ item: IndexedItem) {
        triageOpened.insert(TaskList.Key(item))
    }

    /// A `#triage` line's chip (docs/design/clipboard.md, Triage lists,
    /// decided): the line is copied into its project's PLAN.md, into the
    /// phase named for its heading (made after the plan's last phase the
    /// first time) for Plan, or under `## Future` for Later, and keeps
    /// where it went after it; Drop strikes it through. Another chip moves
    /// it, and the one picked takes it back. One ⌘Z, both files.
    func sortTriage(_ item: IndexedItem, as choice: TriageChoice) {
        let current = TriageRecord.read(item.item.text)
        let was = current?.choice
        let now: TriageChoice? = was == choice ? nil : choice
        let words = TriageRecord.itemText(item.item.text)
        let title = item.item.section
        let key = TaskList.Key(item)
        guard let project = item.project ?? library.snapshot?.project(containing: item.file) else {
            refusal = (key, RefusalText(message: "It isn't in a project, so there's no plan to sort it into."))
            return
        }
        let planFile = RootPath(root: project.root, path: project.path.isEmpty ? "PLAN.md" : project.path + "/PLAN.md")
        var record: TriageRecord? = switch now {
        case .later?: .later
        case .drop?: .dropped
        case .plan?, nil: nil
        }
        var changes: [FileChange] = []
        if [was, now].contains(where: { $0 == .plan || $0 == .later }) {
            let existing = url(of: planFile).flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            let from: String? = if case .planned(let phase)? = current { phase } else { nil }
            let edit: @Sendable (String) -> String? = { text in
                var text = text
                if was == .plan || was == .later {
                    guard let out = TriagePlan.removing(words, phase: from, in: text) else { return nil }
                    text = out
                }
                switch now {
                case .plan?: text = TriagePlan.plan(words, title: title, in: text).text
                case .later?: text = TriagePlan.later(words, in: text)
                case .drop?, nil: break
                }
                return text
            }
            if now == .plan {
                record = .planned(TriagePlan.record(TriagePlan.plan(words, title: title, in: existing ?? ClipboardController.newPlan).phase))
            }
            if existing != nil {
                changes.append(FileChange(planFile, .edit { text in
                    edit(text).map { .success($0) } ?? .failure(.notApplicable("It's no longer in the plan."))
                }))
            } else if let created = edit(ClipboardController.newPlan) {
                changes.append(FileChange(planFile, .create(created)))
            }
        }
        triageOpened.remove(key)
        let label = now.map { "Triage \($0.title)" } ?? "Triage"
        perform(label, key: key, [.item(item.item, in: item.root, .setTriage(record))] + changes)
    }

    // MARK: The daily prompt

    /// Later: the card goes away until tomorrow.
    func later(_ list: TaskList) {
        guard let id = list.promptID else { return }
        putAway(id)
    }

    /// Select your #focus: the next thing clicked becomes the focus, a
    /// task, a section, a phase, a project or a post (question 64).
    func selectTodo(_ list: TaskList) {
        refusal = nil
        picking = list.promptID
    }

    /// Esc. False when nothing was being picked.
    @discardableResult
    func cancelPicking() -> Bool {
        guard picking != nil else { return false }
        picking = nil
        return true
    }

    /// The prompt only shows when the task's group has no focus, so this
    /// never replaces one.
    func pick(_ item: IndexedItem) {
        guard let id = picking else { return }
        picking = nil
        putAway(id)
        write("Focus", item, .focus)
    }

    /// Something other than a task picked: `focus` sets it as its own
    /// right-click Focus does, and the ask is put away.
    func pickBlock(_ focus: () -> Void) {
        guard let id = picking else { return }
        picking = nil
        putAway(id)
        focus()
    }

    private func putAway(_ id: String) {
        prompts.putAway(id, on: FocusPrompts.day(Date()))
        promptsChanged += 1
        savePrompts()
    }

    private func savePrompts() {
        UserDefaults.app.set(try? JSONEncoder().encode(prompts), forKey: Self.promptsKey)
    }

    // MARK: Focus

    /// Make It the Focus: an untagged candidate gets `#focus`, one write
    /// with no confirmation, since its group has none. Either way it leads.
    func takeOffer(_ list: TaskList) {
        guard let offer = list.offer, let candidate = offer.candidate else { return }
        answerOffer(list)
        prompts.chose(TaskList.Key(candidate), on: FocusPrompts.day(Date()))
        savePrompts()
        if !candidate.item.isFocus { write("Focus", candidate, .focus) }
    }

    /// Focus the N failed tests, from the offer: kept by the app, nothing
    /// written, and it leads (Focus the failed tests, question 22).
    func takeFailedTests(_ list: TaskList) {
        guard let failed = list.offer?.failed else { return }
        answerOffer(list)
        focusTests(failed)
    }

    /// Failed tests made the focus, in their file's place, ahead of the
    /// rest; ⌘Z takes it back.
    func focusTests(_ failed: FailedTests) {
        prompts.chose(TaskList.testsKey(failed.file), on: FocusPrompts.day(Date()))
        savePrompts()
        changeKept {
            $0.tests.removeAll { $0.file == failed.file }
            $0.tests.append(failed)
        }
    }

    /// The failed tests a test file could make the focus, for Tests in the
    /// filter bar; nil when none failed, or they're the focus already.
    func failedTests(in file: RootPath) -> FailedTests? {
        guard let snapshot = library.snapshot else { return nil }
        let failed = TaskList.failedTests(in: file, of: snapshot)
        guard !failed.isEmpty,
              !kept.tests.contains(where: { $0.file == file && Set(failed).isSubset(of: $0.tests) }) else { return nil }
        return FailedTests(file: file, tests: failed)
    }

    /// The card failed tests would show, for the offer.
    func testsCard(_ failed: FailedTests) -> IndexedItem? {
        library.snapshot.flatMap { TaskList.testsFocus(failed, in: $0) }
    }

    func unfocusTests(_ file: RootPath) {
        guard kept.tests.contains(where: { $0.file == file }) else { return }
        changeKept { $0.tests.removeAll { $0.file == file } }
    }

    /// Not Now: nothing is written, the group is left without a focus, and
    /// its prompt doesn't come back today. One already tagged stays off the
    /// cards until you leave.
    func declineOffer(_ list: TaskList) {
        guard let offer = list.offer else { return }
        answerOffer(list)
        if let candidate = offer.candidate, candidate.item.isFocus { notNow.insert(TaskList.Key(candidate)) }
    }

    private func answerOffer(_ list: TaskList) {
        guard let offer = list.offer, let id = list.promptID else { return }
        offers[offer.group] = nil
        if leadOffer == offer.group { leadOffer = nil }
        saveOffers()
        putAway(id)
        putAway(offer.group)
    }

    /// Focus joins the group's queue. With a focus already on the group's
    /// card, the row asks where: Focus Now or Focus Next. Without one, it's
    /// one write with no choice (docs/design/focus.md, Focusing adds to the
    /// queue).
    func focus(_ item: IndexedItem, behind current: IndexedItem?) {
        guard let current, TaskList.Key(current) != TaskList.Key(item) else {
            return write("Focus", item, .focus)
        }
        refusal = nil
        confirmingBlock = nil
        confirmingFocus = TaskList.Key(item)
    }

    /// Cancel, or Esc. False when nothing was asking.
    @discardableResult
    func cancelFocus() -> Bool {
        guard confirmingFocus != nil || confirmingBlock != nil else { return false }
        confirmingFocus = nil
        confirmingBlock = nil
        return true
    }

    /// Focus Next: tagged, and right behind the focus on the card, which
    /// stays. Its place is kept app-side; the file only gets the tag.
    func focusNext(_ item: IndexedItem, behind current: IndexedItem) {
        confirmingFocus = nil
        prompts.place(TaskList.Key(item), behind: TaskList.Key(current), on: FocusPrompts.day(Date()))
        savePrompts()
        write("Focus", item, .focus)
    }

    // MARK: Peek and skip

    /// Where the card is in `list`'s queue: 0, the front, unless ‹ › have
    /// stepped it on today. Kept within the queue as items leave it.
    func peekIndex(in list: TaskList) -> Int {
        var at = peek.day == FocusPrompts.day(Date()) ? peek.at : 0
        #if DEBUG
        // --peek <n>: the card starts at the queue's nth item, for --snapshot.
        if at == 0, let n = Self.debugPeek { at = n - 1 }
        #endif
        guard at > 0, list.queue.count > 1 else { return 0 }
        return min(at, list.queue.count - 1)
    }

    #if DEBUG
    private static let debugPeek: Int? = {
        let arguments = CommandLine.arguments
        guard let at = arguments.firstIndex(of: "--peek"), at + 1 < arguments.count else { return nil }
        return Int(arguments[at + 1])
    }()
    #endif

    /// The item the card shows: the front, or the one peeked at.
    func cardItem(in list: TaskList) -> IndexedItem? {
        let at = peekIndex(in: list)
        return at > 0 ? list.queue[at] : list.focus
    }

    /// The item peeked at, when the card isn't at the front.
    func peeked(in list: TaskList) -> IndexedItem? {
        let at = peekIndex(in: list)
        return at > 0 ? list.queue[at] : nil
    }

    /// ‹ or ›, or ⌥← ⌥→: the card steps through its queue, no wrapping.
    /// Only the card changes; nothing is written.
    @discardableResult
    func step(_ by: Int, in list: TaskList) -> Bool {
        guard list.offer == nil, list.queue.count > 1 else { return false }
        let at = max(0, min(list.queue.count - 1, peekIndex(in: list) + by))
        guard at != peekIndex(in: list) else { return false }
        peek = (at, FocusPrompts.day(Date()))
        return true
    }

    /// Esc: back to the front. False when the card was already there.
    @discardableResult
    func endPeek() -> Bool {
        guard peek.at > 0 else { return false }
        let peeking = peek.day == FocusPrompts.day(Date())
        peek = (0, "")
        return peeking
    }

    /// Skip: the item goes to the back of the scope's queue until
    /// tomorrow, behind any skipped before it. The tag stays, nothing is
    /// written, and the card goes back to the front.
    func skip(_ item: IndexedItem) {
        prompts.skip(TaskList.Key(item), on: FocusPrompts.day(Date()))
        promptsChanged += 1
        savePrompts()
        peek = (0, "")
    }

    /// Focus Now on a peeked item: it's the front, the old front right
    /// behind it, as Focus Now on a row places them. It's tagged already,
    /// so nothing is written, and a skip is taken back.
    func bringForward(_ item: IndexedItem, ahead current: IndexedItem) {
        let day = FocusPrompts.day(Date())
        prompts.unskip(TaskList.Key(item))
        prompts.place(TaskList.Key(item), behind: nil, on: day)
        prompts.place(TaskList.Key(current), behind: TaskList.Key(item), on: day)
        prompts.chose(TaskList.Key(item), on: day)
        promptsChanged += 1
        savePrompts()
        peek = (0, "")
    }

    /// A peeked item's box: ticked off where it lives, with no offer, since
    /// the front isn't finished. The card stays at its place in the queue.
    func finishPeeked(_ item: IndexedItem, in list: TaskList) {
        holdInPlace(list, flipping: item)
        toggle(item)
    }

    /// Focus Now: tagged, and at the front, with the old focus right behind
    /// it, still tagged. In Today and All tasks it leads, as a focus set
    /// today does. Nothing is untagged, so ⌘Z takes back the one write.
    func focusNow(_ item: IndexedItem, ahead current: IndexedItem) {
        confirmingFocus = nil
        let day = FocusPrompts.day(Date())
        prompts.place(TaskList.Key(item), behind: nil, on: day)
        prompts.place(TaskList.Key(current), behind: TaskList.Key(item), on: day)
        prompts.chose(TaskList.Key(item), on: day)
        savePrompts()
        write("Focus", item, .focus)
    }

    /// A task focused by its heading, with no `#focus` of its own to take
    /// off: it's put aside with Snooze, in Remove Focus's place, so the
    /// heading's other tasks get the focus. The heading is never changed
    /// (docs/design/focus.md, Putting aside a task focused by its heading).
    /// Nil where Snooze can't be written (its heading snoozes it too).
    func asideTitle(_ item: IndexedItem) -> String? {
        guard item.item.isFocus, !item.item.tags.contains(where: { $0.role == .focus }) else { return nil }
        return snoozeTitle(item)
    }

    func unfocus(_ item: IndexedItem) {
        if item.fileFocus?.p0s == true { return unfocusP0s() }
        if item.fileFocus?.tests != nil { return unfocusTests(item.file) }
        if item.fileFocus?.isProject == true, let project = item.project { return unfocusProject(project) }
        if let heading = item.fileFocus?.heading { return unfocusBlock(.section(item.file, heading)) }
        if item.fileFocus != nil { return unfocusFile(item.file) }
        write("Remove Focus", item, .unfocus)
    }

    // MARK: A focus's detail

    /// The focus whose detail is open over the tab (docs/design/focus.md,
    /// Focus blocks, simpler): a click on the card opens it.
    private(set) var detailItem: IndexedItem?
    /// A block's box asking before it ticks more than one: "Tick 4 open
    /// tasks and end the focus?" (question 20), by the focus's key.
    private(set) var askingTickAll: TaskList.Key?
    /// The detail's metadata card, open.
    var detailMetaOpen = false
    /// Puts the detail away, once its focus is done or removed.
    @ObservationIgnored var closeDetail: () -> Void = {}
    /// Section prose read from disk, by file, line and the file's change.
    @ObservationIgnored private var proseCache: [String: String] = [:]

    func openDetail(_ item: IndexedItem, state: PanelState) {
        detailItem = item
        askingTickAll = nil
        detailMetaOpen = TaggedText.unfolds
        state.openFocusDetail(placeName(item, state: state))
    }

    /// The focus's project, or its folder, as the detail's header names it.
    /// The #p0s' is Today's or All tasks', from wherever it was opened.
    func placeName(_ item: IndexedItem, state: PanelState? = nil) -> String {
        if item.fileFocus?.p0s == true {
            return state.map { $0.tab == .tasks && scope(named: $0.tasksScope) == .all } == true ? "All" : "Today"
        }
        if let project = item.project, let name = library.snapshot?.project(project)?.project.name { return name }
        return library.roots.first { $0.id == item.root }?.info.name ?? ""
    }

    /// The detail's focus as the index has it now: its counts and Next
    /// follow ticks made in the detail.
    func detailFocus() -> IndexedItem? {
        guard let item = detailItem, let snapshot = library.snapshot else { return detailItem }
        let key = TaskList.Key(item)
        if item.fileFocus == nil { return snapshot.items.first { TaskList.Key($0) == key } ?? item }
        return list(.all)?.queue.first { TaskList.Key($0) == key } ?? item
    }

    /// The tasks a focus covers, done or open.
    func blockTasks(_ item: IndexedItem) -> [IndexedItem] {
        library.snapshot.map { TaskList.blockTasks(item, since: item.fileFocus?.p0s == true ? focusSince(item) : nil, in: $0) } ?? []
    }

    /// Those its box would tick.
    func openTasks(_ item: IndexedItem) -> [IndexedItem] {
        blockTasks(item).filter { SectionFocus.isOpenTask($0.item) }
    }

    /// When it became the focus, as the app first saw it.
    func focusSince(_ item: IndexedItem) -> Date? {
        guard let day = prompts.firstSeenDay(TaskList.Key(item)) else { return nil }
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// A section's own prose, under its heading (question 25).
    func prose(_ item: IndexedItem) -> String {
        guard let heading = item.fileFocus?.heading, let url = url(of: item.file) else { return "" }
        let changed = library.snapshot?.changed[item.file]?.timeIntervalSince1970 ?? 0
        let key = "\(item.file.root)/\(item.file.path)#\(heading.line)@\(changed)"
        if let cached = proseCache[key] { return cached }
        let text = (try? String(contentsOf: url, encoding: .utf8)).map {
            SectionFocus.prose(of: heading.title, near: heading.line, in: $0)
        } ?? ""
        if proseCache.count > 40 { proseCache = [:] }
        proseCache[key] = text
        return text
    }

    /// A section's, a file's or a project's box (questions 8, 18, 20, 24):
    /// it ticks every open task the focus covers, asking first when that's
    /// more than one; with none open, it ends the focus. A task's box, or
    /// failed tests', ticks as before.
    func tickBox(_ item: IndexedItem, in list: TaskList?) {
        guard let facts = item.fileFocus, facts.tests == nil else {
            if let list { finishFocus(item, in: list) } else { toggle(item) }
            return
        }
        let open = openTasks(item)
        if open.isEmpty { return unfocus(item) }
        if open.count > 1 {
            askingTickAll = TaskList.Key(item)
            return
        }
        tickAll(item)
    }

    #if DEBUG
    /// `--tick-focus`: the ask, whatever the count, so it draws.
    func askTickAllForSnapshot(_ item: IndexedItem) {
        askingTickAll = TaskList.Key(item)
    }
    #endif

    /// The ask's Cancel, or Esc. False when nothing was asked.
    @discardableResult
    func cancelTickAll() -> Bool {
        guard askingTickAll != nil else { return false }
        askingTickAll = nil
        return true
    }

    /// "Tick 4 open tasks and end the focus?", or a project's "Tick 14
    /// open tasks in 6 files and end the focus?".
    func tickAllQuestion(_ item: IndexedItem) -> String {
        let open = openTasks(item)
        let files = Set(open.map(\.file)).count
        return "Tick \(open.count) open tasks" + (files > 1 ? " in \(files) files" : "") + " and end the focus?"
    }

    /// Tick All: every open task the focus covers ticked, and the focus
    /// ended (a heading's or a file's `#focus` taken off, a project's let
    /// go), in one ⌘Z. Then its card offers what's next, as a tick does.
    func tickAll(_ item: IndexedItem) {
        askingTickAll = nil
        guard let facts = item.fileFocus else { return }
        let open = openTasks(item)
        let key = TaskList.Key(item)
        var changes: [FileChange] = open.map { task in
            .item(task.item, in: task.root, isPost(task.file) ? .completeInPost : .complete)
        }
        // Each file's focused sections and its `#focus` line end with it.
        for file in Set(open.map(\.file)).sorted() {
            let path = file.path
            changes.append(FileChange(file, .edit { text in .success(SectionFocus.finishing(text, path: path)) }))
            if !facts.isProject, library.snapshot?.focusFiles[file] != nil, !isPost(file) {
                changes.append(FileChange(file, .edit { text in .success(FileFocus.removing(from: text) ?? text) }))
            }
        }
        let project = item.project ?? RootPath(root: item.root, path: "")
        let group = TaskList.promptID(.project(project))
        let ended = TaskList.EndedBlock(key: key, group: group, file: open.first?.file ?? item.file,
                                        line: facts.heading?.line ?? 0, failed: [])
        for task in open { finished.insert(TaskList.Key(task)) }
        perform("Tick All", key: key, changes, onDone: { [weak self] in
            guard let self else { return }
            if facts.isProject, let ref = item.project, kept.projects.contains(ref) {
                changeKept(withWrite: true) { $0.projects.remove(ref) }
            } else if kept.files.contains(item.file), facts.heading == nil {
                changeKept(withWrite: true) { $0.files.remove(item.file) }
            }
            offers[group] = Finished(key: key, fromRow: false, ended: ended)
            leadOffer = group
            saveOffers()
            closeDetail()
        })
    }

    /// Ticked while the view's been open, so it stays, struck through.
    func isFinishedHere(_ item: IndexedItem) -> Bool { finished.contains(TaskList.Key(item)) }

    /// Remove Focus, at the detail's foot: the focus ends, its tasks stay
    /// open, and the detail goes back.
    func removeDetailFocus(_ item: IndexedItem) {
        unfocus(item)
        closeDetail()
    }

    // MARK: A file as the focus

    /// Whether a bare `#focus` line, or a post's title, makes `file` the
    /// focus. A published post never is (question 42).
    func isFocusFile(_ file: RootPath) -> Bool {
        guard let snapshot = library.snapshot, snapshot.focusFiles[file] != nil || kept.files.contains(file) else { return false }
        return snapshot.post(at: file)?.isDraft ?? true
    }

    private func isPost(_ file: RootPath) -> Bool {
        library.snapshot?.post(at: file) != nil
    }

    /// Kept by the app, nothing written (question 85); ⌘Z takes it back.
    func focusFile(_ file: RootPath) {
        guard !isFocusFile(file) else { return }
        changeKept { $0.files.insert(file) }
    }

    /// Kept, it's let go; a `#focus` line in the file (typed, or written by
    /// an older build) is taken out (question 103).
    func unfocusFile(_ file: RootPath) {
        if kept.files.contains(file) { changeKept { $0.files.remove(file) } }
        guard library.snapshot?.focusFiles[file] != nil else { return }
        perform("Remove Focus", key: Self.fileKey(file), [FileChange(file, .edit { text in
            FileFocus.removing(from: text).map { .success($0) } ?? .failure(.notApplicable("It isn't the focus."))
        })])
    }

    /// A file's focus card, by its `#focus` line, for a refusal to land on.
    nonisolated static func fileKey(_ file: RootPath) -> TaskList.Key {
        TaskList.fileKey(file)
    }

    /// A kept file's focus ended by the write just made (Publish and End
    /// Focus), so one ⌘Z takes back both.
    func endKeptFocus(_ file: RootPath) {
        guard kept.files.contains(file) else { return }
        changeKept(withWrite: true) { $0.files.remove(file) }
    }

    /// A kept file's focus following its file, moved by the write just
    /// made (Publish on Jekyll or Hexo), so one ⌘Z takes back both.
    func moveKeptFocus(from file: RootPath, to target: RootPath) {
        guard kept.files.contains(file) else { return }
        changeKept(withWrite: true) {
            $0.files.remove(file)
            $0.files.insert(target)
        }
    }

    // MARK: Inside the focus

    // MARK: A project as the focus

    func isFocusProject(_ project: RootPath) -> Bool { kept.projects.contains(project) }

    /// The project's focus, while it's the project that's the focus: its
    /// page carries the box and Remove Focus, and lists every task (T251,
    /// docs/design/focus.md › A project's focus is its project page).
    func focus(of project: RootPath) -> IndexedItem? {
        guard let focus = list(.project(project))?.focus, focus.fileFocus?.isProject == true,
              focus.project == project || focus.file == project else { return nil }
        return focus
    }

    /// The project as its page counts it: its focus while it's the focus,
    /// else the same item made for it, so the page, its Next link and the
    /// Tasks tab's lead count the same tasks (T254).
    func projectTally(_ project: RootPath) -> IndexedItem? {
        if let focus = focus(of: project) { return focus }
        guard let snapshot = library.snapshot else { return nil }
        return TaskList.projectFocus(project, others: [], in: snapshot)
    }

    /// A click on a project's focus card: its page, the project picked on
    /// Today, rather than the focus's detail (T251).
    func showFocusPage(_ item: IndexedItem) {
        guard let project = item.project else { return }
        showPage(project)
    }

    /// A project's name, on Today or All tasks, and Go to Project: its
    /// page on Today, as the focus card's click (T253, docs/design/tasks.md
    /// › One place for a project). Nil in that project's own scope, where
    /// it's just the name.
    func pageLink(_ project: RootPath?, from scope: TaskList.Scope) -> RootPath? {
        guard let project, scope != .project(project) else { return nil }
        return project
    }

    /// Focus Project: kept by the app, nothing written (question 76). It
    /// joins the queue as a block does, asking Focus Now or Focus Next
    /// under the group's line when its card has a focus already.
    func focusProject(_ project: RootPath, from group: String, behind current: IndexedItem?) {
        focusBlock(.project(project), from: group, behind: current)
    }

    func unfocusProject(_ project: RootPath) {
        guard kept.projects.contains(project) else { return }
        changeKept { $0.projects.remove(project) }
    }

    // MARK: The #p0s as the focus

    /// Every open `#p0` is the focus (docs/design/focus.md, Focus the #p0s).
    var isFocusP0s: Bool { kept.p0s }

    /// Where Focus on Today's p0 card asks Focus Now or Focus Next.
    nonisolated static let p0CardID = "p0card"

    /// Focus, from Today's p0 card or the menu bar mark's menu: kept by the
    /// app, nothing written, and live. It joins the queue as a block does,
    /// the p0 card asking Focus Now or Focus Next when Today's card has a
    /// focus already (questions 48–51).
    func focusP0s(behind current: IndexedItem?) {
        focusBlock(.p0s, from: Self.p0CardID, behind: current)
    }

    /// Today's card focus, which the menu bar's Focus Now and Focus Next
    /// place it against; nil when there's none, or it's the #p0s already.
    func todayFocus() -> IndexedItem? {
        list(.today)?.focus.flatMap { TaskList.Key($0) == TaskList.p0Key ? nil : $0 }
    }

    func unfocusP0s() {
        guard kept.p0s else { return }
        changeKept { $0.p0s = false }
    }

    /// A kept focus changed and saved, with ⌘Z to put it back; `withWrite`
    /// when it ends with the write just made, so one ⌘Z takes back both.
    private func changeKept(withWrite: Bool = false, _ change: (inout KeptFocus) -> Void) {
        let before = kept
        change(&kept)
        saveKept()
        library.recordAppSide(withWrite: withWrite) { [weak self] in
            self?.kept = before
            self?.saveKept()
        }
    }

    private func saveKept() {
        UserDefaults.app.set(try? JSONEncoder().encode(kept), forKey: Self.keptKey)
    }

    /// The section, file, failed-tests or #p0s focus this change leaves
    /// with nothing open, read before it's written. Lowering or snoozing
    /// the last #p0 ends that focus too (question 54); a `#p0` the line
    /// keeps from its heading isn't lowered by clearing its own.
    private func endedBlock(_ item: IndexedItem, _ mutation: Mutation) -> TaskList.EndedBlock? {
        guard let snapshot = library.snapshot else { return nil }
        let test: TestState?
        switch mutation {
        case .complete, .completeInPost: test = nil
        case .setTest(let state): test = state
        case .setPriority(let priority) where (priority ?? Item.priority(in: item.item.inheritedTags)) != .p0:
            return TaskList.endingP0s(item, kept: kept, in: snapshot)
        case .snooze:
            return TaskList.endingP0s(item, kept: kept, in: snapshot)
        default: return nil
        }
        return TaskList.ending(item, test: test, kept: kept, in: snapshot)
    }

    /// A block focus ended through its rows: its group's card offers what's
    /// next (question 21), unless the tick already made an offer there. A
    /// failed-tests focus is let go, in the same ⌘Z as the write.
    private func blockEnded(_ ended: TaskList.EndedBlock) {
        if ended.key == TaskList.testsKey(ended.file) {
            changeKept(withWrite: true) { $0.tests.removeAll { $0.file == ended.file } }
        }
        // The #p0s end with their last, and Today's card offers what's next.
        let p0s = ended.key == TaskList.p0Key
        if p0s, kept.p0s { changeKept(withWrite: true) { $0.p0s = false } }
        // A file's focus moves on with no what's-next offer (question 183):
        // to the next focus, or, with none, back to "What is your focus
        // today?". Only a test file's failed tests are still offered.
        if ended.key == TaskList.fileKey(ended.file) {
            for id in ["today", "all", ended.group] { prompts.reopen(id) }
            promptsChanged += 1
            savePrompts()
            if ended.failed.isEmpty { return }
        }
        guard offers[ended.group] == nil else { return }
        offers[ended.group] = Finished(key: ended.key, fromRow: true, ended: ended)
        if p0s {
            leadOffer = ended.group
            if detailItem.map(TaskList.Key.init) == TaskList.p0Key { closeDetail() }
        }
        saveOffers()
    }

    /// Ticking a kept file's last open task ends its focus, unless it's a
    /// post, whose focus lasts until it's published (question 85).
    private func endsKeptFile(_ item: IndexedItem, _ mutation: Mutation) -> Bool {
        let ends = switch mutation {
        case .complete, .completeInPost: true
        case .setTest(let state): state != .notRun
        default: false
        }
        guard ends, kept.files.contains(item.file), !isPost(item.file), let snapshot = library.snapshot else { return false }
        let key = TaskList.Key(item)
        return !snapshot.items.contains { $0.file == item.file && TaskList.Key($0) != key && SectionFocus.isOpenTask($0.item) }
    }

    /// Ticking a task in a file that's the focus: once the file has no open
    /// tasks, the same write takes its `#focus` line out, so one ⌘Z undoes
    /// both (question 23). Not a post's: its focus lasts until it's
    /// published or removed (question 42). A section that's the focus ends
    /// the same way, its heading's `#focus` taken off, a post's included;
    /// in a test file, once every test in it has run (Focus a block, 52).
    private func finishingFocus(_ item: IndexedItem, _ mutation: Mutation) -> [FileChange] {
        let ends = switch mutation {
        case .complete, .completeInPost: true
        case .setTest(let state): state != .notRun
        default: false
        }
        guard ends else { return [] }
        let path = item.item.path
        var changes: [FileChange] = []
        if library.snapshot?.headings[item.file]?.contains(where: { $0.focus && $0.contains(item.item.line) }) == true {
            changes.append(FileChange(item.file, .edit { text in .success(SectionFocus.finishing(text, path: path)) }))
        }
        if isFocusFile(item.file), !isPost(item.file) {
            changes.append(FileChange(item.file, .edit { text in
                let open = DocumentParser.parse(text, path: path).items.contains(where: SectionFocus.isOpenTask)
                return .success(open ? text : FileFocus.removing(from: text) ?? text)
            }))
        }
        return changes
    }

    // MARK: A section or file as the focus

    /// What Focus Section and Focus File tag (docs/design/focus.md, Focus a block).
    enum Block: Equatable {
        case section(RootPath, SectionFocus.Heading)
        case file(RootPath)
        case project(RootPath)
        /// Every open `#p0`, from Today's p0 card or the menu bar mark.
        case p0s

        var key: TaskList.Key {
            switch self {
            case .section(let file, let heading): TaskList.sectionKey(file, heading: heading.title)
            case .file(let file): TasksController.fileKey(file)
            case .project(let project): TaskList.projectKey(project)
            case .p0s: TaskList.p0Key
            }
        }
    }

    /// Focus Section or Focus File, from a section heading's menu. It joins
    /// the queue as a task does: with a focus already on the group's card,
    /// the heading asks Focus Now or Focus Next; without one, it's one write.
    func focusBlock(_ block: Block, from section: String, behind current: IndexedItem?) {
        guard let current, TaskList.Key(current) != block.key else { return writeBlock(block) }
        refusal = nil
        confirmingFocus = nil
        confirmingBlock = (section, block, current)
    }

    func focusBlockNext(_ block: Block, behind current: IndexedItem) {
        confirmingBlock = nil
        prompts.place(block.key, behind: TaskList.Key(current), on: FocusPrompts.day(Date()))
        savePrompts()
        writeBlock(block)
    }

    func focusBlockNow(_ block: Block, ahead current: IndexedItem) {
        confirmingBlock = nil
        let day = FocusPrompts.day(Date())
        prompts.place(block.key, behind: nil, on: day)
        prompts.place(TaskList.Key(current), behind: block.key, on: day)
        prompts.chose(block.key, on: day)
        savePrompts()
        writeBlock(block)
    }

    private func writeBlock(_ block: Block) {
        confirmingBlock = nil
        switch block {
        case .section(let file, let heading):
            perform("Focus", key: block.key, [FileChange(file, .edit { text in
                SectionFocus.adding(to: text, heading: heading.title, near: heading.line).map { .success($0) }
                    ?? .failure(.notApplicable("It's the focus already."))
            })])
        case .file(let file):
            focusFile(file)
        case .project(let project):
            if !kept.projects.contains(project) { changeKept { $0.projects.insert(project) } }
        case .p0s:
            if !kept.p0s { changeKept { $0.p0s = true } }
        }
    }

    /// Copy (docs/design/tasks.md, Copy on everything that can be focused):
    /// `body` on the clipboard after a `␣⌘ Copy · in <scope>` line, which
    /// files it under its project on the Clipboard tab.
    func copy(_ body: String, project: RootPath?) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(CopyText.filed(body, in: project.map(projectName)), forType: .string)
    }

    /// An item's text as its row shows it, tags out.
    func copy(_ item: IndexedItem) {
        copy(CopyText.untagged(item.item.displayText), project: item.project)
    }

    /// The #p0s focus: "#p0 tasks", then each open one, unfiled, since
    /// they're from every project.
    func copyP0s() {
        guard let snapshot = library.snapshot else { return }
        copy(title: "#p0 tasks", items: TaskList.p0s(in: snapshot), project: nil)
    }

    /// A section, file, phase or project: its title, then its open items.
    func copy(title: String, items: [IndexedItem], project: RootPath?) {
        copy(CopyText.group(title: title, items: items.filter { !$0.item.isDone }.map(\.item.displayText)), project: project)
    }

    /// A section heading's focus items: Focus Section (Remove Focus once
    /// it's the focus) when it's a `##` or deeper heading, then Focus File
    /// (Remove Focus from File), which a published post never offers; then
    /// Copy, in its own group.
    func blockActions(_ section: TaskList.Section, in group: TaskList.Group) -> [HeadingAction] {
        var actions: [HeadingAction] = []
        if let heading = section.block {
            let block = Block.section(section.file, heading)
            actions.append(heading.focus ? HeadingAction(title: "Remove Focus") { [weak self] in self?.unfocusBlock(block) }
                : HeadingAction(title: "Focus Section") { [weak self] in
                    self?.focusBlock(block, from: section.id, behind: group.focus)
                })
        }
        let file = section.file
        if isFocusFile(file) {
            actions.append(HeadingAction(title: "Remove Focus from File") { [weak self] in self?.unfocusFile(file) })
        } else if library.snapshot?.post(at: file)?.isDraft != false {
            actions.append(HeadingAction(title: "Focus File") { [weak self] in
                self?.focusBlock(.file(file), from: section.id, behind: group.focus)
            })
        }
        actions.append(HeadingAction(title: "Copy", perform: { [weak self] in
            self?.copy(title: section.title, items: section.rows, project: group.project)
        }, divided: !actions.isEmpty))
        return actions
    }

    /// Where a phase's Focus Now or Focus Next is asked.
    nonisolated static func phaseID(_ index: Int, of section: TaskList.Section) -> String {
        "\(section.id)#phase\(index)"
    }

    /// A phase line's menu: Focus Phase (Remove Focus once it's the focus),
    /// which tags the phase's `##` heading as Focus Section does, then
    /// Squash Done for the phase's finished items (questions 79 and 80).
    func phaseActions(_ index: Int, of section: TaskList.Section, in group: TaskList.Group) -> [HeadingAction] {
        guard let phases = section.phases, phases.indices.contains(index),
              let heading = library.snapshot?.headings[section.file]?.first(where: { $0.line == phases[index].line }) else { return [] }
        let block = Block.section(section.file, heading)
        var actions = [heading.focus ? HeadingAction(title: "Remove Focus") { [weak self] in self?.unfocusBlock(block) }
            : HeadingAction(title: "Focus Phase") { [weak self] in
                self?.focusBlock(block, from: Self.phaseID(index, of: section), behind: group.focus)
            }]
        let rows = (section.rows + section.folded).filter { section.phase(of: $0) == index }
        actions.append(HeadingAction(title: "Copy", perform: { [weak self] in
            self?.copy(title: phases[index].name, items: rows, project: group.project)
        }, divided: true))
        let finished = rows.filter(\.item.isDone)
        if !finished.isEmpty {
            actions.append(HeadingAction(title: "Squash Done", perform: { [weak self] in self?.squash(finished) }, divided: true))
        }
        // Once it's all done, for as long as it has more than one done line.
        if Self.canSquash(phases[index]) {
            actions.append(HeadingAction(title: "Squash Phase…", perform: { [weak self] in self?.openPhaseSquash(index, of: section) },
                                         divided: finished.isEmpty))
        }
        return actions
    }

    /// Remove Focus: the heading's `#focus`, or the file's line.
    func unfocusBlock(_ block: Block) {
        switch block {
        case .section(let file, let heading):
            perform("Remove Focus", key: block.key, [FileChange(file, .edit { text in
                SectionFocus.removing(from: text, heading: heading.title, near: heading.line).map { .success($0) }
                    ?? .failure(.notApplicable("It isn't the focus."))
            })])
        case .file(let file):
            unfocusFile(file)
        case .project(let project):
            unfocusProject(project)
        case .p0s:
            unfocusP0s()
        }
    }

    /// ⌘Z. A refusal shows on a row from the file it would have changed,
    /// when one is in view; otherwise `elsewhere` takes it to the row's
    /// view, and with nowhere to show it, it beeps.
    /// `shown` is the list in view, held while the undo is read back, and
    /// longer if it reopens or finishes a row that then moves.
    func undo(visible: [IndexedItem], shown: TaskList? = nil, elsewhere: @escaping (RootPath, RefusalText) -> Void) {
        unsnoozed = nil
        refusal = nil
        retryOnLine = nil
        if let shown { holdInPlace(shown, flipping: nil) }
        Task {
            guard let refused = await library.undoLast() else { return undid() }
            hold = nil
            guard let text = RefusalText(refused, rootName: rootName, rootURL: rootURL), let file = refused.file else { return NSSound.beep() }
            if let row = visible.first(where: { $0.file == file }) {
                refusal = (TaskList.Key(row), text)
            } else {
                elsewhere(file, text)
            }
        }
    }

    /// Where a refusal for `file` can show: an open row from it (a done one
    /// otherwise), and the scope that lists it.
    func rowForRefusal(in file: RootPath) -> (scope: String, item: IndexedItem)? {
        guard let snapshot = library.snapshot else { return nil }
        let rows = snapshot.items.filter { $0.file == file && $0.item.kind != .principle }
        guard let item = rows.first(where: { !$0.item.isDone }) ?? rows.first else { return nil }
        let scope: TaskList.Scope = item.project.map { .project($0) } ?? .all
        return (scopeName(scope) ?? PanelState.allTasks, item)
    }

    /// Shows a refusal on a row, after the view has switched to it.
    func show(_ text: RefusalText, on item: IndexedItem) {
        refusal = (TaskList.Key(item), text)
    }

    /// Squash Done on a section, a group or the whole list: its finished
    /// rows roll off now. Nothing is written; ⌘Z brings them back.
    func squash(_ items: [IndexedItem]) {
        refusal = nil
        retryOnLine = nil
        guard let notices else {
            Task { await library.squash(items) }
            return
        }
        let part = SquashNotices.Part(count: items.count, automatic: false, sorted: items.count { $0.item.kind == .triage })
        notices.add(.tasks, part)
        Task {
            if let undo = await library.squash(items, undone: { notices.undid(.tasks, part: part.id) }) {
                notices.attach(.tasks, part: part.id, appSide: undo)
            } else {
                // It didn't happen, so the notice goes.
                notices.undid(.tasks, part: part.id)
            }
        }
    }

    /// Squash in Today: the finished rows, the old copies and the draft
    /// line go together, one notice counting them, and one Undo or ⌘Z
    /// bringing them back (questions 17, 47); also Stale's Finished block,
    /// without the draft.
    func squashToday(_ finished: [IndexedItem], clipboard: ClipboardController,
                     draft: (posts: PostsController, draft: PostsController.Draft)? = nil, in project: RootPath?) {
        guard let notices else { return }
        let copies = clipboard.squashOld(in: project)
        if let draft { draft.posts.squashDraft(draft.draft) }
        let file = draft?.draft.file
        let part = SquashNotices.Part(count: finished.count + copies.count + (draft == nil ? 0 : 1), automatic: false,
                                      copies: copies, draft: file)
        guard part.count > 0 else { return }
        notices.add(.today, part)
        let undone: @MainActor @Sendable () -> Void = { [clipboard, notices, posts = draft?.posts] in
            clipboard.undo(copies: copies)
            if let posts, let file { posts.unsquashDraft(file) }
            notices.undid(.today, part: part.id)
        }
        guard !finished.isEmpty else {
            notices.attach(.today, part: part.id, appSide: library.recordAppSide(undo: undone))
            return
        }
        Task {
            if let undo = await library.squash(finished, undone: undone) {
                notices.attach(.today, part: part.id, appSide: undo)
            } else {
                // The rows stayed, so the copies and draft come back too, and the notice goes.
                undone()
            }
        }
    }

    /// Squash Stale: stale or long-snoozed tasks leave Today and Stale until
    /// their line changes; nothing is written (question 33).
    func squashStale(_ items: [IndexedItem]) {
        guard !items.isEmpty else { return }
        guard let notices else {
            Task { await library.squashStale(items) }
            return
        }
        let part = SquashNotices.Part(count: items.count, automatic: false)
        notices.add(.stale, part)
        Task {
            if let undo = await library.squashStale(items, undone: { notices.undid(.stale, part: part.id) }) {
                notices.attach(.stale, part: part.id, appSide: undo)
            } else {
                notices.undid(.stale, part: part.id)
            }
        }
    }

    /// Snooze All: a snooze on each line, for a length from its menu, one
    /// write and one Undo (question 33; Snooze dates, round 2).
    func snoozeAll(_ items: [IndexedItem], until day: SnoozeDay?) {
        guard let first = items.first else { return }
        perform("Snooze All", key: TaskList.Key(first), items.map { .item($0.item, in: $0.root, .snooze(until: day)) })
    }

    /// Focus on Stale's Failed tests: each test file's failures, kept as
    /// the focus, the first file's leading.
    func focusFailed(_ items: [IndexedItem]) {
        var files: [RootPath] = []
        for item in items where !files.contains(item.file) { files.append(item.file) }
        for file in files.reversed() {
            if let failed = failedTests(in: file) { focusTests(failed) }
        }
    }

    /// Stale's other task block, in Today's scope (or the picked project):
    /// failed tests. Snoozed long moved to Today › Snoozed.
    func failedBlock(within project: RootPath?, now: Date = Date()) -> TaskList? {
        guard let snapshot = library.snapshot else { return nil }
        let list = TaskList.build(snapshot, scope: .all, kept: kept, pick: .failed, within: project, now: now)
        return list.groups.isEmpty ? nil : list
    }

    /// The Snoozed choice's list, in two blocks: Waking (dated, soonest
    /// first), then No date (`noDateBlock`, oldest first). Tasks' lists
    /// every snoozed item in its scope; Today's is a sample, what wakes in
    /// the next week and the undated snoozes past Stale after
    /// (docs/design/tasks.md, Snooze dates, round 2). Nil when nothing's
    /// snoozed there.
    func snoozedList(within project: RootPath?, sample: Bool, search: SearchQuery = SearchQuery(""),
                     now: Date = Date()) -> TaskList? {
        guard let snapshot = library.snapshot else { return nil }
        let stale = Self.staleBefore(now)
        let week = Calendar.current.date(byAdding: .day, value: 7, to: Calendar.current.startOfDay(for: now))
        func build(_ pick: TaskList.Pick) -> TaskList {
            TaskList.build(snapshot, scope: .all, search: search, clearFinished: Preferences.shared.clearFinished, kept: kept,
                           pick: pick, within: project, now: now)
        }
        let waking = build(.waking(before: sample ? week : nil))
        // Nothing snoozed is an empty list, never nil, which reads as the first scan.
        return TaskList.blocks([(nil, waking), (Self.noDateBlock, build(.undated(stale: stale, sample: sample)))]) ?? waking
    }
    static let noDateBlock = "no-date"

    /// Today › New's list, led by its Unsnoozed today block: what woke from
    /// a dated snooze today (Snooze dates, round 2, B).
    func withUnsnoozed(_ new: TaskList?, within project: RootPath?, search: SearchQuery, now: Date = Date()) -> TaskList? {
        guard let snapshot = library.snapshot else { return new }
        let woke = TaskList.build(snapshot, scope: .all, search: search, clearFinished: Preferences.shared.clearFinished,
                                  kept: kept, pick: .unsnoozed, within: project, now: now)
        guard !woke.groups.isEmpty else { return new }
        guard let new, !new.groups.isEmpty else { return TaskList.blocks([(Self.unsnoozedBlock, woke)]) }
        // The first block's list keeps New's own fields; the woken groups lead.
        var merged = TaskList.blocks([(nil, new), (Self.unsnoozedBlock, woke)]) ?? new
        let woken = merged.groups.filter { $0.block == Self.unsnoozedBlock }
        merged.groups = woken + merged.groups.filter { $0.block != Self.unsnoozedBlock }
        return merged
    }
    static let unsnoozedBlock = "unsnoozed"

    /// A list's rows, each once, without the card.
    static func listRows(of list: TaskList) -> [IndexedItem] {
        var seen = Set<TaskList.Key>()
        return list.groups.flatMap { $0.sections.flatMap(\.rows) }.filter { seen.insert(TaskList.Key($0)).inserted }
    }

    /// Today's finished rows, for Stale's Finished block: as the ⋮'s
    /// Squash in Today would take them.
    func todayFinished(within project: RootPath?) -> [IndexedItem] {
        list(.today, within: project)?.finished ?? []
    }

    /// After any undo: a focus reopened takes its offer away with it.
    func undid() {
        let open = Set(library.snapshot?.items.filter { !$0.item.isDone }.map(TaskList.Key.init) ?? [])
        dropOffers { open.contains($0) }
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
    private func holdInPlace(_ list: TaskList, flipping item: IndexedItem?) {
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

    // MARK: Keys

    /// The list's keys, taught by the right-click menu, not shown on rows.
    enum ListKey {
        case up, down, complete, priority(Priority), focus, snooze, open, peekBack, peekAhead

        /// Plain keys only: anything with ⌘, ⌥, ⌃ or ⇧ is the panel's or the app's.
        init?(_ event: NSEvent) {
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                .subtracting([.numericPad, .function, .capsLock])
            // ⌥← ⌥→ step the focus card, since plain arrows move through the rows.
            if modifiers == .option, event.keyCode == 123 || event.keyCode == 124 {
                self = event.keyCode == 123 ? .peekBack : .peekAhead
                return
            }
            guard modifiers.isEmpty else { return nil }
            switch event.keyCode {
            case 126: self = .up
            case 125: self = .down
            case 49: self = .complete
            case 36, 76: self = .open
            default:
                switch event.charactersIgnoringModifiers?.lowercased() {
                case "f": self = .focus
                case "s": self = .snooze
                case let digit?:
                    guard let priority = Int(digit).flatMap(Priority.init(rawValue:)) else { return nil }
                    self = .priority(priority)
                case nil: return nil
                }
            }
        }
    }

    /// The list's rows in order, each with its group.
    private func rows(of list: TaskList) -> [(item: IndexedItem, group: TaskList.Group)] {
        let card = list.p0Group
        return list.p0.map { ($0, card) } + list.groups.flatMap { group in group.sections.flatMap(\.rows).map { ($0, group) } }
    }

    /// The selected row, or the one now in its place when it has left the
    /// list (snoozed, or out of Today).
    func selection(in list: TaskList) -> Row? {
        selectedRow(in: rows(of: list)).map { Row($0.row.item, in: $0.row.group) }
    }

    private func selectedRow(in rows: [(item: IndexedItem, group: TaskList.Group)])
        -> (index: Int, row: (item: IndexedItem, group: TaskList.Group))? {
        guard let selected, !rows.isEmpty else { return nil }
        let index = selected.index(in: rows) ?? min(selectedIndex, rows.count - 1)
        return (index, rows[index])
    }

    /// A click on a row selects it, as the arrow keys do.
    func select(_ item: IndexedItem, in group: TaskList.Group, of list: TaskList) {
        let row = Row(item, in: group)
        selectedIndex = rows(of: list).firstIndex { Row($0.item, in: $0.group) == row } ?? selectedIndex
        selected = row
    }

    /// The progress line's counts: tasks in the list and on its cards, each once, done over
    /// all. Ideas aren't progress, nor are a test file's items (a checklist
    /// worked through in a sitting), and snoozed items are set aside.
    /// Finished rows count until they roll off.
    static func progress(of list: TaskList) -> (done: Int, total: Int) {
        var seen = Set<TaskList.Key>()
        var done = 0
        let cards = ([list.focus] + list.groups.map(\.focus)).compactMap(\.self)
        // A plan's other phases aren't listed, but they're still the scope's tasks.
        for item in cards + list.groups.flatMap({ $0.sections.flatMap { $0.rows + $0.folded } })
        where item.item.kind != .idea && !item.item.isSnoozed && !ShowFile.tests.matches(item.item.path)
            && seen.insert(TaskList.Key(item)).inserted {
            if item.item.isDone { done += 1 }
        }
        return (done, seen.count)
    }

    /// Esc. False when nothing was selected.
    @discardableResult
    func clearSelection() -> Bool {
        guard selected != nil else { return false }
        selected = nil
        return true
    }

    /// Arrows move, starting from the top or the bottom; Space completes;
    /// 0–4 set priority, and the current one clears it; F focuses or takes
    /// focus away; S snoozes or unsnoozes; Return opens, or picks while picking a focus.
    /// False leaves the key to the panel, which beeps.
    func press(_ key: ListKey, in live: TaskList) -> Bool {
        // The list as drawn: during a completion's hold, the held one, so
        // ↓ and Space act on the rows the highlight is among.
        let list = displayed(live)
        let rows = rows(of: list)
        let current = selectedRow(in: rows)
        switch key {
        case .up, .down:
            guard !rows.isEmpty else { return false }
            let next = switch (key, current?.index) {
            case (.up, let index?): max(index - 1, 0)
            case (_, let index?): min(index + 1, rows.count - 1)
            case (.up, nil): rows.count - 1
            default: 0
            }
            selectedIndex = next
            selected = Row(rows[next].item, in: rows[next].group)
            return true
        case .peekBack, .peekAhead:
            if case .peekBack = key { return step(-1, in: list) }
            return step(1, in: list)
        default:
            break
        }
        // While a row asks where its focus goes, Return is Focus Next, the
        // primary.
        if case .open = key, let asking = confirmingBlock {
            focusBlockNext(asking.block, behind: asking.current)
            return true
        }
        if case .open = key, let asking = confirmingFocus,
           let (item, group) = rows.first(where: { TaskList.Key($0.item) == asking }), let focus = group.focus {
            focusNext(item, behind: focus)
            return true
        }
        guard let (index, (item, row)) = current else { return false }
        selectedIndex = index
        selected = Row(item, in: row)
        // A row on the p0 card acts as its row in its group does.
        let group = home(of: item, in: row, of: list)
        // Tracked in another project: Return goes there; nothing changes here.
        if let project = trackedElsewhere(item, in: group) {
            guard case .open = key else { return false }
            goTo(item, in: project)
            return true
        }
        let isIdea = item.item.kind == .idea
        switch key {
        case .complete:
            // Let Go on an idea holds as a tick does.
            finishRow(item, in: group, of: list)
        case .priority(let priority):
            setPriority(item, item.item.priority == priority ? nil : priority)
        case .focus:
            // An idea is never the focus; make it a task first.
            guard !isIdea else { return false }
            if asideTitle(item) != nil {
                toggleSnooze(item)
            } else {
                item.item.isFocus ? unfocus(item) : focus(item, behind: group.focus)
            }
        case .snooze:
            guard snoozeTitle(item) != nil else { return false }
            toggleSnooze(item)
        case .open:
            if picking != nil, !isIdea, !item.item.isDone { pick(item) } else { open(item) }
        case .up, .down, .peekBack, .peekAhead:
            break
        }
        return true
    }

    // MARK: Adding

    /// The + on a group line opens its new-task row, or closes it.
    func toggleAdding(_ group: TaskList.Group) {
        refusal = nil
        addingHere = nil
        addingPhase = nil
        addingSeed += 1
        adding = adding == group.id ? nil : group.id
    }

    /// Rename…: its card opens under the project's card or in its group, and
    /// any new-task row gives way to it.
    func startRenaming(_ project: RootPath, inGroup: Bool) {
        stopAdding()
        renaming = RenameTarget(project: project, inGroup: inGroup)
    }

    /// A group line's Add Task Here: its + row, opened (never closed).
    func startAdding(_ group: TaskList.Group) {
        guard adding != group.id || addingHere != nil else { return }
        refusal = nil
        addingHere = nil
        addingPhase = nil
        addingSeed += 1
        adding = group.id
    }

    /// Right-click's Add Task Here: the group's row, on that section.
    func addHere(_ group: TaskList.Group, _ section: TaskList.Section, phase: String? = nil) {
        refusal = nil
        addingHere = section
        addingPhase = phase
        addingSeed += 1
        adding = group.id
    }

    /// The section last used in a file, by its heading; `.top` the first time.
    func lastPlacement(_ file: RootPath) -> NewTask.Placement {
        let used = UserDefaults.app.dictionary(forKey: Self.newTaskSectionsKey) as? [String: String] ?? [:]
        return used["\(file.root)/\(file.path)"].map { $0.isEmpty ? .top : .section($0) } ?? .top
    }

    private func remember(_ placement: NewTask.Placement, for file: RootPath) {
        // Only Add Task Here reaches a tagged heading; the file's default stands.
        if case .heading = placement { return }
        var used = UserDefaults.app.dictionary(forKey: Self.newTaskSectionsKey) as? [String: String] ?? [:]
        used["\(file.root)/\(file.path)"] = switch placement {
        case .top: ""
        case .section(let name): name
        case .heading: nil
        }
        UserDefaults.app.set(used, forKey: Self.newTaskSectionsKey)
    }

    /// Esc. False when no row was open.
    @discardableResult
    func stopAdding() -> Bool {
        guard adding != nil else { return false }
        adding = nil
        addingHere = nil
        addingPhase = nil
        return true
    }

    /// Where a group's + writes, and whether the file is there yet.
    struct NewTaskTarget: Equatable {
        var file: RootPath
        var exists: Bool
        var name: String { (file.path as NSString).lastPathComponent }
    }

    /// A project's tasks go to the file the setting names, in its top
    /// folder, made only once you say so. A vault or a folder's loose items
    /// get the + only when that file is already there; a tag's group, never.
    func newTaskTarget(_ group: TaskList.Group) -> NewTaskTarget? {
        guard let folder = group.project ?? group.folder else { return nil }
        let name = Preferences.shared.newTasksName
        let file = RootPath(root: folder.root, path: folder.path.isEmpty ? name : folder.path + "/" + name)
        let exists = url(of: file).map { FileManager.default.fileExists(atPath: $0.path) } ?? false
        let isVault = group.project.flatMap { library.snapshot?.project($0) }?.project.isVaultOnly ?? false
        guard exists || group.project != nil && !isVault else { return nil }
        return NewTaskTarget(file: file, exists: exists)
    }

    /// The files a group's tasks come from, for sending one task elsewhere.
    func taskFiles(_ group: TaskList.Group) -> [RootPath] {
        var seen = Set<RootPath>()
        return group.sections.map(\.file).filter { seen.insert($0).inserted }
    }

    /// Writes `- [ ] text #todo` to the file, where `placement` says when
    /// it has sections, making it when `creating`. Nil when it was
    /// written; otherwise why not, naming the section as `named`. A
    /// section that's used is remembered.
    func addTask(_ line: String, to file: RootPath, at placement: NewTask.Placement?, named: String?,
                 creating: Bool) async -> RefusalText? {
        refusal = nil
        let gone = "No such section."
        let change = creating
            ? FileChange(file, .create(NewTask.appending(line, to: "") ?? line + "\n"))
            : FileChange(file, .edit { text in
                NewTask.appending(line, to: text, at: placement ?? .top).map { .success($0) } ?? .failure(.notApplicable(gone))
            })
        guard let refused = await library.perform("Add Task", [change]) else {
            if let placement { remember(placement, for: file) }
            return nil
        }
        if case .notApplicable(_, gone) = refused, let name = named {
            return RefusalText(message: "\((file.path as NSString).lastPathComponent) has no “\(name)” section now. Nothing was added.")
        }
        return RefusalText(refused, rootName: rootName, rootURL: rootURL)
            ?? RefusalText(message: "Couldn't add it to \((file.path as NSString).lastPathComponent).", open: file)
    }

    /// Ignore on "Ignore test folders?": the folders go in the project's
    /// `.spacecommand.toml` ignores, made if it isn't there, through the
    /// Writer. A refusal shows in place of the card's choices.
    func ignore(_ suggestion: TestFolderSuggestion) {
        let ref = suggestion.project
        let file = RootPath(root: ref.root, path: ref.path.isEmpty ? ".spacecommand.toml" : ref.path + "/.spacecommand.toml")
        let entries = suggestion.folders.map { $0 + "/" }
        // A folder's own is a test run's own with --config-dir.
        let at = ref.path.isEmpty ? library.url(of: ref.root).map(Library.configURL(of:)) : url(of: file)
        let exists = at.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
        let kind: FileChange.Kind = exists ? .edit { ConfigEditor.addIgnores(entries, to: $0) }
                                           : .create(ConfigEditor.newFile(ignoring: entries))
        testFoldersRefusal = nil
        Task {
            guard let refused = await library.perform("Ignore Test Folders", [FileChange(file, kind)]) else { return }
            testFoldersRefusal = RefusalText(refused, rootName: rootName, rootURL: rootURL)
        }
    }

    func open(_ item: IndexedItem) {
        opener.open(item.file, line: item.item.lineNumber, anchor: item.item.anchor)
    }

    func open(_ file: RootPath, line: Int? = nil) {
        opener.open(file, line: line)
    }

    /// Wiki links in `root`'s rows: a note opens only when its name matches
    /// one Markdown file in that root, as Obsidian matches it; otherwise the
    /// link is plain text, never a guess.
    func wikiNotes(_ root: RootID) -> WikiNotes? {
        guard let base = library.url(of: root), let notes = library.snapshot?.notes[root] else { return nil }
        return WikiNotes(resolve: { WikiLink.resolve($0, among: notes).map { base.appending(path: $0) } },
                         open: { [opener] in opener.open($0, root: base) })
    }

    func url(of file: RootPath) -> URL? {
        library.url(of: file.root).map { $0.appending(path: file.path) }
    }

    func resolveInterrupted(_ write: InterruptedWrite, restore: Bool) {
        Task { _ = await library.resolveInterrupted(write.id, restore: restore) }
    }

    private func write(_ label: String, _ item: IndexedItem, _ mutation: Mutation, onRefusal: (() -> Void)? = nil,
                       written: (() -> Void)? = nil) {
        let key = TaskList.Key(item)
        let after = finishingFocus(item, mutation)
        // A kept file's focus ends with its last task, in the same ⌘Z.
        let ending = endsKeptFile(item, mutation) ? item.file : nil
        let ended = endedBlock(item, mutation)
        let done: () -> Void = { [weak self] in
            if let ending { self?.changeKept(withWrite: true) { $0.files.remove(ending) } }
            if let ended { self?.blockEnded(ended) }
            written?()
        }
        perform(label, key: key, [.item(item.item, in: item.root, mutation)] + after, onRefusal: onRefusal, onDone: done) { [weak self] line in
            // The same change, on the line picked.
            self?.perform(label, key: key, [FileChange(item.file, .itemOnLine(line, mutation, text: item.item.anchor.text))] + after, onRefusal: onRefusal,
                          onDone: done)
        }
    }

    /// The row's picker, after a refusal for several matching lines.
    func pickLine(_ line: Int) {
        let retry = retryOnLine
        retryOnLine = nil
        retry?(line)
    }

    /// Cancel on the picker: nothing is written.
    func cancelPicker() {
        refusal = nil
        retryOnLine = nil
    }

    /// `onLine` re-runs a one-item change on a line the user picks, when
    /// it's refused for matching several.
    private func perform(_ label: String, key: TaskList.Key, _ changes: [FileChange], onRefusal: (() -> Void)? = nil,
                         onDone: (() -> Void)? = nil, onLine: ((Int) -> Void)? = nil) {
        refusal = nil
        retryOnLine = nil
        confirmingFocus = nil
        confirmingBlock = nil
        picking = nil
        // Its Undo would take back this write instead.
        unsnoozed = nil
        Task {
            guard let refused = await library.perform(label, changes) else { return onDone?() ?? () }
            hold = nil
            onRefusal?()
            if let text = RefusalText(refused, rootName: rootName, rootURL: rootURL) {
                refusal = (key, text)
                if !text.candidates.isEmpty { retryOnLine = onLine }
            }
        }
    }

    private func rootName(_ id: RootID) -> String? {
        library.roots.first { $0.id == id }.map { ($0.info.url.path as NSString).abbreviatingWithTildeInPath }
    }

    private func rootURL(_ id: RootID) -> URL? {
        library.roots.first { $0.id == id }?.info.url
    }
}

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
private struct TagChoiceCard: View {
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

private extension FocusLead {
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
private struct ProjectNextLine<Line: View>: View {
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
private struct ProjectAllLink: View {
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
private struct NewRoundRow: View {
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

private struct ProgressLine: View {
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

/// The Tasks list as lines, for one lazy stack: Quiet's and the budget's
/// folds, then each group's header, its sections' headings and rows, and
/// its "N more", in the order `GroupCard` drew them.
struct TaskLines {
    /// Lines laid out at first, and how many more each time the end nears.
    static let first = 80
    static let step = 200

    /// A line's identity, hashed once when it's made: the lazy stack hashes
    /// every line's id on each change, and these hold paths and group names.
    struct ID: Hashable {
        private enum Of: Hashable {
            case quiet, budget
            case header(String)
            case section(String, String)
            case row(TasksController.Row)
            case more(String)
            case snoozed(String)
        }

        private let of: Of
        private let hash: Int

        private init(_ of: Of) {
            self.of = of
            hash = of.hashValue
        }

        static let quiet = ID(.quiet)
        static let budget = ID(.budget)
        static func header(_ group: String) -> ID { ID(.header(group)) }
        static func section(_ group: String, _ section: String) -> ID { ID(.section(group, section)) }
        static func row(_ row: TasksController.Row) -> ID { ID(.row(row)) }
        static func more(_ group: String) -> ID { ID(.more(group)) }
        static func snoozed(_ group: String) -> ID { ID(.snoozed(group)) }

        static func == (a: ID, b: ID) -> Bool { a.hash == b.hash && a.of == b.of }
        func hash(into hasher: inout Hasher) { hasher.combine(hash) }
    }

    enum Kind {
        case quiet, budget
        case header(TaskList.Group)
        /// A section's heading, and its index in the group.
        case section(TaskList.Group, TaskList.Section, Int)
        case row(TaskList.Group, TaskList.Section, IndexedItem)
        case more(TaskList.Group)
        /// What's snoozed as a whole, in a project's scope (question 92).
        case snoozed(TaskList.Group)
    }

    struct Line: Identifiable {
        let id: ID
        let kind: Kind
        var isFirst = false
        /// A fold or a group's header, with the list's spacing above it.
        var leadsGroup = false
        /// The last line of its section: the section's bottom margin.
        var endsSection = false
        /// The last line of its group: the card's bottom edge.
        var endsGroup = false
    }

    private(set) var lines: [Line] = []

    init(_ list: TaskList) {
        for group in list.groups {
            if group.id == list.firstQuietGroup { lines.append(Line(id: .quiet, kind: .quiet, leadsGroup: true)) }
            if group.id == list.firstFoldedGroup { lines.append(Line(id: .budget, kind: .budget, leadsGroup: true)) }
            lines.append(Line(id: .header(group.id), kind: .header(group), leadsGroup: true))
            for (index, section) in group.sections.enumerated() {
                let listed = section.phases == nil ? section.rows : []
                lines.append(Line(id: .section(group.id, section.id), kind: .section(group, section, index),
                                  endsSection: listed.isEmpty))
                for item in listed {
                    lines.append(Line(id: .row(TasksController.Row(item, in: group)), kind: .row(group, section, item)))
                }
                lines[lines.count - 1].endsSection = true
            }
            if !group.snoozed.isEmpty { lines.append(Line(id: .snoozed(group.id), kind: .snoozed(group))) }
            if group.held > 0 { lines.append(Line(id: .more(group.id), kind: .more(group))) }
            lines[lines.count - 1].endsGroup = true
        }
        // Folded, the Quiet line ends the list.
        if list.quietGroups > 0, list.firstQuietGroup == nil { lines.append(Line(id: .quiet, kind: .quiet, leadsGroup: true)) }
        if !list.foldedGroups.isEmpty, list.firstFoldedGroup == nil {
            lines.append(Line(id: .budget, kind: .budget, leadsGroup: true))
        }
        if !lines.isEmpty { lines[0].isFirst = true }
    }
}

/// A slice of a group's card, for a line in `TaskLines`: the card's
/// surface, its sides, and its rounded top or bottom edge on the first or
/// last line, so the lines together draw `GroupCard`'s card.
private struct CardSlice: ViewModifier {
    let top: Bool
    let bottom: Bool

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface, in: UnevenRoundedRectangle(topLeadingRadius: top ? 12 : 0, bottomLeadingRadius: bottom ? 12 : 0,
                                                                    bottomTrailingRadius: bottom ? 12 : 0, topTrailingRadius: top ? 12 : 0))
            .overlay(CardEdge(top: top, bottom: bottom).stroke(Palette.edge, lineWidth: 1))
    }
}

/// The card's border for one slice: both sides, and the rounded top or
/// bottom where the slice has one, half a point in, as `strokeBorder` draws.
private struct CardEdge: Shape {
    let top: Bool
    let bottom: Bool

    func path(in rect: CGRect) -> Path {
        let (x0, x1) = (rect.minX + 0.5, rect.maxX - 0.5)
        let (y0, y1) = (top ? rect.minY + 0.5 : rect.minY, bottom ? rect.maxY - 0.5 : rect.maxY)
        let r: CGFloat = 11.5
        var path = Path()
        path.move(to: CGPoint(x: x1, y: top ? y0 + r : y0))
        path.addLine(to: CGPoint(x: x1, y: bottom ? y1 - r : y1))
        if bottom {
            path.addArc(tangent1End: CGPoint(x: x1, y: y1), tangent2End: CGPoint(x: x0, y: y1), radius: r)
            path.addArc(tangent1End: CGPoint(x: x0, y: y1), tangent2End: CGPoint(x: x0, y: y0), radius: r)
        } else {
            path.move(to: CGPoint(x: x0, y: y1))
        }
        path.addLine(to: CGPoint(x: x0, y: top ? y0 + r : y0))
        if top {
            path.addArc(tangent1End: CGPoint(x: x0, y: y0), tangent2End: CGPoint(x: x1, y: y0), radius: r)
            path.addArc(tangent1End: CGPoint(x: x1, y: y0), tangent2End: CGPoint(x: x1, y: y1), radius: r)
        }
        return path
    }
}

private extension View {
    func cardSlice(top: Bool = false, bottom: Bool) -> some View {
        modifier(CardSlice(top: top, bottom: bottom))
    }
}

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
private struct TaskRow: View {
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
                RefusalLine(text: refusal.text, tasks: tasks)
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
private struct TriageLine: View {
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
private struct Arrival: ViewModifier {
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

private struct ArrivalTint: View {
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
private struct MoreLine: View {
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
private struct RowActions: View {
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

private struct TierButton: View {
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
private struct ItemMenu: View {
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

/// The focus item, first under the header, on a raised card with a Leaf
/// edge. Its text is cut to two lines, as a row's is; a click shows all of
/// it and where it lives, and it stays shown on every tab until clicked
/// again or Esc; the box completes it.
private struct FocusCard: View {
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
                RefusalLine(text: refusal.text, tasks: tasks)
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
private struct PeekButton: View {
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
private struct FileFocusRow: View {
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
private struct SnoozedLine: View {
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
private struct FocusLabel: View {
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
private struct P0Card: View {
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
private struct CardSource: View {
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
private struct FocusPrompt: View {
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
private struct FocusOffer: View {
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
private struct FailedTestsLine: View {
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
private struct StaleBlockHead: View {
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
private struct FocusPlacement: View {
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
private struct BlockPlacement: View {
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

/// A refused write on its row, in Terracotta, with Open when it helps.
private struct RefusalLine: View {
    let text: RefusalText
    let tasks: TasksController
    @Environment(\.panelState) private var state

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text.message)
                .font(Typeface.prose())
                .foregroundStyle(Palette.terracotta)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = text.detail {
                Text(detail).font(Typeface.meta()).foregroundStyle(Palette.dim)
            }
            if !text.candidates.isEmpty, tasks.retryOnLine != nil {
                // A line per candidate, by number and section, then Cancel.
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(text.candidates, id: \.line) { candidate in
                        Button {
                            tasks.pickLine(candidate.line)
                        } label: {
                            Text(["Line \(candidate.lineNumber)", candidate.section].compactMap(\.self).joined(separator: " · "))
                                .font(Typeface.control())
                                .foregroundStyle(Palette.sage)
                        }
                        .help("Use line \(candidate.lineNumber)")
                        .buttonStyle(.plain)
                    }
                }
                ChoiceRow(choices: [Choice(title: "Cancel") { tasks.cancelPicker() }], hasPrimary: false)
            } else if let file = text.open {
                ChoiceRow(choices: [Choice(title: "Open \((file.path as NSString).lastPathComponent)") { tasks.open(file) }])
            } else if text.openSettings {
                ChoiceRow(choices: [Choice(title: "Open Settings…", help: "Open Settings › Folders") { state?.showSettingsTab(.folders) }])
            }
        }
        .padding(.leading, 30)
        .padding(.bottom, 4)
    }
}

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
private struct NewTaskRow: View {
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
private struct InterruptedCard: View {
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

/// A project's PLAN.md in its own scope: "Plan" with its →, then each phase
/// as a line with its progress. The current phase is in Text, with its items
/// listed under it; the others are only their line (docs/design/projects.md,
/// Project detail).
/// A project's plan: finished phases folded into "✓ N phases done" at the
/// top, which opens in place to list them; every phase in progress or to
/// come keeps its row, in the file's order, the current one bold. A phase
/// that just finished keeps its row until its items roll off
/// (docs/design/tasks.md, Finished phases fold into one line). Any phase
/// line opens in place to list its items, the current one to start with,
/// and an open one has a + that adds to it (Any phase opens in place).
private struct PlanSection<Rows: View>: View {
    let section: TaskList.Section
    let phases: [Plan.Phase]
    let foldOpen: Bool
    let onToggleFold: () -> Void
    let onTogglePhase: (Int) -> Void
    /// Nil when the group has nowhere to add a task.
    var onAddToPhase: ((Int) -> Void)?
    let onOpen: () -> Void
    var onSquash: (() -> Void)?
    /// A phase line's menu, by index.
    var phaseActions: (Int) -> [HeadingAction] = { _ in [] }
    /// Focus Now or Focus Next, asked under a phase's line.
    var asking: (Int) -> AnyView? = { _ in nil }
    /// A finished phase's count, "Squash…": opens the card.
    var onSquashPhase: ((Int) -> Void)?
    /// Squash Phase's card, under its phase's line.
    var squashing: (Int) -> AnyView? = { _ in nil }
    @ViewBuilder var rows: ([IndexedItem]) -> Rows

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// Phases folding, with the items they showed, kept until the fold has
    /// run: the list has already moved them out of `rows`.
    @State private var closing: [Int: [IndexedItem]] = [:]
    /// The finished phases' block, folding.
    @State private var foldClosing = false
    /// `--toggle-phase`: the next open or fold runs over 2 s.
    @State private var slow = false

    private var reduceMotion: Bool { systemReduceMotion }

    var body: some View {
        let folded = phases.indices.filter { phases[$0].isComplete && !section.justFinished.contains($0) }
        let rest = phases.indices.filter { !folded.contains($0) }
        let shown = foldOpen || foldClosing ? phases.indices.map { $0 } : rest
        VStack(alignment: .leading, spacing: 2) {
            SectionHeading(title: section.title, source: section.source, onOpenSource: onOpen, onSquash: onSquash)
                .padding(.bottom, 2)
            // Every count takes the widest count's room, so the bars line up.
            let counts = shown.map { PhaseLine.count(phases[$0]) }
                // A finished phase's "Squash…" takes the count's place.
                + (onSquashPhase != nil && rest.contains { TasksController.canSquash(phases[$0]) } ? [PhaseLine.squashLabel] : [])
            let widest = counts.max { $0.count < $1.count } ?? ""
            if !folded.isEmpty {
                FoldLine(count: folded.count, open: foldOpen, toggle: toggleFold)
                // The finished phases open under it as one block.
                if foldOpen || foldClosing {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(folded, id: \.self) { phase($0, widest: widest) }
                    }
                    .modifier(Reveal(fraction: foldOpen ? 1 : 0))
                    .transition(reveal)
                }
            }
            ForEach(rest, id: \.self) { phase($0, widest: widest, offersSquash: true) }
        }
        #if DEBUG
        .onReceive(NotificationCenter.default.publisher(for: .snapshotTogglePhase)) { note in
            guard let name = note.object as? String else { return }
            slow = true
            if name == "fold" { return toggleFold() }
            if let index = phases.firstIndex(where: { $0.name == name }) {
                togglePhase(index, open: section.openPhases.contains(index))
            }
        }
        #endif
    }

    /// A phase's line, and its items under it while it's open, as one block
    /// that grows down from the line and folds back up into it, so the
    /// lines below follow its bottom edge rather than being drawn over
    /// (BUGS.md, 0.75.5).
    /// A finished phase still in place, before it joins the fold, offers
    /// Squash… in its count (`offersSquash`).
    @ViewBuilder private func phase(_ index: Int, widest: String, offersSquash: Bool = false) -> some View {
        let open = section.openPhases.contains(index)
        let card = squashing(index)
        PhaseLine(phase: phases[index], current: index == section.currentPhase, open: open,
                  focused: section.focusedPhases.contains(index), actions: phaseActions(index), widest: widest,
                  toggle: { togglePhase(index, open: open) },
                  add: onAddToPhase.map { add in { add(index) } },
                  squash: offersSquash && card == nil && TasksController.canSquash(phases[index])
                      ? onSquashPhase.map { squash in { withAnimation(Motion.open) { squash(index) } } } : nil)
        if let asking = asking(index) {
            asking.transition(Motion.reveal)
        }
        if let card {
            card
                .padding(.leading, 6)
                .transition(Motion.reveal)
        }
        let live = open ? items(of: index) : []
        let items = live.isEmpty ? closing[index] ?? [] : live
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 2) { rows(items) }
                .padding(.leading, 10)
                .modifier(Reveal(fraction: open ? 1 : 0))
                .transition(reveal)
        }
    }

    private func items(of index: Int) -> [IndexedItem] {
        section.rows.filter { section.phase(of: $0) == index }
    }

    private func togglePhase(_ index: Int, open: Bool) {
        if open, !reduceMotion { closing[index] = items(of: index) }
        animating { onTogglePhase(index) } then: { closing[index] = nil }
    }

    private func toggleFold() {
        if foldOpen, !reduceMotion { foldClosing = true }
        animating(onToggleFold, then: { foldClosing = false })
    }

    /// Opening and folding: the system's snappy spring, or no movement with
    /// Reduce Motion (docs/design/motion.md).
    private func animating(_ change: () -> Void, then done: @escaping () -> Void) {
        let animation: Animation? = slow ? .linear(duration: 2) : reduceMotion ? nil : .snappy(duration: 0.2)
        withAnimation(animation) { change() } completion: { done() }
    }

    /// Opening grows a block down from zero height; folding is the block's
    /// own `Reveal` running back to zero while `closing` keeps it. With less
    /// motion it only fades in, once the layout is done.
    private var reveal: AnyTransition {
        reduceMotion ? .opacity.animation(.easeOut(duration: 0.2))
            : .asymmetric(insertion: .modifier(active: Reveal(fraction: 0), identity: Reveal(fraction: 1)), removal: .identity)
    }

    /// "✓ 10 phases done", Dim, Text on hover; a click opens or folds it.
    private struct FoldLine: View {
        let count: Int
        let open: Bool
        let toggle: () -> Void
        @State private var hovering = false

        var body: some View {
            Button(action: toggle) {
                Text("✓ \(count) \(count == 1 ? "phase" : "phases") done")
                    .font(Typeface.control())
                    .foregroundStyle(hovering ? Palette.text : Palette.dim)
                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .help(open ? "Fold the finished phases" : "Show the finished phases")
            .accessibilityLabel("\(count) finished \(count == 1 ? "phase" : "phases")")
            .accessibilityValue(open ? "Shown" : "Folded")
        }
    }
}

/// A phase's line: a click opens it in place or folds it, as the fold
/// line does. The current phase is bold, in Text; the others Dim, Text on
/// hover. Open, it shows a + on hover at its end that adds a task to it;
/// every line keeps the +'s room, so the bars line up.
extension Notification.Name {
    /// `--toggle-phase`, for a snapshot partway through an open or fold.
    static let snapshotTogglePhase = Notification.Name("snapshotTogglePhase")
}

/// Shows `fraction` of its content's height from the top, clipped, so a
/// block opening in a list pushes what's under it as it grows.
nonisolated private struct Reveal: ViewModifier, Animatable {
    var fraction: CGFloat

    var animatableData: CGFloat {
        get { fraction }
        set { fraction = newValue }
    }

    func body(content: Content) -> some View {
        RevealLayout(fraction: fraction) { content }
            // Clipped top and bottom only, so a row's selection, which
            // reaches past the block's sides, isn't cut.
            .clipShape(Rows())
    }

    private struct Rows: Shape {
        func path(in rect: CGRect) -> Path { Path(rect.insetBy(dx: -40, dy: 0)) }
    }

    private struct RevealLayout: Layout {
        var fraction: CGFloat

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            let size = subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
            return CGSize(width: size.width, height: size.height * max(fraction, 0))
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            for subview in subviews {
                subview.place(at: bounds.origin, anchor: .topLeading,
                              proposal: ProposedViewSize(width: bounds.width, height: nil))
            }
        }
    }
}

private struct PhaseLine: View {
    let phase: Plan.Phase
    let current: Bool
    let open: Bool
    /// Focus Phase's `#focus` on its heading, drawn as the chip.
    var focused = false
    /// Its right-click menu: Focus Phase, then Squash Done.
    var actions: [HeadingAction] = []
    /// The section's widest count, which sets the count column's width.
    var widest = ""
    let toggle: () -> Void
    var add: (() -> Void)?
    /// A finished phase's count reads "Squash…" in Sage, which opens its card.
    var squash: (() -> Void)?
    @State private var hovering = false
    @State private var hoveringSquash = false

    static func count(_ phase: Plan.Phase) -> String { "\(phase.done) / \(phase.total)" }
    /// Its width's stand-in in the count column, the semibold word with room.
    static let squashLabel = "Squash…  "

    var body: some View {
        HStack(spacing: 8) {
            Button(action: toggle) {
                HStack(spacing: 8) {
                    Group {
                        if focused {
                            TaggedText(text: phase.name + " #focus", size: Typeface.controlSize,
                                       weight: current ? .semibold : .regular, dim: !current && !hovering, lineLimit: 1)
                        } else {
                            Text(phase.name)
                                .font(Typeface.control(current ? .semibold : .regular))
                                .foregroundStyle(current || hovering ? Palette.text : Palette.dim)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    ProgressBar(fraction: phase.total == 0 ? 1 : Double(phase.done) / Double(phase.total))
                        .frame(width: 54)
                    if squash == nil { countColumn(Text(Self.count(phase))) }
                }
                .frame(minHeight: 24)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .picksFocus(actions.first { $0.title == "Focus Phase" }?.perform)
            .contextMenu {
                ForEach(actions.indices, id: \.self) { index in
                    if actions[index].divided { Divider() }
                    Button(actions[index].title, action: actions[index].perform)
                }
            }
            .help(open ? "Fold this phase's tasks" : "Show this phase's tasks")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(phase.name), \(phase.done) of \(phase.total) done\(current ? ", current phase" : "")")
            .accessibilityValue(open ? "Shown" : "Folded")
            .accessibilityHint(open ? "Folds this phase's tasks" : "Shows this phase's tasks")
            if let squash {
                Button(action: squash) {
                    countColumn(Text("Squash…")
                        .font(Typeface.meta(.semibold))
                        .underline(hoveringSquash)
                        .foregroundStyle(Palette.sage))
                        .frame(minHeight: 24)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .fixedSize()
                .onHover { hoveringSquash = $0 }
                .help("Squash the phase's done lines into one")
            }
            if let add {
                AddTaskButton(group: phase.name, open: false, action: add)
                    .opacity(open && hovering ? 1 : 0)
                    .disabled(!open)
                    .accessibilityHidden(!open)
            }
        }
        .onHover { hovering = $0 }
    }

    /// Right-aligned in a column as wide as the widest count, digits
    /// monospaced, so "1 / 1" and "11 / 14" put their bars at one x.
    private func countColumn(_ count: some View) -> some View {
        ZStack(alignment: .trailing) {
            Text(widest).hidden()
            count
        }
        .font(Typeface.meta())
        .monospacedDigit()
        .foregroundStyle(Palette.dim)
    }
}

/// Squash Phase's card, under the phase's line: the one line to write, to
/// edit, what it replaces, then Cancel and Squash (mocks/squash-phase.html, A).
private struct PhaseSquashCard: View {
    let draft: TasksController.PhaseSquashDraft
    let tasks: TasksController

    var body: some View {
        let name = (draft.file.path as NSString).lastPathComponent
        EditCard(action: "Squash \(draft.phase) into one line",
                 note: Text("Replaces \(draft.replaces) done lines in \(name). The heading and its text stay."),
                 verb: "Squash", canSubmit: !draft.text.trimmingCharacters(in: .whitespaces).isEmpty,
                 refusal: draft.refusal?.message,
                 cancel: { withAnimation(Motion.open) { tasks.cancelPhaseSquash() } },
                 submit: { tasks.confirmPhaseSquash() },
                 field: AnyView(CardField(text: Binding(get: { draft.text }, set: { tasks.editPhaseSquash($0) }),
                                          placeholder: "Done (squashed): …", label: "The squashed line", mono: true,
                                          onSubmit: { _ in tasks.confirmPhaseSquash() },
                                          onCancel: { withAnimation(Motion.open) { tasks.cancelPhaseSquash() } })))
    }
}

/// A focus card's right-click menu, the same on Today's card, a scope's
/// and the focus's detail, wherever on the card it's clicked: a project's
/// Go to Project, then Copy (its title, then its open items), then Remove
/// Focus; a section's, file's, phase's or post's Open first; a task's, its
/// own row menu (T205).
struct FocusMenu: View {
    let item: IndexedItem
    let tasks: TasksController
    let remove: () -> Void
    let finish: () -> Void

    var body: some View {
        if item.fileFocus?.p0s == true {
            Button("Copy") { tasks.copyP0s() }
            Divider()
            Button("Remove Focus", action: remove)
        } else if let file = item.fileFocus, file.isProject {
            if let project = item.project {
                Button("Go to Project") { tasks.showPage(project) }
                Divider()
            }
            Button("Copy") { tasks.copy(item) }
            Divider()
            Button("Remove Focus", action: remove)
        } else if let file = item.fileFocus {
            // A section's opens at its heading; failed tests', at the first.
            Button("Open") { tasks.open(item.file, line: file.heading != nil || file.tests != nil ? item.item.lineNumber : nil) }
            Divider()
            Button("Copy") { tasks.copy(item) }
            Divider()
            Button("Remove Focus", action: remove)
        } else {
            ItemMenu(item: item, tasks: tasks, focus: item, toggle: finish)
        }
    }
}

/// The Snooze menus' items (docs/design/tasks.md, Snooze dates, round 2):
/// Tomorrow, In a Week, In a Month, each with its day, then Pick a Date…
/// and No Date, the default marked S, and at the foot what S writes.
struct SnoozeMenuItems: View {
    let snooze: (SnoozeDay?) -> Void
    /// Pick a Date…'s calendar; nil leaves it out.
    var pickDate: (() -> Void)?
    /// In a right-click menu, S shows as the default's key; in a pop-up
    /// menu, where a key would act while it's closed, it's in the words.
    var keys = false

    var body: some View {
        let chosen = Preferences.shared.snoozeFor
        ForEach(TasksController.snoozeLengths, id: \.self) { length in
            if let day = length.day() {
                item(length.menuTitle, TasksController.snoozeDayText(day), isDefault: length == chosen) { snooze(day) }
            }
        }
        if let pickDate { Button("Pick a Date…", action: pickDate) }
        item("No Date", "Until you unsnooze it", isDefault: chosen == .noDate) { snooze(nil) }
        Divider()
        Text("S writes #\(chosen.day()?.tag ?? "snooze")")
    }

    @ViewBuilder private func item(_ title: String, _ detail: String, isDefault: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
            Text(isDefault && !keys ? "\(detail) · S" : detail)
        }
        .keyboardShortcut(isDefault && keys ? KeyboardShortcut("s", modifiers: []) : nil)
    }
}

/// Pick a Date…: a calendar from tomorrow on, then Snooze or Cancel.
struct SnoozeDatePicker: View {
    /// The day picked, or nil for Cancel.
    let done: (SnoozeDay?) -> Void
    @State private var date = Calendar.current.date(byAdding: .day, value: 7, to: Calendar.current.startOfDay(for: .now)) ?? .now

    var body: some View {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: .now)) ?? .now
        VStack(alignment: .leading, spacing: 8) {
            DatePicker("Snooze until", selection: $date, in: tomorrow..., displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
            Text("Writes #\(SnoozeDay(date).tag)")
                .font(Typeface.meta())
                .foregroundStyle(Palette.faint)
            ChoiceRow(choices: [Choice(title: "Cancel") { done(nil) },
                                Choice(title: "Snooze") { done(SnoozeDay(date)) }])
        }
        .padding(12)
        .frame(width: 240)
    }
}

/// The line an Unsnooze leaves in the Snoozed list, with Undo, until the
/// next write (docs/design/mocks/snooze-dates.html).
private struct UnsnoozedLine: View {
    let text: String
    let tasks: TasksController

    var body: some View {
        HStack(spacing: 8) {
            Text("Unsnoozed")
                .foregroundStyle(Palette.dim)
            Text(text)
                .foregroundStyle(Palette.faint)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            Button("Undo") { tasks.undoUnsnooze() }
                .buttonStyle(.plain)
                .font(Typeface.control())
                .foregroundStyle(Palette.sage)
                .help("Snooze it again (⌘Z)")
        }
        .font(Typeface.meta())
        .padding(.horizontal, 12)
        .transition(Motion.reveal)
    }
}
