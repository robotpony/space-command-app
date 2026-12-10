import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// What the panel is showing: the tab, each tab's scope, and search. UI state,
/// so it lives app-side (docs/architecture.md, hybrid state). The tab and the
/// scopes are kept across launches.
@MainActor @Observable
final class PanelState {
    /// Four tabs, on ⌘1–⌘4: Today, a mixed home, then Tasks, Posts and
    /// Clipboard. The title picks the project, the same on every tab
    /// (docs/design/panel.md, A project picker, and Projects is a filter).
    enum Tab: String, CaseIterable {
        case today, tasks, posts, clipboard

        /// Which lists a tab draws from, and so which scope names it reads:
        /// Today reads Tasks'.
        enum Kind { case tasks, posts, clipboard }

        var kind: Kind {
            switch self {
            case .today, .tasks: .tasks
            case .posts: .posts
            case .clipboard: .clipboard
            }
        }

        var title: String {
            switch self {
            case .today: "Today"
            case .tasks: "Tasks"
            case .posts: "Posts"
            case .clipboard: "Clipboard"
            }
        }

        var symbol: String {
            switch self {
            case .today: "sun.max"
            case .tasks: "checkmark.square"
            case .posts: "doc.text"
            case .clipboard: "clipboard"
            }
        }

        /// What All stands for on the tab, in its lists' own names.
        var all: String {
            switch self {
            case .today: PanelState.today
            case .tasks: PanelState.allTasks
            case .posts: PanelState.allSites
            case .clipboard: PanelState.allCopies
            }
        }

        var searchPrompt: String {
            switch self {
            case .today: "Search today"
            case .tasks: "Search tasks, tags, files"
            case .posts: "Search posts"
            case .clipboard: "Search copies"
            }
        }

        /// The title with All picked: what All is on the tab, the same in
        /// the picker's All line.
        var allTitle: String {
            switch self {
            case .today: "All today"
            case .tasks: "All tasks"
            case .posts: "All posts"
            case .clipboard: "All copies"
            }
        }

        /// What a tab says when the picked project has nothing on it.
        func nothing(in name: String) -> String {
            switch self {
            case .posts: "No posts in \(name)."
            case .clipboard: "No copies from \(name)."
            default: "Nothing in \(name)."
            }
        }
    }

    nonisolated static let today = "Today"
    nonisolated static let allTasks = "All tasks"
    /// The board: the picker's row under All, and the title while it's open.
    nonisolated static let allProjects = "All projects"
    nonisolated static let allSites = "All sites"
    /// Every copy, whichever project it was made in.
    nonisolated static let allCopies = "All copies"
    /// The names that mean All, each on its own tab.
    nonisolated static let alls: [String: Tab] = [today: .today, allTasks: .tasks,
                                                  allSites: .posts, allCopies: .clipboard]

    /// The Tasks scope menu's filters: what kinds of item the lists show.
    /// Both on by default, and never both off.
    enum Filter: String, CaseIterable {
        case tasks, ideas

        var title: String { self == .tasks ? "Tasks" : "Ideas" }
    }

    /// What the Posts tab lists, from the filter bar: everything, the
    /// notes and docs that aren't drafts, drafts not yet built (a vault's
    /// among them), live drafts (built in `public/`), or published posts.
    /// None overlap (question 48).
    enum PostsShow: String, CaseIterable {
        case both, docs, drafts, live, published

        /// In the title, past the project ("fugu · Live").
        var title: String {
            switch self {
            case .both: "All"
            case .docs: "Docs"
            case .drafts: "Drafts"
            case .live: "Live"
            case .published: "Published"
            }
        }
    }

    /// What Today lists, from the filter bar (docs/design/tasks.md, Today's
    /// filters, questions 23–36): Today as it is, every `#p0` and `#p1`,
    /// every open draft, what's new since the start of the day, or what's
    /// gone stale, finished or failed. `projects` is the board of projects,
    /// only with All picked, which the picker opens rather than the bar
    /// (docs/design/panel.md, All projects is a picker row).
    enum TodayShow: String, CaseIterable {
        // The bar's order (docs/design/panel.md › One order for every
        // filter bar): All, the kind, the states, then set aside.
        case all, drafts, top, new, stale, snoozed, projects

        var title: String {
            switch self {
            case .all: "All"
            case .top: "Top"
            case .drafts: "Drafts"
            case .new: "New"
            case .stale: "Stale"
            case .snoozed: "Snoozed"
            case .projects: "Projects"
            }
        }

        var symbol: String {
            switch self {
            case .all: "square.grid.2x2"
            case .top: "flag"
            case .drafts: "circle"
            case .new: "sparkle"
            case .stale: "hourglass"
            case .snoozed: PanelState.snoozedSymbol
            case .projects: "folder"
            }
        }
    }

    /// What the Clipboard tab lists, from the filter bar: every copy, those
    /// with questions, links and file paths, or the scope's saved references.
    enum ClipShow: String, CaseIterable {
        case all, qa, links, saved

        var title: String {
            switch self {
            case .all: "All"
            case .qa: "Q&A"
            case .links: "Links"
            case .saved: "Saved"
            }
        }
    }

    var tab: Tab {
        didSet {
            guard tab != oldValue else { return }
            focusDetail = nil
            serverReturn = nil
            UserDefaults.app.set(tab.rawValue, forKey: Self.tabKey)
            endSearch()
            leaveView()
        }
    }
    /// A scope's image: a project's health dot.
    @ObservationIgnored var scopeImage: (String) -> NSImage? = { _ in nil }
    /// The picker's projects, folder by folder (`ProjectPicker`).
    @ObservationIgnored var pickerEntries: () -> [PickerEntry] = { [] }
    /// The picker's Today: the projects All today lists, in its order.
    @ObservationIgnored var todayProjects: () -> [RootPath] = { [] }
    /// The project or site a scope name stands for, on a kind of tab; nil
    /// for an All scope or a name that's gone.
    @ObservationIgnored var placeOf: (Tab.Kind, String) -> RootPath? = { _, _ in nil }
    /// A kind of tab's scope name for a project: its project, its site, or
    /// its copies; nil when that tab has none for it.
    @ObservationIgnored var scopeAt: (Tab.Kind, RootPath) -> String? = { _, _ in nil }
    /// The right-click menu on the title: the picked project's Open and
    /// Project Info, or its site's Open and Hide Posts on Posts.
    @ObservationIgnored var scopeMenu: (String) -> NSMenu? = { _ in nil }
    /// The Tasks tab's filters, kept with its scope.
    private(set) var filters: Set<Filter> {
        didSet { UserDefaults.app.set(filters.map(\.rawValue).sorted(), forKey: Self.filtersKey) }
    }
    /// The Tasks tab's file choice, which shows one kind of file's items,
    /// tasks and ideas alike, in place of the filters; nil for by kind.
    private(set) var fileChoice: ShowFile? {
        didSet { UserDefaults.app.set(fileChoice?.rawValue, forKey: Self.fileChoiceKey) }
    }
    /// The Tasks tab's Snoozed choice, after Ideas: every snoozed item in
    /// the scope, in place of the filters and the file choice
    /// (docs/design/tasks.md, Snooze dates, round 2).
    private(set) var snoozedChoice: Bool {
        didSet { UserDefaults.app.set(snoozedChoice, forKey: Self.snoozedChoiceKey) }
    }
    /// The Snoozed choice's icon, which every snoozed row wears too.
    nonisolated static let snoozedSymbol = "moon.zzz"
    /// Whether the Tasks scope in view has a file choice's files.
    @ObservationIgnored var hasFile: (ShowFile) -> Bool = { _ in true }
    /// The Posts tab's choice, kept with its scope.
    private(set) var postsShow: PostsShow {
        didSet { UserDefaults.app.set(postsShow.rawValue, forKey: Self.postsShowKey) }
    }
    /// The Clipboard tab's choice, kept with its scope.
    private(set) var clipShow: ClipShow {
        didSet { UserDefaults.app.set(clipShow.rawValue, forKey: Self.clipShowKey) }
    }
    /// Today's choice.
    private(set) var todayShow: TodayShow {
        didSet { UserDefaults.app.set(todayShow.rawValue, forKey: Self.todayShowKey) }
    }
    /// The project card opened: one setting, so it stays open across tabs
    /// and from one project to the next.
    var projectCardOpen: Bool {
        didSet { UserDefaults.app.set(projectCardOpen, forKey: Self.projectCardKey) }
    }
    /// Project info and Site info start open on every card (the user,
    /// 2026-11-24); these are the ones folded by hand, kept until quit.
    /// A site's folder can be a project's too, so each fold has its own set.
    private var foldedInfo: Set<RootPath> = []
    private var foldedSiteInfo: Set<RootPath> = []

