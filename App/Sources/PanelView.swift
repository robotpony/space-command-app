import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// What the panel is showing: the tab, each tab's scope, and search. UI state,
/// so it lives app-side (docs/architecture.md, hybrid state). The tab and the
/// scopes are kept across launches.
@MainActor @Observable
final class PanelState {
    /// Three tabs: Ideas are a filter in Tasks, and projects are its
    /// scopes (docs/design/panel.md, Three tabs).
    enum Tab: String, CaseIterable {
        case tasks, posts, clipboard

        var title: String {
            switch self {
            case .tasks: "Tasks"
            case .posts: "Posts"
            case .clipboard: "Clipboard"
            }
        }

        var symbol: String {
            switch self {
            case .tasks: "checkmark.square"
            case .posts: "doc.text"
            case .clipboard: "clipboard"
            }
        }

        /// The scope menu's fixed options; the first two get ⌥⌘1 and ⌥⌘2. Each
        /// project or site follows them; in Clipboard, each project.
        var scopes: [String] {
            switch self {
            case .tasks: [PanelState.today, PanelState.allTasks, PanelState.allProjects]
            case .posts: [PanelState.allSites]
            case .clipboard: [PanelState.allCopies]
            }
        }

        var searchPrompt: String {
            switch self {
            case .tasks: "Search tasks, tags, files"
            case .posts: "Search posts"
            case .clipboard: "Search copies"
            }
        }
    }

    nonisolated static let today = "Today"
    nonisolated static let allTasks = "All tasks"
    /// The momentum board.
    nonisolated static let allProjects = "All projects"
    nonisolated static let allSites = "All sites"
    /// Every copy, whichever project it was made in.
    nonisolated static let allCopies = "All copies"

    /// The Tasks scope menu's filters: what kinds of item the lists show.
    /// Both on by default, and never both off.
    enum Filter: String, CaseIterable {
        case tasks, ideas

        var title: String { self == .tasks ? "Tasks" : "Ideas" }
    }

    /// What the Posts tab lists, from the filter bar: every post, drafts
    /// not yet built, live drafts (built in `public/`), or published posts.
    /// The three never overlap.
    enum PostsShow: String, CaseIterable {
        case both, drafts, live, published

        /// In the title, past the scope ("All sites · Live").
        var title: String {
            switch self {
            case .both: "All"
            case .drafts: "Drafts"
            case .live: "Live"
            case .published: "Published"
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
            carryScope(from: oldValue)
            UserDefaults.app.set(tab.rawValue, forKey: Self.tabKey)
            endSearch()
            leaveView()
        }
    }
    /// Options after the fixed ones, per tab: each project or site.
    /// Read when the menu opens.
    @ObservationIgnored var moreScopes: (Tab) -> [String] = { _ in [] }
    /// A scope's image in the menu: a project's health dot.
    @ObservationIgnored var scopeImage: (String) -> NSImage? = { _ in nil }
    /// How deep each scope sits in the menu, by name: a nested project under
    /// its parent. Worked out once per menu.
    @ObservationIgnored var scopeDepths: () -> [String: Int] = { [:] }
    /// Quiet Mode's scopes on a tab, by name: projects (or sites) past the
    /// stale threshold, folded into "Quiet (N) ▸". Empty with it off.
    @ObservationIgnored var quietScopes: (Tab) -> Set<String> = { _ in [] }
    /// The project or site a scope stands for, by its folder; nil for an
    /// All scope.
    @ObservationIgnored var placeOf: (Tab, String) -> RootPath? = { _, _ in nil }
    /// A tab's scope for a folder: its project, or its site; nil when the
    /// tab has none there.
    @ObservationIgnored var scopeAt: (Tab, RootPath) -> String? = { _, _ in nil }
    /// The right-click menu on a scope's name: a project's Open and Project
    /// Info, or a site's Open and Hide Posts.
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
    /// Each tab's scope by name, as picked.
    private var scopes: [Tab: String] {
        didSet {
            let saved = Dictionary(uniqueKeysWithValues: scopes.map { ($0.key.rawValue, $0.value) })
            UserDefaults.app.set(saved, forKey: Self.scopesKey)
        }
    }
    /// The filter bar under the header: shown on a new install, and kept
    /// as last left. ⌘F shows it, Esc or its ⓧ hides it.
    private(set) var barShown: Bool {
        didSet { UserDefaults.app.set(barShown, forKey: Self.barShownKey) }
    }
    private(set) var searching = false
    var query = ""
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
    /// Opens Settings at a tab: Preview Settings… opens Hugo Sites.
    @ObservationIgnored var showSettingsTab: (SettingsTab) -> Void = { _ in }
    /// Opens Settings › Hugo Sites at a site: its details' Site settings….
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
    private static let scopesKey = "panel.scopes"
    private static let filtersKey = "panel.filters"
    private static let postsShowKey = "panel.postsShow"
    private static let fileChoiceKey = "panel.fileChoice"
    private static let clipShowKey = "panel.clipShow"
    private static let barShownKey = "panel.barShown"
    /// What's kept across launches, for the panel's reset.
    static let keys = [tabKey, scopesKey, filtersKey, postsShowKey, fileChoiceKey, clipShowKey, barShownKey]

