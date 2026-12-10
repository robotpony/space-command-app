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
    var finished: Set<TaskList.Key> = []
    /// One refusal at a time, on its row; cleared by the next action.
    var refusal: (key: TaskList.Key, text: RefusalText)?
    /// For a refusal over several matching lines: the change again, on the
    /// line picked. Nil where a pick can't help (a change to two files).
    var retryOnLine: ((Int) -> Void)?
    /// The item that would join its group's focus queue, waiting for
    /// Focus Now or Focus Next.
    var confirmingFocus: TaskList.Key?
    /// A section or file that would join its group's focus queue, asked
    /// under the section heading it was picked from (`Section.id`).
    var confirmingBlock: (section: String, block: Block, current: IndexedItem)?
    /// The prompt whose Select your #focus is waiting for a click.
    var picking: String?
    /// A focus checked off, and whether it was a row rather than a card.
    struct Finished: Codable {
        var key: TaskList.Key
        var fromRow: Bool
        /// A section, file or failed-tests focus its rows ended (question 21).
        var ended: TaskList.EndedBlock? = nil
    }

    /// A focus checked off, by its group's id: the group's card offers the
    /// next one until that's answered or ⌘Z reopens it. Kept across launches.
    var offers: [String: Finished]
    /// The group whose focus was checked off on Today's or All tasks' card,
    /// whose offer leads those two.
    var leadOffer: String?
    /// Focus items turned down with Not Now, kept off the cards until you leave.
    var notNow: Set<TaskList.Key> = []
    /// How far ‹ › have stepped the card into its queue, and on what day:
    /// 0 is the front. Leaving the view or a new day returns to it
    /// (docs/design/focus.md, Peek and skip on the card).
    var peek = (at: 0, day: "")
    /// Changed when a prompt is put away, so the card follows. The prompts
    /// themselves are also marked while a list is built, which mustn't
    /// redraw the view.
    var promptsChanged = 0
    @ObservationIgnored var prompts: FocusPrompts
    /// Projects and files made the focus from the app, nothing written.
    var kept: KeptFocus
    /// The focus card shows where its item lives: one state for every tab
    /// and scope, so the card keeps its shape as you move around, and kept
    /// across launches.
    private(set) var cardOpen: Bool
    /// Why "Ignore test folders?" couldn't write, if it couldn't.
    var testFoldersRefusal: RefusalText?
    /// Project Info's ask, from the project's menu: its card opens, with
    /// Project info, and takes the ask.
    var infoProject: RootPath?
    /// The group whose + is open, by id: its new-task row has the field.
    var adding: String?
    /// A project's rename card, while it's open.
    var renaming: RenameTarget?
    /// Add Task Here's section, which the row starts on.
    var addingHere: TaskList.Section?
    /// A plan phase's +: the phase, by name, that the row starts on.
    var addingPhase: String?
    /// Bumped each time a row opens, so it starts afresh.
    var addingSeed = 0
    /// The row the keys act on, picked with the arrow keys, and where it
    /// sat, so a row that leaves the list hands on to the one in its place.
    var selected: Row?
    var selectedIndex = 0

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
    var hold: Hold? {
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

    var holds = 0
    /// The held view's list as it now reads, from its last draw.
    @ObservationIgnored var latestLive: TaskList?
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

    static let promptsKey = "focusPrompts"
    /// Focuses set from the app on a project or file. Not panel state, so
    /// Reset leaves them (question 93); only `--reset-all` forgets them.
    static let keptKey = "focusKept"
    static let keptKeys = [keptKey]
    /// Not panel state, so Reset Panel State leaves it.
    private static let takenOutKey = "postTasksTakenOut"
    private static let openCardsKey = "focusCardOpen"
    /// Per-scope open cards, before 0.36.3: any open counts as open.
    private static let oldOpenCardsKey = "focusCardsOpen"
    static let offersKey = "focusOffers"
    static let leadOfferKey = "focusOfferLeading"
    static let newTaskSectionsKey = "newTaskSections"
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
    var takenOut: Set<TaskList.Key> = []

    func saveTakenOut() {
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

    // MARK: List build (state; its methods are in TasksController+ListBuild.swift)

    @ObservationIgnored var builds: [(key: BuildKey, built: Built)] = []
    /// Saves the prompts once the view update is over, not in it (CR-19);
    /// several changes in one pass save once.
    @ObservationIgnored var promptsSaveQueued = false

    /// The last search built, and the newest asked for while one builds.
    @ObservationIgnored var searchDone: Built?
    @ObservationIgnored var searchNext: (request: SearchRequest, snapshot: IndexSnapshot, now: Date, asked: Int)?
    @ObservationIgnored var searchAsked = 0
    @ObservationIgnored var searchRunning = false
    /// Counts the searches built off the main thread, so the list is read again.
    var searchArrivals = 0
    /// The last search build's time, in ms, for `--search-bench`.
    @ObservationIgnored var lastSearchBuild = 0.0

    /// All tasks' Quiet fold, open: in memory, so it's folded again next launch.
    var quietOpen = false

    /// Today's groups whose "N more" is open, by id, and its closing "N more
    /// in K projects" line: open until you leave Today.
    var moreOpen: Set<String> = []
    var foldOpen = false

    /// The rows Today's budget held back at its last build, and when each
    /// row it has since let in arrived, for the Sage tint that fades.
    @ObservationIgnored var heldBack: Set<TaskList.Key> = []
    @ObservationIgnored var arrivals: [TaskList.Key: Date] = [:]

    // MARK: Rows a file change brings in and takes out (state; its methods are in TasksController+ListBuild.swift)

    /// The list the Tasks tab last drew, the view it was for (scope,
    /// filters and search) and the refresh it came from, to tell what the
    /// next refresh brought in and took out.
    @ObservationIgnored var lastShown: (view: String, refresh: Int, list: TaskList)?
    /// Rows a file change took out, drawn from the list before it while they
    /// fade (docs/design/motion.md, Item leaving a view).
    @ObservationIgnored var leaving: (view: String, list: TaskList, keys: Set<TaskList.Key>, id: Int)?
    var leavingFaded = false
    /// Bumped as a leave ends, so the live list is drawn again.
    var leaveSteps = 0
    @ObservationIgnored var leaves = 0
    /// Bumped when a finished row is due to clear (Settings › Tasks › Clear
    /// finished items), so the lists are built again without it.
    var clock = Date()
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
    @ObservationIgnored var heldEditing: [RootPath: Date]?
    @ObservationIgnored var lastEditing: [RootPath: Date] = [:]
    /// An edit came in while the order was held.
    @ObservationIgnored var editingMoved = false
    /// Bumped as the pointer leaves after one did, to build the list again.
    var editingReleased = 0
    /// The squash notice, for Squash Done and the roll-off.
    @ObservationIgnored var notices: SquashNotices?
    /// Finished rows the notice's Undo brought back: they stay this run.
    var rolledBack: Set<TaskList.Key> = []
    /// Up to when the roll-off has been counted for the notice; what went
    /// before launch isn't news.
    @ObservationIgnored var rollCounted = Date()

    @ObservationIgnored var clearTimer: Timer?

    // MARK: Ticks outside a held list (state; its methods are in TasksController+ListBuild.swift)

    /// Items ticked where no held list draws them (a focus's detail, a
    /// post's tasks), by their new state: drawn so from the tick, the box
    /// filling at once, until the write is read back and the hold is over
    /// (docs/design/motion.md, One completion everywhere). Those views keep
    /// a row they ticked, struck through, so nothing moves.
    var ticked: [TaskList.Key: Bool] = [:]
    @ObservationIgnored var tickIDs: [TaskList.Key: Int] = [:]
    @ObservationIgnored var ticks = 0

    // MARK: New Round (state; its methods are in TasksController+Rounds.swift)

    var round: RoundDraft?

    // MARK: Squash Phase (state; its methods are in TasksController+Rounds.swift)

    var squashing: PhaseSquashDraft?

    /// The last Unsnooze, while it's the last write: its line's words, for
    /// the "Unsnoozed" line and its Undo. Any later write takes it away.
    var unsnoozed: (text: String, id: Int)?
    @ObservationIgnored var unsnoozes = 0

    /// Pick a Date…'s popover is open on this row.
    var pickingSnoozeDate: TaskList.Key?

    // MARK: Triage (state; its methods are in TasksController+Actions.swift)

    /// Sorted triage lines opened again from their folded line: a view only.
    var triageOpened: Set<TaskList.Key> = []

    // MARK: A focus's detail (state; its methods are in TasksController+Focus.swift)

    /// The focus whose detail is open over the tab (docs/design/focus.md,
    /// Focus blocks, simpler): a click on the card opens it.
    var detailItem: IndexedItem?
    /// A block's box asking before it ticks more than one: "Tick 4 open
    /// tasks and end the focus?" (question 20), by the focus's key.
    var askingTickAll: TaskList.Key?
    /// The detail's metadata card, open.
    var detailMetaOpen = false
    /// Puts the detail away, once its focus is done or removed.
    @ObservationIgnored var closeDetail: () -> Void = {}
    /// Section prose read from disk, by file, line and the file's change.
    @ObservationIgnored var proseCache: [String: String] = [:]

    // MARK: The #p0s as the focus (state; its methods are in TasksController+Focus.swift)

    /// Every open `#p0` is the focus (docs/design/focus.md, Focus the #p0s).
    var isFocusP0s: Bool { kept.p0s }
}