    func infoOpen(_ ref: RootPath, site: Bool = false) -> Bool {
        !(site ? foldedSiteInfo : foldedInfo).contains(ref)
    }

    func setInfoOpen(_ ref: RootPath, site: Bool = false, _ open: Bool) {
        if open {
            if site { foldedSiteInfo.remove(ref) } else { foldedInfo.remove(ref) }
        } else {
            if site { foldedSiteInfo.insert(ref) } else { foldedInfo.insert(ref) }
        }
    }
    /// The project picked in the title, the same on every tab; nil is All.
    private var picked: RootPath? {
        didSet { UserDefaults.app.set(picked.flatMap { try? JSONEncoder().encode($0) } ?? Data(), forKey: Self.pickKey) }
    }
    /// A Tasks, Posts or Clipboard scope saved before the picker, by name,
    /// read as the pick until something is picked (question 62).
    private var legacyPick: (kind: Tab.Kind, name: String)?
    /// A post's detail open over Posts' list: its scope name when it
    /// opened. The scope reads the post's title as it is now
    /// (`detailTitle`), so a title changed in its file follows (T162).
    private var postsDetail: String?
    /// A focus's detail open over the tab, by its project's name, which the
    /// header reads as "space-command · Focus" (docs/design/focus.md, Focus
    /// blocks, simpler). The tab, a pick or a scope leaving puts it away.
    private(set) var focusDetail: String?

    func openFocusDetail(_ project: String) {
        withAnimation(.easeOut(duration: 0.15)) { focusDetail = project }
    }

    /// Show Server Details asked for a site's Preview row: its card opens
    /// with the row lit for a moment (docs/design/posts.md, Preview as
    /// start and stop, 191). Taken once by the card that shows it.
    struct ServerDetailsAsk: Equatable {
        let site: RootPath
        let id: Int
    }
    private(set) var serverDetailsAsk: ServerDetailsAsk?
    /// Where ‹ goes back to after Show Server Details switched to Posts
    /// from elsewhere: the view as it was, and its title.
    private struct ServerReturn {
        let tab: Tab
        let picked: RootPath?
        let legacyPick: (kind: Tab.Kind, name: String)?
        let postsDetail: String?
        let focusDetail: String?
        let todayShow: TodayShow
        let title: String
    }
    private var serverReturn: ServerReturn?

    /// Right-click › Show Server Details on ▶ or ⏹, or a first failed start:
    /// the site's card on Posts, in its own scope, folded open with its
    /// Preview row lit. From anywhere else it switches there, and ‹ comes back.
    func showServerDetails(site name: String, ref: RootPath) {
        let here = tab == .posts && focusDetail == nil && postsDetailInView == nil && scope(of: .posts) == name
        if !here {
            let back = ServerReturn(tab: tab, picked: picked, legacyPick: legacyPick, postsDetail: postsDetail,
                                    focusDetail: focusDetail, todayShow: todayShow, title: title)
            endSearch()
            tab = .posts
            setScope(name)
            serverReturn = back
        }
        serverDetailsAsk = ServerDetailsAsk(site: ref, id: (serverDetailsAsk?.id ?? 0) + 1)
    }

    /// The site's card takes the ask: true once.
    func takeServerDetails(_ site: RootPath) -> Bool {
        guard serverDetailsAsk?.site == site else { return false }
        serverDetailsAsk = nil
        return true
    }

    private func comeBack(_ back: ServerReturn) {
        serverReturn = nil
        tab = back.tab
        legacyPick = back.legacyPick
        postsDetail = back.postsDetail
        todayShow = back.todayShow
        withAnimation(.easeOut(duration: 0.15)) {
            picked = back.picked
            focusDetail = back.focusDetail
        }
        leaveView()
    }

    /// Esc, or the header's ‹. False when no focus's detail was open.
    @discardableResult
    func closeFocusDetail() -> Bool {
        guard focusDetail != nil else { return false }
        withAnimation(.easeOut(duration: 0.15)) { focusDetail = nil }
        return true
    }
    /// The filter bar under the header: shown or hidden as ⌘F or its ⓧ
    /// last left it, across launches; shown at first (docs/design/panel.md;
    /// question 142, when Show the filter bar by default went).
    private(set) var barShown: Bool {
        didSet { if barShown != oldValue { UserDefaults.app.set(barShown, forKey: Self.barShownKey) } }
    }
    /// The picker is open under the title.
    var pickerOpen = false
    private(set) var searching = false
    /// What the lists search for. It follows `typed` (the field): the
    /// first letter of a search, and clearing it, at once; each letter
    /// after that once typing pauses for `typingHold`, so letters typed
    /// in a run draw once (question 149). Set directly, the field follows.
    var query = "" {
        didSet {
            guard typed != query else { return }
            typingWait?.cancel()
            typed = query
        }
    }
    /// What's in search's field.
    var typed = "" {
        didSet {
            guard typed != oldValue, typed != query else { return }
            typingWait?.cancel()
            if typed.isEmpty || query.isEmpty {
                query = typed
                return
            }
            let text = typed
            typingWait = Task { [weak self] in
                try? await Task.sleep(for: Self.typingHold)
                guard !Task.isCancelled, let self, self.typed == text else { return }
                self.query = text
            }
        }
    }
    @ObservationIgnored private var typingWait: Task<Void, Never>?
    /// How long typing may pause before what's typed is searched.
    static let typingHold: Duration = .milliseconds(40)
    /// Search's field has the keyboard. Off while search is open, the list
    /// has it, so the row keys work on what was found (BUGS.md, search keeps
    /// the keyboard).
    var searchFocused = false
    /// ↓ from search's field: the list takes the keyboard, its first row
    /// selected unless one already is. False where there's no list.
    @ObservationIgnored var enterList: () -> Bool = { false }
    /// The app's menu, for the ⋮ button.
    @ObservationIgnored var appMenu: () -> NSMenu = { NSMenu() }
    /// Opens About, for the mark.
    @ObservationIgnored var showAbout: () -> Void = {}
    /// Opens Settings, for empty views that need a folder.
    @ObservationIgnored var showSettings: () -> Void = {}
    /// Opens Settings at a tab.
    @ObservationIgnored var showSettingsTab: (SettingsTab) -> Void = { _ in }
    /// Opens Settings › Sites on a site's page: Site settings…, Preview Settings….
    @ObservationIgnored var showSiteSettings: (RootPath) -> Void = { _ in }
    /// ⌘Z, while the panel is key.
    @ObservationIgnored var undo: () -> Void = {}
    /// Leaving the view: a tab, a scope, or the panel going away.
    @ObservationIgnored var leaveView: () -> Void = {}
    /// Puts the panel away: the mark's click, the ⋮'s Hide Panel, ⌘M and ⌘W.
    /// None of them quits.
    @ObservationIgnored var hide: () -> Void = {}
    /// The green light: floats a docked panel or docks a floating one; with
    /// ⌥ (true), makes a floating panel full height where it is.
    @ObservationIgnored var floatOrDock: (Bool) -> Void = { _ in }
    /// Docked to the screen's left edge, so the › sits at the header's left.
    var dockedLeft = false
    /// Let go away from both edges, or floated by the green light.
    var floating = false
    /// Settings › General › Dock to screen edges: off, the green light
    /// never docks it.
    var docks = true
    /// Docked, the corners that meet the screen's edge are square.
    var squareCorners = DockedFrame.Corners.rounded

    private static let tabKey = "panel.tab"
    /// Each tab's scope before the picker (0.126 and earlier), read once.
    private static let scopesKey = "panel.scopes"
    private static let pickKey = "panel.pick"
    /// The picker's Recent, the last five picks, until it followed Today.
    private static let oldRecentKey = "panel.recent"
    private static let filtersKey = "panel.filters"
    private static let postsShowKey = "panel.postsShow"
    private static let fileChoiceKey = "panel.fileChoice"
    private static let snoozedChoiceKey = "panel.snoozedChoice"
    private static let clipShowKey = "panel.clipShow"
    /// Where the bar was last left: cleared by Reset.
    private static let barShownKey = "panel.barShown"
    private static let projectCardKey = "panel.projectCardOpen"
    private static let todayShowKey = "panel.todayShow"
    /// What's kept across launches, for the panel's reset.
    static let keys = [tabKey, scopesKey, pickKey, filtersKey, postsShowKey, fileChoiceKey, snoozedChoiceKey, clipShowKey, barShownKey,
                       projectCardKey, todayShowKey]