    init() {
        let defaults = UserDefaults.app
        tab = defaults.string(forKey: Self.tabKey).flatMap(Tab.init(rawValue:)) ?? .tasks
        let saved = defaults.dictionary(forKey: Self.scopesKey) as? [String: String] ?? [:]
        scopes = Dictionary(uniqueKeysWithValues: saved.compactMap { key, value in Tab(rawValue: key).map { ($0, value) } })
        let kept = Set((defaults.stringArray(forKey: Self.filtersKey) ?? []).compactMap(Filter.init(rawValue:)))
        filters = kept.isEmpty ? Set(Filter.allCases) : kept
        fileChoice = defaults.string(forKey: Self.fileChoiceKey).flatMap(ShowFile.init(rawValue:))
        postsShow = defaults.string(forKey: Self.postsShowKey).flatMap(PostsShow.init(rawValue:)) ?? .both
        clipShow = defaults.string(forKey: Self.clipShowKey).flatMap(ClipShow.init(rawValue:)) ?? .all
        barShown = defaults.object(forKey: Self.barShownKey) as? Bool ?? true
    }

    /// Reset Panel State…: the first tab, each at its first scope, with
    /// both filters on.
    func reset() {
        tab = .tasks
        scopes = [:]
        lastList = Self.today
        filters = Set(Filter.allCases)
        fileChoice = nil
        placeProject = nil
        postsShow = .both
        clipShow = .all
        barShown = true
    }

    /// A file choice shows tasks and ideas alike.
    var showsTasks: Bool { fileChoice != nil || filters.contains(.tasks) }
    var showsIdeas: Bool { fileChoice != nil || filters.contains(.ideas) }

    /// The filter bar's choice: both kinds, or one.
    func show(_ kinds: Set<Filter>) {
        guard !kinds.isEmpty, kinds != filters || fileChoice != nil else { return }
        filters = kinds
        fileChoice = nil
        leaveView()
    }