    init() {
        let defaults = UserDefaults.app
        var tab = defaults.string(forKey: Self.tabKey).flatMap(Tab.init(rawValue:)) ?? .today
        if let data = defaults.data(forKey: Self.pickKey) {
            picked = data.isEmpty ? nil : try? JSONDecoder().decode(RootPath.self, from: data)
        } else {
            picked = nil
            // Before the picker: Tasks' Today, All projects and All tasks
            // become their tabs; a project or site on any tab, the pick.
            let saved = defaults.dictionary(forKey: Self.scopesKey) as? [String: String] ?? [:]
            let old = saved[tab.rawValue]
            if let old, let allTab = Self.alls[old] {
                if tab == .tasks { tab = allTab }
            } else if let old {
                legacyPick = (tab.kind, old)
            }
        }
        self.tab = tab
        defaults.removeObject(forKey: Self.oldRecentKey)
        let kept = Set((defaults.stringArray(forKey: Self.filtersKey) ?? []).compactMap(Filter.init(rawValue:)))
        filters = kept.isEmpty ? Set(Filter.allCases) : kept
        let file = defaults.string(forKey: Self.fileChoiceKey).flatMap(ShowFile.init(rawValue:))
        fileChoice = file
        snoozedChoice = file == nil && defaults.bool(forKey: Self.snoozedChoiceKey)
        postsShow = defaults.string(forKey: Self.postsShowKey).flatMap(PostsShow.init(rawValue:)) ?? .both
        clipShow = defaults.string(forKey: Self.clipShowKey).flatMap(ClipShow.init(rawValue:)) ?? .all
        projectCardOpen = defaults.bool(forKey: Self.projectCardKey)
        #if DEBUG
        if CommandLine.arguments.contains("--open-project-card") { projectCardOpen = true }
        #endif
        todayShow = defaults.string(forKey: Self.todayShowKey).flatMap(TodayShow.init(rawValue:)) ?? .all
        barShown = defaults.object(forKey: Self.barShownKey) as? Bool ?? true
        // The board is only there with All picked.
        if todayShow == .projects, picked != nil { todayShow = .all }
    }

    /// Reset Panel State…: Today, with All picked and both filters on.
    func reset() {
        tab = .today
        picked = nil
        legacyPick = nil
        postsDetail = nil
        focusDetail = nil
        serverReturn = nil
        filters = Set(Filter.allCases)
        fileChoice = nil
        snoozedChoice = false
        postsShow = .both
        clipShow = .all
        projectCardOpen = false
        todayShow = .all
        barShown = true
    }

    /// What the lists in view show. The kind filters and the file choice
    /// are the Tasks tab's alone: every other tab, Today included, lists
    /// tasks and ideas alike, so a choice on Tasks never changes Today
    /// (docs/design/panel.md, Filters belong to their tab). A file choice
    /// shows tasks and ideas alike.
    var showsTasks: Bool { tab != .tasks || fileChoice != nil || snoozedChoice || filters.contains(.tasks) }
    var showsIdeas: Bool { tab != .tasks || fileChoice != nil || snoozedChoice || filters.contains(.ideas) }
    /// The Snoozed list is in view: Tasks' choice, or Today's.
    var showsSnoozed: Bool { tab == .tasks ? snoozedChoice : tab == .today && todayShow == .snoozed }
    /// The file choice narrowing the list in view: Tasks' own, nil elsewhere.
    var listFile: ShowFile? { tab == .tasks ? fileChoice : nil }

    /// The filter bar's choice: both kinds, or one.
    func show(_ kinds: Set<Filter>) {
        guard !kinds.isEmpty, kinds != filters || fileChoice != nil || snoozedChoice else { return }
        filters = kinds
        fileChoice = nil
        snoozedChoice = false
        leaveView()
    }

    /// The filter bar's file choice.
    func show(_ file: ShowFile) {
        guard file != fileChoice else { return }
        fileChoice = file
        snoozedChoice = false
        leaveView()
    }

    /// The Tasks bar's Snoozed choice.
    func showSnoozed() {
        guard !snoozedChoice else { return }
        snoozedChoice = true
        fileChoice = nil
        leaveView()
    }

    /// A Today › Snoozed block's title: the full list, Tasks › Snoozed,
    /// for the same project.
    func openSnoozedTasks() {
        showSnoozed()
        tab = .tasks
    }

    func show(_ posts: PostsShow) {
        guard posts != postsShow else { return }
        postsShow = posts
        leaveView()
    }

    func show(_ clip: ClipShow) {
        guard clip != clipShow else { return }
        clipShow = clip
        leaveView()
    }

    func show(_ today: TodayShow) {
        guard today != todayShow, today != .projects || pick == nil else { return }
        todayShow = today
        leaveView()
    }

    /// The picker's All projects is in view: the board.
    var onBoard: Bool { tab == .today && todayShow == .projects && pickName == nil }

    /// The project whose card leads the tab: the one picked, on a list, not
    /// over a detail, and not while search lists only what it found.
    var cardProject: RootPath? {
        guard pickName != nil, focusDetail == nil, postsDetailInView == nil, query.isEmpty else { return nil }
        return pick
    }

    /// Today's bar, in its groups: All and the kind, the states, then set
    /// aside (docs/design/panel.md › One order for every filter bar). The
    /// board isn't on it; it's the picker's.
    static let todayGroups: [[TodayShow]] = [[.all, .drafts], [.top, .new, .stale], [.snoozed]]

    /// The pick in force: the one picked, or one saved before the picker.
    var pick: RootPath? {
        picked ?? legacyPick.flatMap { placeOf($0.kind, $0.name) ?? placeOf(.tasks, $0.name) }
    }

    /// The picked project's name, as the picker lists it; nil for All, or
    /// a project that's gone.
    var pickName: String? {
        guard let pick else { return nil }
        return scopeAt(.tasks, pick) ?? scopeAt(.posts, pick) ?? scopeAt(.clipboard, pick)
    }

    /// The picked project has nothing on this tab: a repo on Posts, a
    /// project with no copies on Clipboard (question 56).
    var pickMissing: Bool {
        guard tab != .today, postsDetailInView == nil, focusDetail == nil, let pick, pickName != nil else { return false }
        return scopeAt(tab.kind, pick) == nil
    }

    private var postsDetailInView: String? {
        guard postsDetail != nil, let title = detailTitle(), detailSite(title) != nil else { return nil }
        return title
    }

    /// Picks a project, or All with nil: the same on every tab.
    func pick(_ ref: RootPath?) {
        legacyPick = nil
        serverReturn = nil
        // A click on the board picks that project and shows its Today, and
        // All (its row, or ⌥⌘1) leaves the board for All today (question 138).
        // The board's search is of projects, so like a tab's it ends there.
        let leavesBoard = onBoard
        if leavesBoard { endSearch() }
        if ref != nil && todayShow == .projects || leavesBoard { todayShow = .all }
        postsDetail = nil
        focusDetail = nil
        guard ref != picked else {
            if leavesBoard { leaveView() }
            return
        }
        withAnimation(.easeOut(duration: 0.15)) { picked = ref }
        leaveView()
    }

    /// The header's title: the picked project, or All, then " · " and the
    /// view or the filter that's on when it isn't All ("fugu · Ideas"), or
    /// the file choice ("fugu · Plan"), or a detail ("fugu · Focus",
    /// "w42 · Post"). One rule for every title (docs/design/panel.md, The
    /// title's delimiter, question 53).
    var title: String {
        let (name, suffix) = titleParts
        return suffix.map { "\(name) · \($0)" } ?? name
    }

    /// The title's name, which the ▾ picks, and what follows it, if anything.
    var titleParts: (name: String, suffix: String?) {
        if let focusDetail { return (focusDetail, "Focus") }
        // A post's title doesn't fit the header: "w42 · Post" (question 41).
        if tab == .posts, let site = detailSite(scope) { return (site, "Post") }
        if onBoard { return (Self.allProjects, nil) }
        let name = pickName ?? tab.allTitle
        switch tab {
        case .posts where postsShow != .both: return (name, postsShow.title)
        case .clipboard where clipShow != .all: return (name, clipShow.title)
        case .today where todayShow != .all: return (name, todayShow.title)
        case .tasks:
            if let fileChoice { return (name, fileChoice.title) }
            if snoozedChoice { return (name, "Snoozed") }
            guard filters.count == 1, let only = filters.first else { return (name, nil) }
            return (name, only.title)
        default: return (name, nil)
        }
    }