    /// The filter bar's file choice.
    func show(_ file: ShowFile) {
        guard file != fileChoice else { return }
        fileChoice = file
        leaveView()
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

    /// A tab's places, which a click on the open tab steps through
    /// (docs/design/panel.md, Tab places and a visible Show). Tasks: Today,
    /// All tasks, All projects, then the project you came from, if any.
    /// Posts and Clipboard: All, then each top-level site or project, in
    /// the menu's order (quiet ones last, as the menu folds them).
    func places(of tab: Tab) -> [String] {
        switch tab {
        case .tasks:
            return tab.scopes + (placeProject.map { [$0] } ?? [])
        case .posts, .clipboard:
            let depths = scopeDepths()
            let top = moreScopes(tab).filter { (depths[$0] ?? 0) == 0 }
            let quiet = quietScopes(tab)
            return tab.scopes + top.filter { !quiet.contains($0) } + top.filter { quiet.contains($0) }
        }
    }

    /// Where a click on the open tab goes next; nil when there's nowhere
    /// to step to. A scope off the list (a nested project, a post's detail)
    /// steps to the list's first place.
    func nextPlace(of tab: Tab) -> String? {
        let places = places(of: tab)
        let here = scope(of: tab)
        guard let at = places.firstIndex(of: here) else { return places.first { $0 != here } }
        guard places.count > 1 else { return nil }
        return places[(at + 1) % places.count]
    }

    /// A click on the open tab: its next place, as a menu pick of it.
    func stepPlace() {
        guard let next = nextPlace(of: tab) else { return }
        setScope(next)
    }

    /// The Tasks project you were last in, the last of Tasks' places.
    @ObservationIgnored private var placeProject: String?

    /// The header's title: the scope, and the filter that's on when the
    /// other is off ("Today · Ideas"), or the file choice ("Today · Plan").
    var title: String {
        // A post's title doesn't fit the header: "w42 Post" (question 41).
        if tab == .posts, let site = detailSite(scope) { return "\(site) Post" }
        if tab == .posts, postsShow != .both { return "\(scope) · \(postsShow.title)" }
        if tab == .clipboard, clipShow != .all { return "\(scope) · \(clipShow.title)" }
        // The board has no Show.
        if tab == .tasks, scope == Self.allProjects { return scope }
        if tab == .tasks, let fileChoice { return "\(scope) · \(fileChoice.title)" }
        guard tab == .tasks, filters.count == 1, let only = filters.first else { return scope }
        return "\(scope) · \(only.title)"
    }

    /// The board has its own search, for a project or a folder.
    var searchPrompt: String {
        tab == .tasks && scope == Self.allProjects ? "Search projects and folders" : tab.searchPrompt
    }

    /// The scope menu: the fixed options, then the tab's own.
    func scopeOptions(for tab: Tab) -> [String] {
        tab.scopes + moreScopes(tab)
    }

    var scope: String { scope(of: tab) }

    /// A saved scope that's gone (a project removed or renamed) falls back
    /// to the tab's first option, and comes back if it does.
    func scope(of tab: Tab) -> String {
        let options = scopeOptions(for: tab)
        if let saved = scopes[tab], options.contains(saved) { return saved }
        return options.first ?? tab.title
    }

    /// The list a project scope's ‹ goes back to: the last of Today and
    /// All tasks left, Today until then.
    private(set) var lastList = PanelState.today

    /// Where a post's detail goes back to, by the Posts scope; nil outside it.
    @ObservationIgnored var postsBack: (String) -> String? = { _ in nil }
    /// The site of the post whose detail is the Posts scope; nil outside it.
    @ObservationIgnored var detailSite: (String) -> String? = { _ in nil }

    /// Where the header's ‹ leads, in a Tasks project scope or a post's
    /// detail; nil elsewhere.
    var backScope: String? {
        switch tab {
        case .tasks: !tab.scopes.contains(scope) ? lastList : nil
        case .posts: postsBack(scope)
        case .clipboard: nil
        }
    }

    func goBack() {
        if let backScope { setScope(backScope) }
    }

    /// The scope follows you between tabs: there's one current place
    /// (BUGS.md, question 55). A project goes to that project on the new
    /// tab (its site on Posts); an All scope, or a project the tab has no
    /// match for, goes to the tab's All, keeping the one of its fixed
    /// options it last had (Today or All tasks on Tasks).
    private func carryScope(from old: Tab) {
        let target: String
        if let place = placeOf(old, scope(of: old)), let there = scopeAt(tab, place) {
            target = there
        } else if let saved = scopes[tab], tab.scopes.contains(saved) {
            target = saved
        } else {
            target = tab.scopes[0]
        }
        if scopes[tab] != target {
            if tab == .tasks, !tab.scopes.contains(target) { placeProject = target }
            scopes[tab] = target
        }
    }

    func setScope(_ scope: String) {
        if tab == .tasks, !tab.scopes.contains(scope) { placeProject = scope }
        guard scopes[tab] != scope else { return }
        if tab == .tasks, [Self.today, Self.allTasks].contains(self.scope) { lastList = self.scope }
        withAnimation(.easeOut(duration: 0.15)) { scopes[tab] = scope }
        leaveView()
    }

    /// ⌥⌘1 and ⌥⌘2. False when this tab has no such option.
    func pickScope(_ index: Int) -> Bool {
        guard tab.scopes.indices.contains(index) else { return false }
        setScope(tab.scopes[index])
        return true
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

    /// The bar's ⓧ, a third ⌘F, or Esc once search is away: the bar goes,
    /// search with it. False when it was already hidden.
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
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        // ⌥⌘1 and ⌥⌘2: the scope menu's first two options.
        if flags == [.command, .option] {
            switch event.charactersIgnoringModifiers {
            case "1": return pickScope(0)
            case "2": return pickScope(1)
            default: return false
            }
        }
        guard flags == .command else { return false }
        switch event.charactersIgnoringModifiers {
        // ⌘F shows the filter bar, then opens search in it, then hides it;
        // from the list, it hands the keyboard back to search.
        case "f":
            if !barShown { showBar(); return true }
            return !searching ? startSearch() : searchFocused ? hideBar() : returnToSearchField()
        // ⌘1–⌘3: the tabs, in the View menu's order.
        case "1", "2", "3":
            tab = Tab.allCases[Int(event.charactersIgnoringModifiers ?? "")! - 1]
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
    /// The system's Reduce Motion, or Show fewer animations.
    private var reduceMotion: Bool { systemReduceMotion || Preferences.shared.fewerAnimations }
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
                    .transition(.opacity)
            }
            // The list runs down to the panel's bottom edge, so a cut-off
            // row fades out there; its scroll view keeps a margin at the end.
            // A new scope crossfades the list, about 0.15 s; a new tab is
            // instant, since only `setScope` animates (docs/design/motion.md).
            ZStack(alignment: .topLeading) {
                Group {
                    if state.tab == .tasks {
                        TasksView(state: state, tasks: tasks, clipboard: clipboard)
                    } else if state.tab == .posts {
                        PostsView(state: state, posts: posts, tasks: tasks)
                    } else {
                        ClipboardView(state: state, clipboard: clipboard, tasks: tasks)
                    }
                }
                .id("\(state.tab)|\(state.scope(of: state.tab))")
                .transition(.opacity)
                .environment(\.posts, posts)
                .environment(\.panelState, state)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            // What search found is marked wherever it shows.
            .environment(\.search, SearchQuery(state.query))
        }
        .animation(.snappy(duration: 0.2), value: state.searching)
        .animation(.snappy(duration: 0.2), value: state.barShown)
        .padding(EdgeInsets(top: 14, leading: 12, bottom: 0, trailing: 12))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(\.panelHeight, height)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        // Solid charcoal, not Liquid Glass: an anchor, not a toy.
        .background(Palette.base)
        // The teaser's stripe, thin, docked or floating (question 61, C).
        .overlay(alignment: .top) { AboutStripe(height: Self.stripe, block: 12).allowsHitTesting(false) }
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
            // With Window buttons on, the lights lead and the badge goes;
            // About is in the ⋮ menu (docs/design/panel.md, Stoplights).
            let lights = Preferences.shared.windowButtons
            if lights {
                WindowButtons(floating: state.floating, docks: state.docks, hide: { state.hide() },
                              floatOrDock: { state.floatOrDock($0) })
            } else {
                MarkButton(action: { state.showAbout() })
            }
            if let back = state.backScope {
                // 4 pt from the lights and from the title.
                BackButton(to: back) { state.goBack() }
                    .padding(.leading, lights ? -4 : 0)
                    .padding(.trailing, lights ? -4 : -6)
            }
            // The title takes the room it needs before the empty space does.
            ScopeTitle(state: state)
                .layoutPriority(1)
            Color.clear
                .frame(minWidth: 8, maxWidth: .infinity, maxHeight: 28)
                .overlay(HeaderSpace())
            TabBar(state: state, clipboardDot: clipboardDot)
        }
        // The ⋮'s box overhangs the content edge, so its dots sit where the
        // panel's corner curve starts (18pt in, its radius).
        .padding(.leading, 4)
        .padding(.trailing, -6)
        .background(Palette.base)
    }
}

/// The title names the scope. Clicking it opens the scope menu, except on
/// Clipboard, which has none.
private struct ScopeTitle: View {
    let state: PanelState
    @State private var hovering = false