    var searchPrompt: String { onBoard ? "Search projects and folders" : tab.searchPrompt }

    var scope: String { scope(of: tab) }

    /// A tab's scope, in its lists' names: the tab's All, the picked
    /// project's, or a post's detail. Today is Today's list, which the
    /// picked project narrows (`todayProject`). A picked project with
    /// nothing on the tab gives its name, and the tab says so.
    func scope(of tab: Tab) -> String {
        if tab == .posts, let detail = postsDetailInView { return detail }
        guard tab != .today, let pick, let name = pickName else { return tab.all }
        return scopeAt(tab.kind, pick) ?? name
    }

    /// The Tasks list in view: Today's, Tasks', or the project's on Projects.
    var tasksScope: String { scope(of: tab.kind == .tasks ? tab : .tasks) }

    /// Today and Tasks are lists of items, which the row keys work on; the
    /// board isn't.
    var showsList: Bool { (tab == .today && !onBoard) || tab == .tasks }

    /// The project Today is narrowed to; nil for All, or on other tabs.
    var todayProject: RootPath? { tab == .today && pickName != nil ? pick : nil }

    /// Where a post's detail goes back to, by the Posts scope; nil outside it.
    @ObservationIgnored var postsBack: (String) -> String? = { _ in nil }
    /// The site of the post whose detail is the Posts scope; nil outside it.
    @ObservationIgnored var detailSite: (String) -> String? = { _ in nil }
    /// The open post detail's title, read from the index now.
    @ObservationIgnored var detailTitle: () -> String? = { nil }

    /// Where the header's ‹ leads: from a post's detail to its list; nil
    /// elsewhere (question 58).
    var backScope: String? {
        // A focus's detail goes back to the tab as it was.
        if focusDetail != nil { return tab == .today ? Tab.today.allTitle : pickName ?? tab.allTitle }
        if tab == .posts, let serverReturn { return serverReturn.title }
        return tab == .posts ? postsBack(scope) : nil
    }

    func goBack() {
        if closeFocusDetail() { return }
        if tab == .posts, let serverReturn { return comeBack(serverReturn) }
        if let backScope { setScope(backScope) }
    }

    /// A scope by name, as the lists use them: an All name opens its tab
    /// with All picked; a post's title opens its detail on Posts; a
    /// project's or site's name picks it.
    func setScope(_ name: String) {
        focusDetail = nil
        serverReturn = nil
        if name == Self.allProjects {
            tab = .today
            pick(nil)
            show(.projects)
        } else if let allTab = Self.alls[name] {
            tab = allTab
            pick(nil)
        } else if tab == .posts, detailSite(name) != nil {
            withAnimation(.easeOut(duration: 0.15)) { postsDetail = name }
            leaveView()
        } else if let ref = placeOf(tab.kind, name) ?? placeOf(.tasks, name) {
            pick(ref)
        } else {
            // Not read yet (`--scope` before the first scan): picked once it is.
            picked = nil
            legacyPick = (tab.kind, name)
            leaveView()
        }
    }

    /// The filter bar's magnifier, or ⌘F on a shown bar: every tab has search.
    func startSearch() -> Bool {
        barShown = true
        searching = true
        searchFocused = true
        return true
    }

    /// A click on a result, or ↓ from the field: search stays open, and
    /// the list has the keyboard.
    func leaveSearchField() {
        searchFocused = false
    }

    /// Esc while the list has the keyboard: back to search's field, the
    /// first of two steps out. False when search isn't open there.
    func returnToSearchField() -> Bool {
        guard searching, !searchFocused else { return false }
        searchFocused = true
        return true
    }

    /// ⌘F on a hidden bar.
    func showBar() {
        barShown = true
    }

    /// A filter bar choice other than All is on, on the tab in view.
    var isNarrowed: Bool {
        switch tab {
        case .today: todayShow != .all && todayShow != .projects
        case .tasks: fileChoice != nil || snoozedChoice || filters != Set(Filter.allCases)
        case .posts: postsShow != .both
        case .clipboard: clipShow != .all
        }
    }

    /// The bar's ⓧ with a choice on: back to All. False when All was on.
    @discardableResult
    func showAll() -> Bool {
        guard isNarrowed else { return false }
        switch tab {
        case .today: show(TodayShow.all)
        case .tasks: show(Set(Filter.allCases))
        case .posts: show(PostsShow.both)
        case .clipboard: show(ClipShow.all)
        }
        return true
    }

    /// The bar's ⓧ at All, a third ⌘F, or Esc once search is away: the bar
    /// goes, search with it. False when it was already hidden.
    @discardableResult
    func hideBar() -> Bool {
        guard barShown else { return false }
        endSearch()
        barShown = false
        return true
    }

    /// Esc. False when there was no search to put away.
    @discardableResult
    func endSearch() -> Bool {
        guard searching else { return false }
        searching = false
        searchFocused = false
        query = ""
        return true
    }

    /// The panel's own keys, which work whenever it's key. They're answered
    /// here, ahead of the main menu, which holds only the app-wide keys.
    func handleKey(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.numericPad, .function, .capsLock])
        // ⌥⌘1: All, in the picker (question 52).
        if flags == [.command, .option] {
            guard event.charactersIgnoringModifiers?.lowercased() == "1" else { return false }
            pick(nil)
            return true
        }
        guard flags == .command else { return false }
        switch event.charactersIgnoringModifiers?.lowercased() {
        // ⌘F shows the filter bar, then opens search in it, then hides it;
        // from the list, it hands the keyboard back to search.
        case "f":
            if !barShown { showBar(); return true }
            return !searching ? startSearch() : searchFocused ? hideBar() : returnToSearchField()
        // ⌘1 to ⌘9: the tabs, in the View menu's order; past the last, nothing.
        case let key? where key.count == 1 && ("1"..."9").contains(key):
            let at = Int(key)! - 1
            guard Tab.allCases.indices.contains(at) else { return false }
            tab = Tab.allCases[at]
            return true
        case "z" where !searchFocused:
            undo()
            return true
        // Minimize and Close, in Mac terms: both just hide the panel.
        case "m", "w":
            hide()
            return true
        default: return false
        }
    }
}

struct PanelView: View {
    let state: PanelState
    let tasks: TasksController
    let posts: PostsController
    let clipboard: ClipboardController
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// The system's Reduce Motion.
    private var reduceMotion: Bool { systemReduceMotion }
    @State private var height: CGFloat = 720

    var body: some View {
        #if DEBUG
        let _ = TaggedText.bodies["PanelView", default: 0] += 1
        #endif
        VStack(alignment: .leading, spacing: 12) {
            PanelHeader(state: state, clipboardDot: clipboard.hasUnopenedQuestions && !Preferences.shared.quietMode)
                .zIndex(1)
            // Search and the tab's filters, on every tab (docs/design/panel.md,
            // The filter bar), unless hidden.
            if state.barShown {
                FilterBar(state: state)
                    .transition(reduceMotion ? .opacity.animation(Motion.fade) : .opacity)
            }
            // Last launch's lists, until the index has caught up (T197).
            let library = tasks.library
            let _ = LaunchTrace.drew(library.waiting ? "the wait" : library.snapshot == nil ? "nothing granted"
                                     : library.catchingUp ? "last launch's lists" : "lists")
            if library.catchingUp, library.snapshot != nil {
                CatchingUpLine(count: library.granted)
                    .transition(.opacity)
            }
            // The list runs down to the panel's bottom edge, so a cut-off
            // row fades out there; its scroll view keeps a margin at the end.
            // A new scope crossfades the list, about 0.15 s; a new tab is
            // instant, since only `setScope` animates (docs/design/motion.md).
            ZStack(alignment: .topLeading) {
                Group {
                    if library.waiting {
                        // Folders granted, no index yet: the wait, named.
                        LaunchWait(library: library)
                    } else if state.focusDetail != nil {
                        FocusDetail(state: state, tasks: tasks)
                    } else if state.pickMissing, let name = state.pickName {
                        // A repo picked on Posts, say (question 56): its card,
                        // then the note below it, stacked, not layered in the
                        // ZStack (T218). While catching up, last launch's
                        // lists may not have what this one finds, so no note:
                        // the Catching up line says why it's quiet (T197).
                        VStack(alignment: .leading, spacing: 12) {
                            if let project = state.cardProject {
                                ProjectCard(project: project, state: state, tasks: tasks)
                                    .id(project)
                            }
                            if !library.catchingUp {
                                EmptyNote(text: state.tab.nothing(in: name))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    } else if state.tab.kind == .tasks {
                        TasksView(state: state, tasks: tasks, clipboard: clipboard)
                    } else if state.tab == .posts {
                        PostsView(state: state, posts: posts, tasks: tasks)
                    } else {
                        ClipboardView(state: state, clipboard: clipboard, tasks: tasks)
                    }
                }
                .id("\(state.tab)|\(state.scope(of: state.tab))|\(state.focusDetail ?? "")")
                .transition(.opacity)
                .environment(\.posts, posts)
                .environment(\.panelState, state)
                // Dimmed, and nothing to tick or write, while catching up.
                .opacity(library.catchingUp ? 0.62 : 1)
                .disabled(library.catchingUp)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            // What search found is marked wherever it shows.
            .environment(\.search, SearchQuery(state.query))
        }
        // Under Reduce Motion the list below moves at once, and the bar fades.
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: state.searching)
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: state.barShown)
        .animation(.easeOut(duration: 0.4), value: tasks.library.catchingUp)
        .padding(EdgeInsets(top: 14, leading: 12, bottom: 0, trailing: 12))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(\.panelHeight, height)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        // The margins and the gaps between the panel's parts drag it.
        .background(PanelDragSpace())
        // Solid charcoal, not Liquid Glass: an anchor, not a toy.
        .background(Palette.base)
        // The teaser's stripe, thin, docked or floating (question 61, C).
        // Flattened: drawn plainly inside the clip below, in this non-opaque
        // window, the window server gives clicks on it to the window behind
        // (macOS 27.2; why isn't known, but both were needed; T43).
        .overlay(alignment: .top) { AboutStripe(height: Self.stripe, block: 12).drawingGroup().allowsHitTesting(false) }
        // The top edge's grip: the stripe and the margin under it, down to
        // the header (BUGS.md, top edge resize).
        .overlay(alignment: .top) { PanelTopEdge().frame(height: 14) }
        // The fade reaches the bottom corners, so it's kept inside them.
        .clipShape(outline)
        // No line along the top, under the stripe, or along a bottom flush
        // with the screen's: the panel joins the menu bar (the user, T96).
        .overlay(outline.strokeBorder(Palette.edge)
            .padding(.bottom, state.squareCorners.flushBottom ? -1 : 0)
            .mask(alignment: .top) { Color.black.padding(.top, Self.stripe) })
    }

    private static let stripe: CGFloat = 6

    /// Rounded, but square where a docked panel meets the screen's edge.
    private var outline: UnevenRoundedRectangle {
        let square = state.squareCorners
        func radius(_ isSquare: Bool) -> CGFloat { isSquare ? 0 : 18 }
        return UnevenRoundedRectangle(topLeadingRadius: radius(square.topLeft), bottomLeadingRadius: radius(square.bottomLeft),
                                      bottomTrailingRadius: radius(square.bottomRight), topTrailingRadius: radius(square.topRight))
    }
}

/// The mark, the title as the scope menu, and the tabs. A double-click on
/// the empty space hides the panel; a drag there still moves it.
private struct PanelHeader: View {
    let state: PanelState
    /// An unopened "␣⌘ Questions" copy waits on the Clipboard tab.
    var clipboardDot = false

    var body: some View {
        HStack(spacing: 8) {
            // The lights lead; About is in the ⋮ menu (docs/design/panel.md,
            // Stoplights). Always on since Window buttons went (question 139).
            WindowButtons(floating: state.floating, docks: state.docks, hide: { state.hide() },
                          floatOrDock: { state.floatOrDock($0) })
            if let back = state.backScope {
                // 4 pt from the lights and from the title.
                // An All scope by its title ("All posts").
                BackButton(to: PanelState.alls[back]?.allTitle ?? back) { state.goBack() }
                    .padding(.leading, -4)
                    .padding(.trailing, -4)
            }
            // The title takes the room it needs before the empty space does.
            ScopeTitle(state: state)
                .layoutPriority(1)
            Color.clear
                .frame(minWidth: 8, maxWidth: .infinity, maxHeight: 28)
                .overlay(PanelDragSpace())
            TabBar(state: state, clipboardDot: clipboardDot)
        }
        // The ⋮'s box overhangs the content edge, so its dots sit where the
        // panel's corner curve starts (18pt in, its radius).
        .padding(.leading, 4)
        .padding(.trailing, -6)
        .background(Palette.base)
    }
}

/// The title is the project picker, the same on every tab: a click opens
/// it under the title, a right-click the picked project's menu
/// (docs/design/panel.md, A project picker, and Projects as a tab).
private struct ScopeTitle: View {
    @Bindable var state: PanelState
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 4) {
            // The name keeps its weight, since it's what the ▾ picks; the
            // view or filter after it is Dim and regular, and a long name is
            // cut before it, so it always shows (question 53).
            let (name, suffix) = state.titleParts
            HStack(spacing: 0) {
                Text(name)
                    .font(Typeface.title())
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                if let suffix {
                    Text("\u{00A0}·\u{00A0}\(suffix)")
                        .font(Typeface.ui(16, weight: .regular))
                        .foregroundStyle(Palette.dim)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            Chevron()
                .stroke(Palette.dim, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                .frame(width: 12, height: 12)
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 24)
        .background(hovering || state.pickerOpen ? Palette.overlay : .clear, in: .rect(cornerRadius: 6))
        .padding(.horizontal, -4)
        .overlay(ClickTarget(toolTip: state.focusDetail != nil ? state.backScope.map { "Back to \($0)" } : "Pick a project",
                             opensMenu: true, onHover: { hovering = $0 },
                             contextMenu: { [state] in state.pickName == nil || state.focusDetail != nil ? nil : state.scopeMenu(state.scope) }) { _ in
            press()
        })
        .popover(isPresented: $state.pickerOpen, arrowEdge: .bottom) {
            ProjectPicker(state: state)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Project: \(state.title)")
        .accessibilityHint("Picks the project")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { press() }
    }

    private func press() {
        // A focus's detail: its menu goes back (Focus blocks, simpler).
        if state.closeFocusDetail() { return }
        state.pickerOpen.toggle()
    }
}

/// The file views, Clipboard, then the ⋮, evenly spaced: the header's
/// width goes to the title.
private struct TabBar: View {
    let state: PanelState
    var clipboardDot = false

    var body: some View {
        HStack(spacing: 2) {
            ForEach([PanelState.Tab.today, .tasks, .posts], id: \.self) { tab in
                TabButton(tab: tab, state: state)
            }
            TabButton(tab: .clipboard, state: state, dot: clipboardDot)
            // Its dots are thinner than a tab's glyph, so it sits 4pt closer
            // than a tab would, to look evenly spaced.
            // Read when clicked: the app sets these after the panel is built,
            // and they aren't observed.
            MoreButton(menu: { state.appMenu() })
                .padding(.leading, -4)
        }
    }
}

/// The ␣⌘ mark at the start of a header. Clicking it opens About.
/// The stoplights: the system's small utility-panel close and zoom buttons,
/// no minimize, coloured while the panel is key and grey otherwise. Red
/// hides the panel, as ⌘W does, and never quits; green floats a docked
/// panel or docks a floating one, and ⌥-click makes a floating one full
/// height where it is.
struct WindowButtons: NSViewRepresentable {
    let floating: Bool
    /// Off, the green light makes a floating panel full height instead.
    var docks = true
    let hide: () -> Void
    let floatOrDock: (Bool) -> Void

    #if DEBUG
    /// `--snapshot`: the lights in red and green, as they look in use. The
    /// system's buttons draw an inactive window's grey off screen, since
    /// the app is never active in a snapshot run, so they're drawn here.
    static var drawnActive = false
    #endif

    final class Lights: NSView {
        let close = NSWindow.standardWindowButton(.closeButton, for: [.titled, .closable, .utilityWindow])!
        let zoom = NSWindow.standardWindowButton(.zoomButton, for: [.titled, .closable, .resizable, .utilityWindow])!
        var hide: () -> Void = {}
        var floatOrDock: (Bool) -> Void = { _ in }
        /// The pointer is over the lights: the system's buttons show, coloured.
        private var hovering = false
        /// While the panel isn't key, our own grey dots, in a tone that reads
        /// on the header in both modes: the system's inactive grey is meant
        /// for its own title bar and all but vanishes on ours (T226). The
        /// system buttons stay on top, see-through, for clicks and hover.
        private var drawsInactive: Bool {
            #if DEBUG
            if WindowButtons.drawnActive { return false }
            #endif
            return window?.isKeyWindow != true && !hovering
        }

        override init(frame: NSRect) {
            super.init(frame: frame)
            for (index, button) in [close, zoom].enumerated() {
                button.target = self
                button.action = index == 0 ? #selector(closeClicked) : #selector(zoomClicked)
                button.isEnabled = true
                addSubview(button)
            }
            close.toolTip = "Hide Panel (⌘W)"
            close.setAccessibilityLabel("Hide Panel")
        }

        required init?(coder: NSCoder) { fatalError() }

        override var intrinsicContentSize: NSSize {
            NSSize(width: close.frame.width + 6 + zoom.frame.width, height: max(close.frame.height, 16))
        }

        override func layout() {
            super.layout()
            let y = (bounds.height - close.frame.height) / 2
            close.setFrameOrigin(NSPoint(x: 0, y: y))
            zoom.setFrameOrigin(NSPoint(x: close.frame.width + 6, y: y))
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                           owner: self))
        }

        override func mouseEntered(with event: NSEvent) { hovering = true; refresh() }
        override func mouseExited(with event: NSEvent) { hovering = false; refresh() }

        override func viewDidChangeEffectiveAppearance() {
            super.viewDidChangeEffectiveAppearance()
            needsDisplay = true
        }

        private func refresh() {
            let alpha: CGFloat = drawsInactive ? 0 : 1
            close.alphaValue = alpha
            zoom.alphaValue = alpha
            close.needsDisplay = true
            zoom.needsDisplay = true
            needsDisplay = true
        }

        override func draw(_ dirtyRect: NSRect) {
            if drawsInactive { drawInactive(); return }
            drawActive()
        }

        private func drawInactive() {
            let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            // Between the header (base) and the dim text, as a window's grey dots sit.
            let fill = dark ? Self.colour(0x564d43) : Self.colour(0xdcd2c5)
            let edge = dark ? Self.colour(0x695f54) : Self.colour(0xc6b9a9)
            for button in [close, zoom] {
                let path = Self.dot(in: button.frame)
                fill.setFill()
                path.fill()
                edge.setStroke()
                path.lineWidth = 0.5
                path.stroke()
            }
        }

        static func colour(_ rgb: Int) -> NSColor {
            NSColor(srgbRed: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
        }

        static func dot(in frame: NSRect) -> NSBezierPath {
            let side = min(frame.width, frame.height) - 1
            let dot = NSRect(x: frame.midX - side / 2, y: frame.midY - side / 2, width: side, height: side)
            return NSBezierPath(ovalIn: dot.insetBy(dx: 0.25, dy: 0.25))
        }

        /// `--snapshot`: the lights in red and green, as they look in use.
        private func drawActive() {
            #if DEBUG
            guard WindowButtons.drawnActive else { return }
            close.isHidden = true
            zoom.isHidden = true
            for (button, fill, edge) in [(close, 0xFF5F57, 0xE0443E), (zoom, 0x28C840, 0x1AAB29)] {
                let path = Self.dot(in: button.frame)
                Self.colour(fill).setFill()
                path.fill()
                Self.colour(edge).setStroke()
                path.lineWidth = 0.5
                path.stroke()
            }
            #endif
        }

        @objc private func closeClicked() { hide() }
        /// ⌥ as the click itself had it, not the keyboard's state now.
        @objc private func zoomClicked() {
            floatOrDock((NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags).contains(.option))
        }

        // Coloured while the panel is key, grey otherwise, as in any window.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            guard let window else { return }
            for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(keyChanged), name: name, object: window)
            }
            refresh()
        }