    var body: some View {
        let options = state.scopeOptions(for: state.tab)
        let label = HStack(spacing: 4) {
            Group {
                // A long site name is cut, keeping "Post".
                if state.tab == .posts, let site = state.detailSite(state.scope) {
                    HStack(spacing: 0) {
                        Text(site).lineLimit(1)
                        Text("\u{00A0}Post").fixedSize()
                    }
                } else {
                    Text(state.title).lineLimit(1)
                }
            }
            .font(Typeface.title())
            .foregroundStyle(Palette.text)
            if !options.isEmpty {
                Chevron()
                    .stroke(Palette.dim, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    .frame(width: 12, height: 12)
            }
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 24)

        if options.isEmpty {
            label
        } else {
            label
                .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 6))
                .padding(.horizontal, -4)
                .overlay(ClickTarget(opensMenu: true, onHover: { hovering = $0 },
                                     contextMenu: { [state] in state.scopeMenu(state.scope) }) {
                    showMenu(options, from: $0)
                })
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Scope: \(state.title)")
                .accessibilityAddTraits(.isButton)
        }
    }

    /// A native menu under the title, with a check by the current scope and
    /// ⌥⌘1 and ⌥⌘2 shown against the first two options. Each option has an
    /// image, to tell places from filters: a sun for Today, a list for All
    /// tasks, a folder for All projects, and a project's health dot. A
    /// nested project is indented under its parent. The fixed options, a
    /// separator, then the projects (or sites), with Quiet last; Show is
    /// the bar's (docs/design/README.md, Menu order).
    private func showMenu(_ options: [String], from view: NSView) {
        Self.menu(options, state: state).popUp(below: view)
    }