        @objc private func keyChanged() { refresh() }
    }

    func makeNSView(context: Context) -> Lights { Lights() }

    func updateNSView(_ view: Lights, context: Context) {
        view.hide = hide
        view.floatOrDock = floatOrDock
        let title = !docks ? "Full Height" : floating ? "Dock Panel" : "Float Panel"
        view.zoom.toolTip = title
        view.zoom.setAccessibilityLabel(title)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: Lights, context: Context) -> CGSize? {
        CGSize(width: nsView.intrinsicContentSize.width, height: 24)
    }
}

/// ‹ in a project scope: back to the list you came from, Today or All tasks.
/// The title beside it stays the scope picker.
struct BackButton: View {
    let to: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Chevron()
            .stroke(hovering ? Palette.text : Palette.dim,
                    style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            .rotationEffect(.degrees(90))
            .frame(width: 12, height: 12)
            // The affordance floor: a 24pt hit area.
            .frame(width: 24, height: 24)
            .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 6))
            .overlay(ClickTarget(toolTip: "Back to \(to)", onHover: { hovering = $0 }) { _ in action() })
            .accessibilityElement()
            .accessibilityLabel("Back to \(to)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

/// Opens the app's menu, the same one as right-clicking the mark: a
/// vertical ⋮, narrower than the tabs and never pressed, so it reads as
/// secondary rather than as another tab. Unlike the tabs, it has no hover state.
struct MoreButton: View {
    let menu: () -> NSMenu
    @State private var anchor = MenuAnchor()

    var body: some View {
        VStack(spacing: 2.5) {
            ForEach(0..<3, id: \.self) { _ in
                Circle().frame(width: 3, height: 3)
            }
        }
        .foregroundStyle(Palette.dim)
        // The affordance floor: a 24pt-wide hit area, the tabs' height.
        .frame(width: 24, height: 28)
        .overlay(ClickTarget(toolTip: "Hide Panel, Settings…, About, Help, Quit", opensMenu: true, anchor: anchor) {
            menu().popUp(below: $0, trailing: true)
        })
        .accessibilityElement()
        .accessibilityLabel("Space Command menu")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if let view = anchor.view { menu().popUp(below: view, trailing: true) } }
    }
}

/// The panel's empty space: a drag moves the panel. It's behind the panel's
/// content and each list's, so controls keep their clicks. The window's
/// isMovableByWindowBackground isn't enough: a window of SwiftUI content
/// doesn't move by it, though its views all say they may (macOS 27.2,
/// Xcode 27.2; plain AppKit content in the same window does).
struct PanelDragSpace: NSViewRepresentable {
    final class Space: NSView {
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }

    func makeNSView(context: Context) -> Space { Space() }

    func updateNSView(_ view: Space, context: Context) {}
}

/// The panel's top edge: a drag moves the top and leaves the bottom. It takes each drag
/// event as it comes, rather than looping, since a click that activates the
/// app reaches the panel late (Panel.hold).
struct PanelTopEdge: NSViewRepresentable {
    final class Edge: NSView {
        private var offset: CGFloat?

        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(NSTrackingArea(rect: bounds, options: [.cursorUpdate, .activeAlways, .inVisibleRect], owner: self))
        }

        override func cursorUpdate(with event: NSEvent) {
            NSCursor.frameResize(position: .top, directions: .all).set()
        }

        override func mouseDown(with event: NSEvent) {
            guard let window else { return }
            offset = window.frame.maxY - NSEvent.mouseLocation.y
        }

        override func mouseDragged(with event: NSEvent) {
            guard let window, let offset, let visible = window.screen?.visibleFrame else { return }
            window.setFrame(DockedFrame.frame(window.frame, topAt: NSEvent.mouseLocation.y + offset, in: visible), display: true)
        }

        override func mouseUp(with event: NSEvent) {
            guard offset != nil, let window else { return }
            offset = nil
            // Docked keeps or drops its height, floating its place, as after
            // a resize from any other edge.
            window.delegate?.windowDidEndLiveResize?(Notification(name: NSWindow.didEndLiveResizeNotification, object: window))
        }
    }

    func makeNSView(context: Context) -> Edge { Edge() }

    func updateNSView(_ view: Edge, context: Context) {}
}

extension View {
    /// A panel list's content, in its scroll view: at least as tall as the
    /// list, so the space under the last row and between rows drags the panel.
    func dragsPanelBehind() -> some View {
        ZStack(alignment: .top) {
            Color.clear.containerRelativeFrame(.vertical)
            // The list's end margin, here so it drags too.
            self.padding(.bottom, 8)
        }
        .background(PanelDragSpace())
    }
}

/// The click target for a header control, in AppKit. In the panel, which
/// never activates the app, SwiftUI's buttons fired twice with a tooltip.
/// This takes the first click without the panel being key, opens a menu on
/// mouse-down as a pop-up button does, and acts on mouse-up otherwise.
struct ClickTarget: NSViewRepresentable {
    var toolTip: String?
    var opensMenu = false
    var onHover: ((Bool) -> Void)?
    /// The right-click menu, if any.
    var contextMenu: (() -> NSMenu?)?
    /// Holds the view, for a menu opened from elsewhere ("Choose Another File…").
    var anchor: MenuAnchor?
    let action: (NSView) -> Void

    final class Target: NSView {
        var opensMenu = false
        var onHover: ((Bool) -> Void)?
        var contextMenu: (() -> NSMenu?)?
        var action: (NSView) -> Void = { _ in }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func menu(for event: NSEvent) -> NSMenu? {
            contextMenu?()
        }

        override func mouseDown(with event: NSEvent) {
            guard opensMenu else { return }
            // Never activate the app here: activating cancels a menu that's
            // opening, so the first click would only flicker.
            action(self)
            onHover?(false)
        }

        override func mouseUp(with event: NSEvent) {
            guard !opensMenu, bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
            action(self)
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            guard onHover != nil else { return }
            addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                           owner: self))
        }

        override func mouseEntered(with event: NSEvent) { onHover?(true) }
        override func mouseExited(with event: NSEvent) { onHover?(false) }
    }

    func makeNSView(context: Context) -> Target { Target() }

    func updateNSView(_ view: Target, context: Context) {
        anchor?.view = view
        // Only when it changes: setting it again, as every hover redraw did,
        // restarts AppKit's tooltip delay, so a control with a hover state
        // (the ‹) never showed its tip.
        if view.toolTip != toolTip { view.toolTip = toolTip }
        view.opensMenu = opensMenu
        view.onHover = onHover
        view.contextMenu = contextMenu
        view.action = action
    }
}

/// A control's view, kept so its menu can open from another click.
@MainActor final class MenuAnchor {
    weak var view: NSView?
}

@MainActor
extension NSMenu {
    /// Opens just under `view`, left edges aligned, or right edges for a
    /// control at the trailing end, so the menu stays clear of the pointer.
    func popUp(below view: NSView, trailing: Bool = false) {
        let below = view.isFlipped ? view.bounds.maxY + 4 : view.bounds.minY - 4
        let x = trailing ? view.bounds.maxX - size.width : view.bounds.minX
        popUp(positioning: nil, at: NSPoint(x: x, y: below), in: view)
    }
}

/// A tab's icon: Text when it's the open tab or hovered, Dim otherwise.
/// Hovering brightens the icon only; the background is the open tab's.
private struct TabButton: View {
    let tab: PanelState.Tab
    let state: PanelState
    /// A still Terracotta dot at the icon's corner, as the #p0 dot.
    var dot = false
    @State private var hovering = false

    var body: some View {
        let selected = state.tab == tab
        Button {
            // A click on the open tab does nothing: the filter bar and the
            // picker change what it shows (panel.md › No second click on a tab).
            if !selected { state.tab = tab }
        } label: {
            Image(systemName: tab.symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(selected || hovering ? Palette.text : Palette.dim)
                // Flattened, as the filter bar's: unflattened, a snapshot
                // drew some symbols white in light mode.
                .drawingGroup()
                .frame(width: 24, height: 28)
                .background(selected ? Palette.overlay : .clear, in: .rect(cornerRadius: 7))
                .overlay(alignment: .topTrailing) {
                    if dot {
                        Circle().fill(Palette.terracotta)
                            .frame(width: 5, height: 5)
                            .offset(x: -3, y: 6)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(dot ? "\(tab.title): questions to answer"
              : tab.title)
        .accessibilityLabel(dot ? "\(tab.title), questions to answer" : tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// One choice in the filter bar: an icon, named only while it's on
/// (docs/design/panel.md, One naming rule for every filter bar).
private struct FilterChoice: Identifiable {
    var id: String { title }
    let title: String
    let symbol: String
    let on: Bool
    var enabled = true
    /// Posts' marks are solid shapes, which read larger than the line icons
    /// beside them, so they're drawn a little smaller.
    var scale: CGFloat = 1
    let pick: () -> Void
}

/// The filter bar under the header: a magnifier, a hairline, then the
/// tab's choices, in one Overlay tray with the choice that's on in Surface,
/// and a small ⓧ that hides it (docs/design/panel.md, Tab places and a
/// visible Show, and The filter bar; mocks/tab-places.html, A2). Its buttons
/// are the tabs' size, so it's as tall as the tab bar. A click on the
/// magnifier, or ⌘F, opens search over the choices; Esc or search's ⓧ
/// folds it back.
private struct FilterBar: View {
    let state: PanelState

    var body: some View {
        let groups = Self.groups(state)
        Group {
            // A tab with no choices has search alone, open at rest.
            if state.searching || groups.isEmpty {
                SearchField(state: state, prompt: state.searchPrompt, alone: groups.isEmpty)
            } else {
                HStack(spacing: 2) {
                    BarButton(symbol: "magnifyingglass", title: "Search", named: false, on: false) { _ = state.startSearch() }
                        .help("Search (⌘F)")
                    if !groups.isEmpty {
                        // The choice that's on is named; when even that won't fit, its name goes.
                        ViewThatFits(in: .horizontal) {
                            row(groups, namesOn: true)
                            row(groups, namesOn: false)
                        }
                    }
                    Spacer(minLength: 0)
                    // Back to All with a choice on; at All, hides the bar.
                    // Smaller and fainter than search's ⓧ.
                    let narrowed = state.isNarrowed
                    Button { if !state.showAll() { state.hideBar() } } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(Palette.faint)
                            .frame(width: 24, height: 24)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help(narrowed ? "Show All" : "Hide the filter bar (⌘F shows it)")
                    .accessibilityLabel(narrowed ? "Show All" : "Hide the filter bar")
                }
            }
        }
        .padding(2)
        // Its blank space drags the panel, as the panel's other gaps do.
        .background(PanelDragSpace())
        .background(Palette.overlay, in: .rect(cornerRadius: 9))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Filter bar")
    }

    private func row(_ groups: [[FilterChoice]], namesOn: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                Rule()
                ForEach(group) { choice in
                    BarButton(symbol: choice.symbol, title: choice.title,
                              named: choice.on && namesOn, on: choice.on, enabled: choice.enabled,
                              scale: choice.scale, action: choice.pick)
                }
            }
        }
        .fixedSize()
    }

    /// A hairline between the magnifier and the choices, and between the
    /// kinds and the file choices.
    private struct Rule: View {
        var body: some View {
            Rectangle().fill(Palette.faint).opacity(0.45).frame(width: 1, height: 14).padding(.horizontal, 2)
        }
    }

    /// Posts' ring, half-filled ring and dot against the line icons.
    static let markScale: CGFloat = 0.88
    /// Heavier, so the smaller marks keep 100%'s stroke and fill.
    static let markWeight: Font.Weight = .bold

    /// The tab's choices, in groups; none on the board, which has only
    /// search.
    static func groups(_ state: PanelState) -> [[FilterChoice]] {
        switch state.tab {
        case .today:
            if state.onBoard { return [] }
            // One order for every bar (docs/design/panel.md): All and the
            // kinds, the states, then set aside, a hairline between.
            return PanelState.todayGroups.map { group in
                group.map { show in
                    FilterChoice(title: show.title, symbol: show.symbol, on: state.todayShow == show,
                                 scale: show == .drafts ? Self.markScale : 1) { state.show(show) }
                }
            }
        case .tasks:
            let kinds: [(String, String, Set<PanelState.Filter>)] = [
                ("All", "square.grid.2x2", Set(PanelState.Filter.allCases)),
                ("Tasks", "checkmark.square", [.tasks]),
                ("Ideas", "lightbulb", [.ideas]),
            ]
            let snoozed = FilterChoice(title: "Snoozed", symbol: PanelState.snoozedSymbol, on: state.snoozedChoice) {
                state.showSnoozed()
            }
            let files: [(ShowFile, String)] = [(.plan, "list.bullet"), (.tests, "flask"), (.bugs, "ladybug")]
            return [
                kinds.map { title, symbol, set in
                    FilterChoice(title: title, symbol: symbol, on: state.fileChoice == nil && !state.snoozedChoice && state.filters == set) { state.show(set) }
                },
                files.map { file, symbol in
                    FilterChoice(title: file.title, symbol: symbol, on: state.fileChoice == file,
                                 enabled: state.hasFile(file)) { state.show(file) }
                },
                // Set aside, last (reverses tasks.md › Snooze dates, round 2).
                [snoozed],
            ]
        case .posts:
            let choices: [(String, String, PanelState.PostsShow)] = [
                ("All", "square.grid.2x2", .both), ("Docs", "doc", .docs), ("Drafts", "circle", .drafts),
                ("Live", "circle.bottomhalf.filled", .live), ("Published", "circle.fill", .published),
            ]
            let all = choices.map { title, symbol, show in
                // Icons, named on hover (question 48), and while on.
                FilterChoice(title: title, symbol: symbol, on: state.postsShow == show,
                             scale: show == .both || show == .docs ? 1 : Self.markScale) { state.show(show) }
            }
            // All and the kind, then the states.
            return [Array(all.prefix(2)), Array(all.dropFirst(2))]
        case .clipboard:
            // A switch, so a new case can't be left without its icon.
            func symbol(_ show: PanelState.ClipShow) -> String {
                switch show {
                case .all: "square.grid.2x2"
                case .qa: "questionmark.bubble"
                case .links: "link"
                case .saved: "bookmark"
                }
            }
            let choice = { (show: PanelState.ClipShow) in
                FilterChoice(title: show.title, symbol: symbol(show), on: state.clipShow == show) { state.show(show) }
            }
            // All and the kinds, then what's set aside.
            return [[.all, .qa, .links].map(choice), [choice(.saved)]]
        }
    }
}

/// A filter bar button, 24×28 with a 15 pt glyph as the tabs: Text when it's
/// on or hovered, on Surface when on, Dim otherwise, Faint when disabled.
private struct BarButton: View {
    let symbol: String
    let title: String
    let named: Bool
    let on: Bool
    var enabled = true
    var scale: CGFloat = 1
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 15 * scale, weight: scale < 1 ? FilterBar.markWeight : .medium))
                    .frame(minWidth: 15)
                    // Flattened: unflattened, a snapshot (help and teaser
                    // shots) drew some symbols white in light mode.
                    .drawingGroup()
                if named {
                    Text(title)
                        .font(Typeface.control())
                        .lineLimit(1)
                }
            }
            .foregroundStyle(!enabled ? Palette.faint : on || hovering ? Palette.text : Palette.dim)
            .padding(.horizontal, named ? 6 : 0)
            .frame(minWidth: 24, minHeight: 28)
            .background {
                if on {
                    RoundedRectangle(cornerRadius: 7).fill(Palette.surface)
                        .shadow(color: .black.opacity(0.1), radius: 1, y: 1)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onHover { hovering = $0 }
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Search, scoped to the tab, open over the filter bar's choices. Esc, a
/// second ⌘F or the ⓧ folds it back. It hands the keyboard to the list
/// and takes it back as `PanelState.searchFocused` says.
private struct SearchField: View {
    let state: PanelState
    let prompt: String
    /// The bar's only control, on a tab with no choices: shown at rest,
    /// and its ⓧ hides the bar.
    var alone = false
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var state = state
        HStack(spacing: 5) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Palette.faint)
                .frame(width: 24)
            TextField(prompt, text: $state.typed, prompt: Text(prompt).foregroundStyle(Palette.faint))
                .textFieldStyle(.plain)
                .font(Typeface.body())
                .foregroundStyle(Palette.text)
                .focused($focused)
                .onExitCommand { state.endSearch() }
            // The system's clear button, as a standard search field ends;
            // alone, the bar's ⓧ, smaller and fainter.
            // With nothing typed and a choice on, it goes back to All too.
            Button {
                if alone { state.hideBar() } else {
                    let typed = !state.query.isEmpty || !state.typed.isEmpty
                    state.endSearch()
                    if !typed { state.showAll() }
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: alone ? 12 : 13))
                    .foregroundStyle(Palette.faint)
                    .frame(width: 24, height: 24)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help(alone ? "Hide the filter bar (⌘F shows it)" : "Clear and close search")
            .accessibilityLabel(alone ? "Hide the filter bar" : "Clear and close search")
        }
        .padding(.trailing, 2)
        .frame(minHeight: 28)
        .background(Palette.surface, in: .rect(cornerRadius: 7))
        .overlay {
            RoundedRectangle(cornerRadius: 7)
                .stroke(Palette.sage.opacity(focused ? 0.55 : 0), lineWidth: 2)
        }
        .onAppear { focused = state.searchFocused }
        .onChange(of: state.searchFocused) { _, now in focused = now }
        .onChange(of: focused) { _, now in
            // A click in the field at rest starts search.
            if now, !state.searching { _ = state.startSearch() }
            state.searchFocused = now
        }
    }
}

/// The ▾ on a menu: one drawn chevron, the same everywhere (docs/design/README.md,
/// affordances).
struct Chevron: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = min(rect.width, rect.height) / 12
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 2.5 * unit, y: rect.minY + 4.5 * unit))
        path.addLine(to: CGPoint(x: rect.minX + 6 * unit, y: rect.minY + 8 * unit))
        path.addLine(to: CGPoint(x: rect.minX + 9.5 * unit, y: rect.minY + 4.5 * unit))
        return path
    }
}