    /// A faint ring the size of a health dot.
    static let noHealth = NSImage(size: NSSize(width: 12, height: 12), flipped: false) { rect in
        NSColor(Palette.faint).setStroke()
        let ring = NSBezierPath(ovalIn: rect.insetBy(dx: 3, dy: 3))
        ring.lineWidth = 1
        ring.stroke()
        return true
    }

    static func menu(_ options: [String], state: PanelState) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let depths = state.scopeDepths()
        // Quiet Mode folds quiet projects into a submenu that closes the
        // list; the scope in view stays out, as do the fixed options.
        let quiet = state.quietScopes(state.tab).subtracting(state.tab.scopes + [state.scope])
        let quietMenu = NSMenu(title: "Quiet")
        quietMenu.autoenablesItems = false
        // The fixed options, then a separator, then the projects (or sites).
        let fixed = Set(state.tab.scopes)
        var separated = false
        for (index, option) in options.enumerated() {
            if !separated, !fixed.contains(option), !quiet.contains(option) {
                separated = true
                menu.addItem(.separator())
            }
            let item = ClosureMenuItem(title: option, keyEquivalent: index < 2 ? "\(index + 1)" : "") { [state] in
                state.setScope(option)
            }
            item.keyEquivalentModifierMask = [.command, .option]
            item.state = option == state.scope ? .on : .off
            // A project or site with no health (someone else's repo, a site
            // that isn't a project) gets a faint ring, so its row lines up.
            item.image = Self.symbol(for: option) ?? state.scopeImage(option) ?? Self.noHealth
            // A nested row starts where its parent's title does: two of
            // AppKit's levels (10 pt each), with its dot nudged to its left edge.
            let depth = depths[option] ?? 0
            item.indentationLevel = min(depth * 2, 15)
            if depth > 0, let image = item.image, !image.isTemplate { item.image = image.nudged(by: -2.5) }
            (quiet.contains(option) ? quietMenu : menu).addItem(item)
        }
        if !quietMenu.items.isEmpty {
            if !separated { menu.addItem(.separator()) }
            let item = NSMenuItem(title: "Quiet (\(quietMenu.items.count))", action: nil, keyEquivalent: "")
            item.submenu = quietMenu
            menu.addItem(item)
        }
        return menu
    }

    private static func symbol(for option: String) -> NSImage? {
        let name: String? = switch option {
        case PanelState.today: "sun.max"
        case PanelState.allTasks: "list.bullet"
        case PanelState.allProjects: "folder"
        case PanelState.allSites: "doc.on.doc"
        case PanelState.allCopies: "clipboard"
        default: nil
        }
        return name.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
    }
}

/// The file views, Clipboard, then the ⋮, evenly spaced: the header's
/// width goes to the title.
private struct TabBar: View {
    let state: PanelState
    var clipboardDot = false