/// A menu item that runs a closure, for menus built in SwiftUI views.
final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, keyEquivalent: String = "", handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: keyEquivalent)
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func run() { handler() }
}


private extension NSImage {
    /// The same image moved sideways within its own bounds.
    func nudged(by dx: CGFloat) -> NSImage {
        NSImage(size: size, flipped: false) { [self] rect in
            draw(in: rect.offsetBy(dx: dx, dy: 0))
            return true
        }
    }
}

#if DEBUG
/// `--snapshot <png> --scope-menu`: the title's picker, as it opens under
/// it, drawn on its own; the popover's chrome is approximated.
@MainActor
func scopeMenuImage(state: PanelState) -> NSBitmapImageRep? {
    var image: NSBitmapImageRep?
    let dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    NSApp.effectiveAppearance.performAsCurrentDrawingAppearance {
        let renderer = ImageRenderer(content: ProjectPicker(state: state, still: true)
            .clipShape(.rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.primary.opacity(0.15), lineWidth: 0.5))
            .padding(1)
            .environment(\.colorScheme, dark ? .dark : .light))
        renderer.scale = NSScreen.main?.backingScaleFactor ?? 2
        image = renderer.cgImage.map { NSBitmapImageRep(cgImage: $0) }
    }
    return image
}
#endif

/// `--snapshot-part <part>`: a part of the panel drawn on its own, for the
/// help pages' screenshots. Each piece of a part records where it is as
/// it's laid out, as `part#piece`; the part is all its pieces together.
@MainActor
enum SnapshotPart {
    /// Where each piece is, in the panel's content, top-left origin.
    static var frames: [String: CGRect] = [:]
    /// The parts there are: `focus` (the focus card, offer or ask, with
    /// the progress line), `quiet` (the All projects board's Quiet line).
    static let names = ["focus", "quiet"]
    /// Around the part, in the panel's own background.
    static let margin: CGFloat = 12

    static func frame(_ part: String) -> CGRect? {
        frames.filter { $0.key.hasPrefix(part + "#") }.values.reduce(nil) { $0?.union($1) ?? $1 }
    }

    /// `rep` cut to the panel's width and the part's height, plus the margin.
    static func crop(_ rep: NSBitmapImageRep, to part: CGRect, in bounds: CGRect) -> NSBitmapImageRep? {
        let scale = CGFloat(rep.pixelsHigh) / bounds.height
        let top = max(part.minY - margin, 0)
        let bottom = min(part.maxY + margin, bounds.height)
        let rect = CGRect(x: 0, y: top * scale, width: CGFloat(rep.pixelsWide), height: (bottom - top) * scale).integral
        return rep.cgImage?.cropping(to: rect).map(NSBitmapImageRep.init(cgImage:))
    }
}

extension View {
    /// Records this view's frame as a piece of `part` (`focus#card`), for
    /// `--snapshot-part`; nothing in a Release build.
    @ViewBuilder func snapshotPart(_ piece: String) -> some View {
        #if DEBUG
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { SnapshotPart.frames[piece] = $0 }
            .onDisappear { SnapshotPart.frames[piece] = nil }
        #else
        self
        #endif
    }
}