    var body: some View {
        HStack(spacing: 2) {
            ForEach([PanelState.Tab.tasks, .posts], id: \.self) { tab in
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

        #if DEBUG
        override func draw(_ dirtyRect: NSRect) {
            guard WindowButtons.drawnActive else { return }
            close.isHidden = true
            zoom.isHidden = true
            func colour(_ rgb: Int) -> NSColor {
                NSColor(srgbRed: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
            }
            for (button, fill, edge) in [(close, 0xFF5F57, 0xE0443E), (zoom, 0x28C840, 0x1AAB29)] {
                let side = min(button.frame.width, button.frame.height) - 1
                let dot = NSRect(x: button.frame.midX - side / 2, y: button.frame.midY - side / 2, width: side, height: side)
                let path = NSBezierPath(ovalIn: dot.insetBy(dx: 0.25, dy: 0.25))
                colour(fill).setFill()
                path.fill()
                colour(edge).setStroke()
                path.lineWidth = 0.5
                path.stroke()
            }
        }
        #endif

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
        }

        @objc private func keyChanged() {
            close.needsDisplay = true
            zoom.needsDisplay = true
        }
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

struct MarkButton: View {
    let action: () -> Void

    var body: some View {
        AppMarkImage()
            .frame(width: 24, height: 24)
            .overlay(ClickTarget(toolTip: "About Space Command") { _ in action() })
            .accessibilityElement()
            .accessibilityLabel("About Space Command")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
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

    var body: some View {
        VStack(spacing: 2.5) {
            ForEach(0..<3, id: \.self) { _ in
                Circle().frame(width: 3, height: 3)
            }
        }
        .foregroundStyle(Palette.dim)
        // The affordance floor: a 24pt-wide hit area, the tabs' height.
        .frame(width: 24, height: 28)
        .overlay(ClickTarget(toolTip: "Hide Panel, Settings…, About, Help, Quit", opensMenu: true) { menu().popUp(below: $0, trailing: true) })
        .accessibilityElement()
        .accessibilityLabel("Space Command menu")
        .accessibilityAddTraits(.isButton)
    }
}

/// The header's empty space: a drag moves the panel, as the window
/// background does elsewhere. A double-click no longer hides it (0.85.0).
private struct HeaderSpace: NSViewRepresentable {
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
        view.toolTip = toolTip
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
            // Clicking the open tab steps through its places; coming
            // from another tab only switches.
            if selected { state.stepPlace() }
            else { state.tab = tab }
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
              : selected ? state.nextPlace(of: tab).map { "Next: \($0)" } ?? tab.title : tab.title)
        .accessibilityLabel(dot ? "\(tab.title), questions to answer" : tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// One choice in the filter bar: an icon, named when `named`.
private struct FilterChoice: Identifiable {
    var id: String { title }
    let title: String
    let symbol: String
    let on: Bool
    var enabled = true
    /// The kinds are always named; a file choice only while it's on.
    var named = true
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
        Group {
            if state.searching {
                SearchField(state: state, prompt: state.searchPrompt)
            } else {
                let groups = Self.groups(state)
                HStack(spacing: 2) {
                    BarButton(symbol: "magnifyingglass", title: "Search", named: false, on: false) { _ = state.startSearch() }
                        .help("Search (⌘F)")
                    if !groups.isEmpty {
                        // The file choices' names give way first, then the kinds'.
                        ViewThatFits(in: .horizontal) {
                            row(groups, kindsNamed: true)
                            row(groups, kindsNamed: false)
                        }
                    }
                    Spacer(minLength: 0)
                    // Hides the bar: smaller and fainter than search's ⓧ.
                    Button { state.hideBar() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(Palette.faint)
                            .frame(width: 24, height: 24)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help("Hide the filter bar (⌘F shows it)")
                    .accessibilityLabel("Hide the filter bar")
                }
            }
        }
        .padding(2)
        .background(Palette.overlay, in: .rect(cornerRadius: 9))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Filter bar")
    }

    private func row(_ groups: [[FilterChoice]], kindsNamed: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                Rule()
                ForEach(group) { choice in
                    BarButton(symbol: choice.symbol, title: choice.title,
                              named: choice.on || (choice.named && kindsNamed), on: choice.on, enabled: choice.enabled,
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

    /// The tab's choices, in groups; none on the board, which has no Show.
    static func groups(_ state: PanelState) -> [[FilterChoice]] {
        switch state.tab {
        case .tasks:
            guard state.scope != PanelState.allProjects else { return [] }
            let kinds: [(String, String, Set<PanelState.Filter>)] = [
                ("All", "square.grid.2x2", Set(PanelState.Filter.allCases)),
                ("Tasks", "checkmark.square", [.tasks]),
                ("Ideas", "lightbulb", [.ideas]),
            ]
            let files: [(ShowFile, String)] = [(.plan, "list.bullet"), (.tests, "flask"), (.bugs, "ladybug")]
            return [
                kinds.map { title, symbol, set in
                    FilterChoice(title: title, symbol: symbol, on: state.fileChoice == nil && state.filters == set) { state.show(set) }
                },
                files.map { file, symbol in
                    FilterChoice(title: file.title, symbol: symbol, on: state.fileChoice == file, enabled: state.hasFile(file),
                               named: false) { state.show(file) }
                },
            ]
        case .posts:
            let choices: [(String, String, PanelState.PostsShow)] = [
                ("All", "square.grid.2x2", .both), ("Drafts", "circle", .drafts),
                ("Live", "circle.bottomhalf.filled", .live), ("Published", "circle.fill", .published),
            ]
            return [choices.map { title, symbol, show in
                FilterChoice(title: title, symbol: symbol, on: state.postsShow == show,
                             scale: show == .both ? 1 : Self.markScale) { state.show(show) }
            }]
        case .clipboard:
            let symbols: [PanelState.ClipShow: String] = [.all: "square.grid.2x2", .qa: "questionmark.bubble",
                                                          .links: "link", .saved: "bookmark"]
            return [PanelState.ClipShow.allCases.map { show in
                FilterChoice(title: show.title, symbol: symbols[show]!, on: state.clipShow == show) { state.show(show) }
            }]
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
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var state = state
        HStack(spacing: 5) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Palette.faint)
                .frame(width: 24)
            TextField(prompt, text: $state.query, prompt: Text(prompt).foregroundStyle(Palette.faint))
                .textFieldStyle(.plain)
                .font(Typeface.body())
                .foregroundStyle(Palette.text)
                .focused($focused)
                .onExitCommand { state.endSearch() }
            // The system's clear button, as a standard search field ends.
            Button { state.endSearch() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.faint)
                    .frame(width: 24, height: 24)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Clear and close search")
            .accessibilityLabel("Clear and close search")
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
        .onChange(of: focused) { _, now in state.searchFocused = now }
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
/// `--snapshot <png> --scope-menu`: the open tab's scope menu, drawn from the
/// same NSMenu the title pops up (its items, indents, checks, images and
/// shortcuts), since a real menu can't be drawn off screen. The system's
/// chrome is approximated.
@MainActor
func scopeMenuImage(state: PanelState) -> NSBitmapImageRep? {
    let menu = ScopeTitle.menu(state.scopeOptions(for: state.tab), state: state)
    var image: NSBitmapImageRep?
    let dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    NSApp.effectiveAppearance.performAsCurrentDrawingAppearance {
        let renderer = ImageRenderer(content: MenuDrawing(items: menu.items, dark: dark)
        .environment(\.colorScheme, dark ? .dark : .light))
        renderer.scale = NSScreen.main?.backingScaleFactor ?? 2
        image = renderer.cgImage.map { NSBitmapImageRep(cgImage: $0) }
    }
    return image
}

private struct MenuDrawing: View {
    let items: [NSMenuItem]
    let dark: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                if item.isSeparatorItem {
                    Rectangle().fill(.primary.opacity(0.12)).frame(height: 1)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                } else {
                    row(item)
                }
            }
        }
        .padding(5)
        .frame(minWidth: 220)
        .fixedSize()
        .background(Color(white: dark ? 0.17 : 0.98), in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.primary.opacity(0.15), lineWidth: 0.5))
        .padding(1)
    }

    private func row(_ item: NSMenuItem) -> some View {
        return HStack(spacing: 6) {
            Image(systemName: "checkmark").font(.system(size: 11, weight: .semibold))
                .opacity(item.state == .on ? 1 : 0)
                .frame(width: 12)
            Spacer().frame(width: CGFloat(item.indentationLevel) * 10)
            // NSMenu keeps titles in one column once any item has an image.
            if let image = item.image {
                Image(nsImage: image).renderingMode(image.isTemplate ? .template : .original)
                    .frame(width: 16, height: 16)
            } else if items.contains(where: { $0.image != nil }) {
                Spacer().frame(width: 16)
            }
            Text(item.title)
            Spacer(minLength: 24)
            if !item.keyEquivalent.isEmpty {
                Text(shortcut(item)).foregroundStyle(.secondary)
            }
            if item.submenu != nil {
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(item.isEnabled ? .primary : .tertiary)
        .padding(.horizontal, 8)
        .frame(height: 22)
    }

    private func shortcut(_ item: NSMenuItem) -> String {
        let mask = item.keyEquivalentModifierMask
        return (mask.contains(.control) ? "⌃" : "") + (mask.contains(.option) ? "⌥" : "")
            + (mask.contains(.shift) ? "⇧" : "") + (mask.contains(.command) ? "⌘" : "") + item.keyEquivalent.uppercased()
    }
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
