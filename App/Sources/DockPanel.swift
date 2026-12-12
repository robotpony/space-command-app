import AppKit
import OSLog
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The dockable panel: floating, non-activating (but see `appMode`), flush with the left or
/// right edge of a screen, at its full height unless its top or bottom was dragged. Dragging it toward the other
/// edge docks it there. It slides in from its edge (Reduce Motion: fades in
/// place) and takes keys without pulling the app in front of your work.
@MainActor
final class DockPanel: NSObject, NSWindowDelegate {
    enum Edge: String { case left, right }

    private static let width: CGFloat = 380
    private static let gap: CGFloat = 8
    private static let edgeKey = "panel.edge"
    private static let widthKey = "panel.width"
    /// Reopen where you left it: shown or hidden, floating or docked, and
    /// a floating panel's frame, kept as they change.
    private static let shownKey = "panel.wasShown"
    private static let floatingKey = "panel.wasFloating"
    private static let placeKey = "panel.floatingFrame"
    /// A docked height apart from full, kept until 0.153.2; cleared at launch.
    private static let oldHeightKeys = ["panel.dockedTop", "panel.dockedHeight"]
    /// The panel's state kept across launches: its side, the tab and
    /// scopes, the focus prompts, open cards and offers. Folders, editor
    /// settings, the index and when you last reviewed each project
    /// (`ProjectLooks`, your say, not the panel's) aren't part of it.
    static let stateKeys = [edgeKey, widthKey, shownKey, floatingKey, placeKey] + PanelState.keys + TasksController.keys
        + [ObsidianHint.key]
        + ClipboardController.keys + PostsController.stateKeys

    /// Clears the panel's state before it's built: `--reset-state`.
    static func forgetState() {
        for key in stateKeys { UserDefaults.app.removeObject(forKey: key) }
    }

    private let panel: Panel
    private let state = PanelState()
    private let tasks: TasksController
    private let focusFile = FocusFileWriter()
    private let posts: PostsController
    private let clipboard: ClipboardController
    /// What a squash took, for a minute that starts once the panel is up.
    private let notices = SquashNotices()
    private var edge: Edge {
        get { Edge(rawValue: UserDefaults.app.string(forKey: Self.edgeKey) ?? "") ?? .right }
        set {
            UserDefaults.app.set(newValue.rawValue, forKey: Self.edgeKey)
            state.dockedLeft = newValue == .left
        }
    }
    private var moving = false
    /// Let go away from both edges: it stays where it was dropped until
    /// it's next shown, which docks it again.
    private var floating = false {
        didSet {
            UserDefaults.app.set(floating, forKey: Self.floatingKey)
            state.floating = floating
            updateLevel()
            updateCorners()
        }
    }
    /// A drag in progress, watched until the button comes up.
    private var dragWatch: Timer?
    /// How close to an edge a drop has to be to dock there.
    private static let snapDistance: CGFloat = 20

    init(library: Library, opener: Opener) {
        tasks = TasksController(library: library, opener: opener)
        posts = PostsController(library: library, opener: opener, tasks: tasks)
        clipboard = ClipboardController(library: library)
        // The Clipboard tab's scopes: the projects. A site that isn't one
        // files its copies under the project it sits inside (question 68).
        clipboard.scopes = { [tasks] in
            guard let snapshot = tasks.library.snapshot else { return [] }
            return TaskList.scopes(in: snapshot).compactMap { entry in
                if case .project(let ref) = entry.scope { (entry.name, ref) } else { nil }
            }
        }
        clipboard.sites = { [tasks, posts] in
            let projects = Set(tasks.library.snapshot?.projects.map(\.ref) ?? [])
            return posts.scopeSites.filter { !projects.contains($0.ref) }.map { ($0.name, $0.ref) }
        }
        // The width you last dragged it to, never narrower than the default.
        let width = max(UserDefaults.app.double(forKey: Self.widthKey), Self.width)
        panel = Panel(contentRect: NSRect(x: 0, y: 0, width: width, height: 600),
                      styleMask: [.borderless, .resizable], backing: .buffered, defer: true)
        super.init()
        // A copy belongs to the project picked when it's noticed, or a
        // post's site in its detail. All gives none, and so does a closed
        // panel, where only a tag places a copy.
        clipboard.currentProject = { [weak self, state, posts, clipboard] in
            guard self?.isShown == true else { return nil }
            let place = state.tab == .posts && state.scope == posts.detailScope ? posts.detailPost?.site.ref : state.pick
            return place.flatMap(clipboard.filed)
        }
        // One focus rule: the panel takes the keyboard by making the app
        // active, in both modes (docs/design/panel.md, One focus rule).
        panel.activatesOnClick = true
        library.onAdded = { [weak self] added in self?.open(added) }
        // Keep copies while the panel is closed: from launch, and as the setting changes.
        clipboard.watchWhileClosed(panelOpen: false)
        Preferences.shared.onKeepCopiesClosedChange = { [weak self] in
            guard let self else { return }
            clipboard.watchWhileClosed(panelOpen: isShown)
        }
        // Keep panel in front: by default it floats while docked, since a
        // docked panel that's covered has failed, and let go it's covered
        // like any window you leave open. Never and Always are the user's.
        updateLevel()
        panel.hidesOnDeactivate = false
        // It follows you across your desktops, set once and left to macOS,
        // which keeps it off full-screen apps' Spaces by itself (T88).
        panel.collectionBehavior = Self.everyDesktop
        traceSpaceChanges()
        traceClicksElsewhere()
        watchDisplays()
        Self.oldHeightKeys.forEach(UserDefaults.app.removeObject(forKey:))
        // Resizing a docked panel floats it, so nothing else holds its height.
        panel.minSize = NSSize(width: 1, height: DockedFrame.minHeight)
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.keyHandler = { [weak self, state] event in
            (Self.isCopy(event) && self?.copyOpenTile() == true) || state.handleKey(event)
        }
        // Edit › Copy in app mode, when no text view takes it first.
        panel.copyHandler = { [weak self] in self?.copyOpenTile() ?? false }
        panel.cancelHandler = { [state, tasks] in state.returnToSearchField() || state.endSearch() || tasks.stopAdding() || tasks.cancelFocus() || tasks.cancelTickAll() || tasks.cancelPicking() || tasks.endPeek()
            || tasks.clearSelection() || tasks.closeCard() || state.closeFocusDetail() || state.hideBar() }
        panel.listKeyHandler = { [state, tasks, posts] event in
            // F on Posts: the post in detail becomes the focus, or stops being it.
            if state.tab == .posts {
                let detail = state.scope(of: .posts) == posts.detailScope ? posts.detailPost?.post.file : nil
                guard event.charactersIgnoringModifiers?.lowercased() == "f",
                      event.modifierFlags.intersection([.command, .option, .control]).isEmpty,
                      let file = detail else { return false }
                posts.toggleFocus(file)
                return true
            }
            // Projects isn't a list of items.
            guard state.showsList,
                  let key = TasksController.ListKey(event),
                  let list = tasks.list(in: state) else { return false }
            return tasks.press(key, in: list)
        }
        panel.searchDownHandler = { [state] in state.searchFocused && state.enterList() }
        state.enterList = { [state, tasks] in
            guard state.showsList,
                  let list = tasks.list(in: state) else { return false }
            state.leaveSearchField()
            if tasks.selection(in: list) == nil { _ = tasks.press(.down, in: list) }
            return true
        }
        state.pickerEntries = { [tasks] in tasks.pickerEntries() }
        state.todayProjects = { [state, tasks] in tasks.todayProjects(in: state) }
        state.scopeImage = { [tasks] name in tasks.healthImage(scope: name) }
        state.postsBack = { [posts] in posts.back(from: $0) }
        state.detailSite = { [posts] in $0 == posts.detailScope ? posts.detailPost?.site.name : nil }
        state.detailTitle = { [posts] in posts.detailScope }
        state.hasFile = { [state, tasks] file in
            guard let snapshot = tasks.library.snapshot else { return false }
            return TaskList.has(file, in: snapshot, scope: tasks.scope(named: state.tasksScope) ?? .today)
        }
        state.placeOf = { [tasks, posts, clipboard] kind, name in
            switch kind {
            case .tasks:
                guard case .project(let ref)? = tasks.scope(named: name) else { return nil }
                return ref
            case .clipboard: return clipboard.place(named: name)
            case .posts: return name == posts.detailScope ? posts.detailPost?.site.ref : posts.site(named: name)?.ref ?? posts.project(named: name)
            }
        }
        state.scopeAt = { [tasks, posts, clipboard] kind, ref in
            switch kind {
            case .tasks: return tasks.scopeName(.project(ref))
            case .clipboard: return clipboard.scopes().first { $0.place == ref }?.name
            case .posts: return posts.scopeName(of: ref)
            }
        }
        state.scopeMenu = { [state, tasks, posts] name in
            if state.tab == .posts, posts.site(named: name) != nil { return posts.siteMenu(scope: name, state: state) }
            return state.pickName.flatMap { tasks.projectMenu(scope: $0) }
        }
        tasks.closeDetail = { [state] in state.closeFocusDetail() }
        tasks.showPage = { [state] project in
            if !state.query.isEmpty { _ = state.endSearch() }
            state.tab = .today
            state.show(PanelState.TodayShow.all)
            state.pick(project)
        }
        tasks.showScope = { [state] scope in
            state.endSearch()
            state.tab = .tasks
            state.setScope(scope)
        }
        state.leaveView = { [tasks, posts] in
            tasks.leave()
            posts.leave()
        }
        state.hide = { [weak self] in self?.hide() }
        state.floatOrDock = { [weak self] option in self?.floatOrDock(fullHeight: option) }
        state.dockedLeft = edge == .left
        state.docks = Preferences.shared.dockToEdges
        // An undo refused for a row out of view: switch to the row's view,
        // then show it there. Switching clears refusals, so it goes first.
        let elsewhere: (RootPath, RefusalText) -> Void = { [state, tasks, posts] file, text in
            if let (scope, item) = tasks.rowForRefusal(in: file) {
                state.endSearch()
                state.tab = .tasks
                state.setScope(scope)
                tasks.show(text, on: item)
            } else if let site = posts.scopeForRefusal(in: file) {
                state.endSearch()
                state.tab = .posts
                state.setScope(site)
                posts.show(text, on: file)
            } else {
                NSSound.beep()
            }
        }
        // The tab's own undo, which the squash notice's Undo also uses.
        let undo: () -> Void = { [state, tasks, posts, clipboard] in
            // On Clipboard, a clear or removal comes back first.
            if state.tab == .clipboard, clipboard.undo() { return }
            if state.tab == .posts {
                return posts.undo(visible: posts.visiblePosts(scope: state.scope(of: .posts), query: state.query),
                                  undid: tasks.undid, elsewhere: elsewhere)
            }
            // Other tabs show only Today's card.
            let onList = state.showsList
            let scope = onList ? tasks.scope(named: state.tasksScope) ?? .today : .today
            let search = onList ? SearchQuery(state.query) : SearchQuery("")
            // The list in view holds while the undo is read back, so a row it
            // reopens can pause before it moves.
            let files = onList ? state.listFile : nil
            let shown = onList ? tasks.list(in: state).map(tasks.displayed) : nil
            tasks.undo(visible: tasks.visibleRows(in: scope, cardOnly: !onList, tasks: state.showsTasks, ideas: state.showsIdeas,
                                                  search: search, files: files),
                       shown: shown, elsewhere: elsewhere)
        }
        // ⌘Z undoes in order, a squash among the rest (question 73); the
        // notice's Undo takes back its own squashes out of turn.
        state.undo = undo
        notices.undoPart = { [library, clipboard, posts] kind, part in
            switch kind {
            case .tasks, .stale: if let id = part.appSide { Task { await library.undo(appSide: id) } }
            case .copies: clipboard.undo(copies: part.copies)
            case .phase:
                if let change = part.change {
                    Task { if await library.undo(change: change, appSide: part.appSide) != nil { NSSound.beep() } }
                }
            // Its undo entry brings the copies back with the tasks.
            case .today:
                if let id = part.appSide {
                    Task { await library.undo(appSide: id) }
                } else {
                    clipboard.undo(copies: part.copies)
                    if let file = part.draft { posts.unsquashDraft(file) }
                }
            }
        }
        notices.panelShown = { [weak self] in self?.isShown == true }
        tasks.notices = notices
        focusFile.start(tasks: tasks)
        clipboard.notices = notices
        #if DEBUG
        // `--squash-notice <tasks|copies|old-copies|today|today-draft>:<n>`:
        // that notice at launch, its minute full, for --snapshot.
        let args = CommandLine.arguments
        if let at = args.firstIndex(of: "--squash-notice"), at + 1 < args.count {
            let parts = args[at + 1].split(separator: ":")
            let count = parts.count > 1 ? Int(parts[1]) ?? 3 : 3
            switch parts.first {
            case "copies": notices.add(.copies, .init(count: count, automatic: false))
            case "old-copies": notices.add(.copies, .init(count: count, automatic: true))
            // n done tasks and n old copies, as Squash in Today leaves.
            case "today": notices.add(.today, .init(count: count * 2, automatic: false, copies: Set((0..<count).map { _ in UUID() })))
            // The same with Today's draft line.
            case "today-draft":
                notices.add(.today, .init(count: count * 2 + 1, automatic: false, copies: Set((0..<count).map { _ in UUID() }),
                                          draft: RootPath(root: "demo", path: "draft.md")))
            // n done tasks and n sorted triage lines (0.141.0).
            case "triage": notices.add(.tasks, .init(count: count * 2, automatic: false, sorted: count))
            default: notices.add(.tasks, .init(count: count, automatic: true))
            }
        }
        #endif
        let host = NSHostingView(rootView: WithPreferences { [state, tasks, posts, clipboard] in
            PanelView(state: state, tasks: tasks, posts: posts, clipboard: clipboard)
        })
        // The panel's frame is the dock's to set. Left to itself, the hosting
        // view sizes the window to its content, which floats it mid-screen.
        host.sizingOptions = []
        panel.contentView = host
    }

    /// Settings › General › Show in Dock and app switcher: the Dock icon and
    /// the app switcher, and nothing else. In both modes the panel makes the
    /// app active when it opens or takes a click, and hands the keyboard
    /// back when it hides (docs/design/panel.md, One focus rule).
    var appMode = false

    /// Makes the panel key now by making the app active. macOS may decline,
    /// as it does over a full-screen app, and always does for a click on the
    /// menu bar mark, which `activate()` insists on: the refusal is logged (`[windows]`), so it's seen
    /// rather than worked around quietly.
    private func takeKeyboard() {
        activate()
        if !NSApp.isActive {
            // Activation lands a moment later; still not by then, it was refused.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if !NSApp.isActive { NSLog("[windows] activation refused: the panel is key without the app active") }
            }
        }
    }

    /// The panel's level, from Settings › General › Keep panel in front:
    /// floating while docked by default, never, or always. Set again on
    /// every dock and drop.
    func updateLevel() {
        let on = Preferences.shared.keepInFront.floats(docked: !floating)
        panel.level = on ? .floating : .normal
        panel.isFloatingPanel = on
        Self.log.notice("level \(on ? "floating" : "normal", privacy: .public) (keep in front \(Preferences.shared.keepInFront.rawValue, privacy: .public), let go \(self.floating))")
    }

    /// The app's menu, for the ⋮ in the header. On a Tasks list it leads
    /// with Squash Done, for the whole list in view.
    var appMenu: () -> NSMenu {
        get { state.appMenu }
        set {
            state.appMenu = { [weak self] in
                let menu = newValue()
                self?.addListItems(to: menu)
                return menu
            }
        }
    }

    /// Squash Done in the scope ("Squash Done in Tasks"), or Squash in
    /// Today, after Hide Panel, greyed out when there's nothing to squash.
    private func addListItems(to menu: NSMenu) {
        if state.tab == .clipboard {
            // The list in view: a project scope's copies, or all of them.
            let project: RootPath? = if case .project(let ref)? = tasks.scope(named: state.scope(of: .clipboard)) { ref } else { nil }
            let squash = ClosureMenuItem(title: "Squash Clipboard Copies") { [clipboard] in clipboard.squash(in: project) }
            squash.isEnabled = !clipboard.entries(in: project).isEmpty
            menu.autoenablesItems = false
            let at = menu.items.firstIndex(where: \.isSeparatorItem).map { $0 + 1 } ?? 0
            menu.insertItem(squash, at: at)
            menu.insertItem(.separator(), at: at + 1)
            return
        }
        guard state.showsList else { return }
        let finished = tasks.list(in: state)?.finished ?? []
        if state.tab == .today {
            // Today is the mixed home: its squash takes finished tasks and
            // old copies alike, in the picked project (question 17).
            let project: RootPath? = if case .project(let ref)? = tasks.scope(named: state.scope(of: .today)) { ref } else { nil }
            // The draft line too, while it shows (question 47).
            let draft = Preferences.shared.draftInToday && !Preferences.shared.quietMode ? posts.todayDraft(within: project) : nil
            let squash = ClosureMenuItem(title: "Squash in \(state.pickName ?? "Today")") { [weak self] in
                guard let self else { return }
                tasks.squashToday(finished, clipboard: clipboard, draft: draft.map { (posts, $0) }, in: project)
            }
            squash.isEnabled = !finished.isEmpty || !clipboard.oldCopies(in: project).isEmpty || draft != nil
            menu.autoenablesItems = false
            let at = menu.items.firstIndex(where: \.isSeparatorItem).map { $0 + 1 } ?? 0
            menu.insertItem(squash, at: at)
            menu.insertItem(.separator(), at: at + 1)
            return
        }
        let squash = ClosureMenuItem(title: "Squash Done in \(state.pickName ?? state.tasksScope)") { [tasks] in tasks.squash(finished) }
        squash.isEnabled = !finished.isEmpty
        // Otherwise AppKit enables it, since it has a target.
        menu.autoenablesItems = false
        let at = menu.items.firstIndex(where: \.isSeparatorItem).map { $0 + 1 } ?? 0
        menu.insertItem(squash, at: at)
        menu.insertItem(.separator(), at: at + 1)
    }

    /// Opens About, for the mark in the header.
    var showAbout: () -> Void {
        get { state.showAbout }
        set { state.showAbout = newValue }
    }

    /// Opens Settings, for a view with no folders yet.
    var showSettings: () -> Void {
        get { state.showSettings }
        set { state.showSettings = newValue }
    }

    var showSettingsTab: (SettingsTab) -> Void {
        get { state.showSettingsTab }
        set { state.showSettingsTab = newValue }
    }

    var showSiteSettings: (RootPath) -> Void {
        get { state.showSiteSettings }
        set { state.showSiteSettings = newValue }
    }

    /// Every detected site with posts, for Settings › Sites: from the full
    /// snapshot, not the panel's.
    var sites: [HugoSite] {
        (tasks.library.snapshot?.sites ?? posts.sites).filter { !$0.posts.isEmpty }.sorted { ProjectInfo.nameOrder($0.name, $1.name) }
    }

    var isShown: Bool { panel.isVisible }

    var isKey: Bool { panel.isKeyWindow }

    /// Reset Panel State…: back to the right edge at the default width, the
    /// first tab and scopes, and focus prompts, cards and offers as new.
    func resetState() {
        Self.forgetState()
        state.reset()
        tasks.reset()
        posts.resetDetail()
        clipboard.reset()
        state.dockedLeft = false
        var narrowed = panel.frame
        narrowed.size.width = Self.width
        panel.setFrame(narrowed, display: false)
        if panel.isVisible, Preferences.shared.dockToEdges, let screen = panel.screen {
            floating = false
            moving = true
            panel.setFrame(frame(on: screen, edge: .right), display: true, animate: true)
            moving = false
        }
    }

    func toggle() {
        isShown ? hide() : show()
    }

    /// The granted folder holding the project in view on Tasks, for
    /// Settings › Tasks › Your formats to start on.
    var folderInView: RootID? {
        return state.pick?.root
    }

    /// The last click on the mark brought the panel forward, and no app has
    /// come forward since: the next one hides it whatever the window list
    /// says (`PanelToggle`).
    private var broughtForward = false
    private var appActivation: NSObjectProtocol?

    /// The menu bar mark and the panel hotkey: hides the panel when it's
    /// here and uncovered, brings it forward when it's covered, and brings
    /// it here from another desktop or display. Decided from the window
    /// server's on-screen list, not key status, which went stale overnight
    /// and left the click doing nothing (BUGS.md, 0.65.4).
    func toggleHere(fromMark: Bool = false) {
        self.fromMark = fromMark
        defer { self.fromMark = false }
        if appActivation == nil {
            appActivation = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                guard app?.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
                MainActor.assumeIsolated { self?.broughtForward = false }
            }
        }
        let onScreen = panel.isVisible ? Self.onScreen(downTo: panel.windowNumber) : nil
        let decision = PanelToggle.decide(panel: panel.windowNumber, here: isHere, onScreen: onScreen,
                                          isKey: panel.isKeyWindow, broughtForward: broughtForward)
        #if DEBUG
        if CommandLine.arguments.contains("--trace-windows") {
            NSLog("[windows] mark click: %@ (visible %d, active space %d, screen here %d, key %d, active %d, on screen %@, covering %@, brought forward %d)",
                  "\(decision)", panel.isVisible ? 1 : 0, panel.isOnActiveSpace ? 1 : 0,
                  panel.screen == Self.screenUnderPointer ? 1 : 0, panel.isKeyWindow ? 1 : 0, NSApp.isActive ? 1 : 0,
                  onScreen.map { "\($0.contains { $0.number == panel.windowNumber })" } ?? "unread",
                  onScreen.map { "\($0.prefix { $0.number != panel.windowNumber }.filter { $0.layer == Int(panel.level.rawValue) }.map(\.number))" } ?? "-",
                  broughtForward ? 1 : 0)
        }
        #endif
        switch decision {
        case .hide: hide()
        case .bringForward:
            bringForward()
            broughtForward = true
        case .bringHere: show()
        }
    }

    /// The window server's on-screen windows, front to back, down to and
    /// including `number`, or nil if the list can't be read.
    private static func onScreen(downTo number: Int) -> [PanelToggle.Window]? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenAboveWindow, .optionIncludingWindow,
                                                     .excludeDesktopElements],
                                                    CGWindowID(number)) as? [[String: Any]] else { return nil }
        return list.compactMap { info in
            guard let id = info[kCGWindowNumber as String] as? Int,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds) else { return nil }
            return PanelToggle.Window(number: id, bounds: rect, layer: info[kCGWindowLayer as String] as? Int ?? 0,
                                      alpha: info[kCGWindowAlpha as String] as? Double ?? 1)
        }
    }

    /// Showing on the desktop and display you're looking at. Joining every
    /// desktop makes the panel count as visible on all of them, and on
    /// another display's, but not on a full-screen app's Space.
    private var isHere: Bool {
        panel.isVisible && panel.isOnActiveSpace && panel.screen == Self.screenUnderPointer
    }

    private static var screenUnderPointer: NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }

    /// Your desktops. A panel that joins every desktop is kept off
    /// full-screen apps' Spaces by macOS, with no flash on a Space change,
    /// so it's set once, at launch (docs/design/panel.md › Full-screen apps).
    private static let everyDesktop: NSWindow.CollectionBehavior = [.canJoinAllSpaces]

    /// Always on, Release too: the panel's level and full-screen joins, so
    /// a panel stuck in front can be read back afterwards with `log show`
    /// (T282).
    static let log = Logger(subsystem: "ca.space-command.SpaceCommand", category: "panel")

    /// `--trace-windows`: the panel's visibility at each Space change, at
    /// once and 0.3 s and 1 s on, to tell a blink of macOS's from one of ours.
    private func traceSpaceChanges() {
        #if DEBUG
        guard CommandLine.arguments.contains("--trace-windows") else { return }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            for delay in [0, 0.3, 1] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    guard let panel = self?.panel else { return }
                    NSLog("[windows] Space change, %.1f s on: visible %d, on active Space %d, full-screen app %d, over full screen %d",
                          delay, panel.isVisible ? 1 : 0, panel.isOnActiveSpace ? 1 : 0,
                          Self.fullScreenAppInFront(on: panel.screen ?? Self.screenUnderPointer) ? 1 : 0,
                          self?.overFullScreen == true ? 1 : 0)
                }
            }
        }
        #endif
    }

    /// Shown over a full-screen app because you asked there (the hotkey,
    /// the mark, Show Panel). For that show only, the panel joins the
    /// full-screen Space and is non-activating, since macOS won't make the
    /// app active over another's full-screen window; leaving the Space or
    /// hiding the panel puts it back on your desktops alone.
    private var overFullScreen = false
    private var leavingFullScreen: NSObjectProtocol?
    private var checkingFullScreen: NSObjectProtocol?

    /// What a panel that's still showing does as it leaves full screen.
    private enum Reorder {
        /// Hidden, or about to be shown again: nothing.
        case stay
        /// A Space change: ordered in again, in front, where it already is.
        case front
        /// Another app came forward: ordered in again under its front window.
        case below(pid_t)
    }

    private func joinFullScreen() {
        Self.log.notice("join full screen (was \(self.overFullScreen), on active Space \(self.panel.isOnActiveSpace))")
        overFullScreen = true
        panel.styleMask.insert(.nonactivatingPanel)
        panel.collectionBehavior = Self.everyDesktop.union(.fullScreenAuxiliary)
        guard leavingFullScreen == nil else { return }
        let center = NSWorkspace.shared.notificationCenter
        leavingFullScreen = center.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.leaveFullScreen(reorder: .front) }
        }
        // Another app coming forward re-reads the check, so a join that no
        // longer holds (or never did: the check read mid-switch, say) ends
        // there, and the window you clicked covers the panel (T282).
        checkingFullScreen = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard let app, app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
            let pid = app.processIdentifier, name = app.localizedName ?? "?"
            MainActor.assumeIsolated {
                guard let self, self.overFullScreen,
                      !Self.fullScreenAppInFront(on: self.panel.screen ?? Self.screenUnderPointer) else { return }
                Self.log.notice("full screen no longer holds: \(name, privacy: .public) came forward")
                self.leaveFullScreen(reorder: .below(pid))
            }
        }
    }

    /// Back on your desktops alone. A panel still showing is ordered out
    /// and in again: the window server seems to keep a showing window's
    /// non-activating, full-screen state until it's next ordered in, since
    /// with Keep panel in front set to Never the panel stayed over every
    /// window until a hide and show (T282).
    private func leaveFullScreen(reorder: Reorder = .stay) {
        let center = NSWorkspace.shared.notificationCenter
        if let leavingFullScreen { center.removeObserver(leavingFullScreen) }
        if let checkingFullScreen { center.removeObserver(checkingFullScreen) }
        leavingFullScreen = nil
        checkingFullScreen = nil
        guard overFullScreen else { return }
        Self.log.notice("leave full screen")
        overFullScreen = false
        panel.collectionBehavior = Self.everyDesktop
        panel.styleMask.remove(.nonactivatingPanel)
        guard panel.isVisible else { return }
        let below: Int
        switch reorder {
        case .stay: return
        case .front: below = 0
        case .below(let pid): below = Self.frontWindow(of: pid) ?? 0
        }
        let wasKey = panel.isKeyWindow
        let behavior = panel.animationBehavior
        panel.animationBehavior = .none
        panel.orderOut(nil)
        if below != 0 {
            panel.order(.below, relativeTo: below)
        } else {
            panel.orderFrontRegardless()
            if wasKey { panel.makeKey() }
        }
        panel.animationBehavior = behavior
        Self.log.notice("ordered in again \(below != 0 ? "under the app's front window" : "in front", privacy: .public)")
    }

    /// The front ordinary window of the app with `pid`, by window number.
    private static func frontWindow(of pid: pid_t) -> Int? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return nil }
        return list.first {
            $0[kCGWindowLayer as String] as? Int == 0 && $0[kCGWindowOwnerPID as String] as? Int == Int(pid)
        }?[kCGWindowNumber as String] as? Int
    }

    /// A full-screen app's Space is showing on `screen`: Finder's desktop
    /// window isn't on it, and another app's window spans it from the menu
    /// bar down. A full-screen window sits below a notch (1728×1084 of
    /// 1728×1117), so it's no bigger than a zoomed one; the missing desktop
    /// tells them apart. With no desktop window at all (Finder's
    /// `CreateDesktop` off, or Finder relaunching), only a window the
    /// screen's exact size counts, as before 0.100.6.
    private static func fullScreenAppInFront(on screen: NSScreen?) -> Bool {
        guard let screen, let main = NSScreen.screens.first,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID)
                as? [[String: Any]] else { return false }
        // The window server's coordinates: top-left origin, on the main display.
        let frame = CGRect(x: screen.frame.minX, y: main.frame.maxY - screen.frame.maxY,
                           width: screen.frame.width, height: screen.frame.height)
        let ours = Int(ProcessInfo.processInfo.processIdentifier)
        let desktopIcons = Int(CGWindowLevelForKey(.desktopIconWindow))
        func bounds(_ info: [String: Any]) -> CGRect? {
            (info[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) }
        }
        func isDesktop(_ info: [String: Any]) -> Bool {
            info[kCGWindowOwnerName as String] as? String == "Finder"
                && info[kCGWindowLayer as String] as? Int == desktopIcons
                && bounds(info) == frame
        }
        guard !list.contains(where: isDesktop) else { return false }
        // Off this Space, Finder's desktop is still in the full list.
        let hasDesktop = (CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]])?
            .contains(where: isDesktop) ?? false
        let spanning = list.first { info in
            guard info[kCGWindowLayer as String] as? Int == 0,
                  info[kCGWindowOwnerPID as String] as? Int != ours,
                  let rect = bounds(info) else { return false }
            guard hasDesktop else { return rect.size == frame.size }
            return rect.minX == frame.minX && rect.width == frame.width
                && rect.maxY == frame.maxY && rect.height >= screen.visibleFrame.height
        }
        guard let spanning else { return false }
        log.notice("full-screen app seen: \(spanning[kCGWindowOwnerName as String] as? String ?? "?", privacy: .public) \(bounds(spanning).map { NSStringFromRect($0) } ?? "?", privacy: .public), desktop window anywhere \(hasDesktop)")
        return true
    }

    /// Brings a covered panel back over other apps' windows, without
    /// activating the app unless it's in app mode.
    func bringForward() {
        takeKeyboard()
        panel.orderFrontRegardless()
        panel.makeKey()
        traceKey("bring forward")
    }

    /// `--trace-windows`: a left click that didn't reach the panel, and where
    /// it landed: over an edge's resize cursor, that says the click went past.
    private func traceClicksElsewhere() {
        #if DEBUG
        guard CommandLine.arguments.contains("--trace-windows") else { return }
        NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            // The event's own place: the pointer has moved on by the time this runs.
            let place = event.locationInWindow
            MainActor.assumeIsolated {
                guard let self else { return }
                NSLog("[windows] click elsewhere at %@, pointer now %@, panel frame %@", NSStringFromPoint(place), NSStringFromPoint(NSEvent.mouseLocation), NSStringFromRect(self.panel.frame))
            }
        }
        #endif
    }

    /// `--trace-windows`: the panel's frame and whether it's floating, at
    /// each move, drop and live resize, against the screen's visible frame.
    private func traceFrame(_ what: String) {
        #if DEBUG
        guard CommandLine.arguments.contains("--trace-windows") else { return }
        NSLog("[windows] panel %@: frame %@, floating %d, live resize %d, button %d, moving %d, visible %@", what,
              NSStringFromRect(panel.frame), floating ? 1 : 0, panel.inLiveResize ? 1 : 0,
              NSEvent.pressedMouseButtons & 1, moving ? 1 : 0, NSStringFromRect(panel.screen?.visibleFrame ?? .zero))
        #endif
    }

    /// `--trace-windows`: whether the panel ended up key, and the app active,
    /// right after a show and once the run loop has settled (a menu closing,
    /// say).
    private func traceKey(_ what: String) {
        #if DEBUG
        guard CommandLine.arguments.contains("--trace-windows") else { return }
        let state = { [panel] in
            "key \(panel.isKeyWindow ? 1 : 0), active \(NSApp.isActive ? 1 : 0), key window \(NSApp.keyWindow.map { "\(type(of: $0))" } ?? "none"), menu tracking \(RunLoop.current.currentMode == .eventTracking ? 1 : 0)"
        }
        NSLog("[windows] %@: %@", what, state())
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { NSLog("[windows] %@, 0.5 s on: %@", what, state()) }
        #endif
    }

    /// Shows the panel where you are: this desktop, and the display under
    /// the pointer. One left on another desktop (after sleep, say) or
    /// display is brought here rather than forward over there.
    func show() {
        // Clipboard watching runs only while the panel is open.
        clipboard.start()
        // What rolled off while it was away, and its notices' minute starts.
        tasks.noteRollOff()
        defer { notices.shown() }
        UserDefaults.app.set(true, forKey: Self.shownKey)
        guard !isHere else { return bringForward() }
        // Reopening where it was left: the screen that holds it, if any.
        let keptScreen = reopensFloating ? lastPlace.flatMap { place in
            NSScreen.screens.first { $0.visibleFrame.contains(NSPoint(x: place.midX, y: place.midY)) } } : nil
        guard let screen = keptScreen ?? Self.screenUnderPointer else { return }
        broughtForward = false
        if panel.isVisible { panel.orderOut(nil) }
        let fullScreen = Self.fullScreenAppInFront(on: screen)
        Self.log.notice("show on \(screen.localizedName, privacy: .public): full-screen app \(fullScreen), active \(NSApp.isActive)")
        if fullScreen {
            joinFullScreen()
        } else {
            leaveFullScreen()
        }
        // Dock to screen edges off: where it was last let go, fading in.
        let docks = Preferences.shared.dockToEdges && !reopensFloating
        reopensFloating = false
        floating = !docks
        let target = docks ? frame(on: screen, edge: edge) : placed(on: screen)
        takeKeyboard()
        panel.makeKeyAndOrderFront(nil)
        // Over the frontmost app's windows, though the app isn't active.
        panel.orderFrontRegardless()
        animate(to: target, from: docks ? offscreen(target, on: screen) : target, appearing: true, fade: !docks)
        traceKey("show")
    }

    /// The menu bar's View menu: opens the panel at `tab`.
    /// The menu bar mark's Focus items while its #p0 dot shows (docs/design/
    /// focus.md, Focus the #p0s, question 51): Remove Focus once they're the
    /// focus; else Focus, which, with Today's card holding a focus already,
    /// opens to Focus Now and Focus Next, as the p0 card asks.
    func p0MenuItems() -> [NSMenuItem] {
        let tasks = tasks
        if tasks.isFocusP0s { return [ClosureMenuItem(title: "Remove Focus") { tasks.unfocusP0s() }] }
        // "Focus the #p0s", as the menu has no card to say what it focuses (question 56).
        guard let current = tasks.todayFocus() else { return [ClosureMenuItem(title: "Focus the #p0s") { tasks.focusP0s(behind: nil) }] }
        let item = NSMenuItem(title: "Focus the #p0s", action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: "Focus the #p0s")
        submenu.addItem(ClosureMenuItem(title: "Focus Now") { tasks.focusBlockNow(.p0s, ahead: current) })
        submenu.addItem(ClosureMenuItem(title: "Focus Next") { tasks.focusBlockNext(.p0s, behind: current) })
        item.submenu = submenu
        return [item]
    }

    func show(tab: PanelState.Tab) {
        state.tab = tab
        show()
    }

    /// A folder just added opens on its project once it's scanned, or on
    /// Today when it holds several (~/projects); a folder just made a
    /// project opens on it (question 5).
    private func open(_ added: Library.Added) {
        let projects: [RootPath] = switch added {
        case .folder(let root): tasks.library.snapshot?.projects.map(\.ref).filter { $0.root == root } ?? []
        case .project(let ref): [ref]
        }
        state.tab = .tasks
        if projects.count == 1, let name = tasks.scopeName(.project(projects[0])) {
            tasks.showScope(name)
        } else {
            state.setScope(PanelState.today)
        }
        show()
    }

    /// `spacecommand://reveal`, from the Obsidian plugin: the panel on the
    /// file's project, with the item the link lands on selected (the shared
    /// landing rule, `ObsidianLink.land`). A file in no project shows All
    /// tasks; one in no granted folder just shows the panel.
    func reveal(_ link: ObsidianLink.Reveal, showing: Bool = true) {
        let library = tasks.library
        // At launch, before the index has its first read: the link waits
        // for it (up to 30 s) rather than finding nothing.
        if library.snapshot == nil {
            if showing { show() }
            Task { [weak self] in
                for _ in 0..<120 where library.snapshot == nil { try? await Task.sleep(for: .milliseconds(250)) }
                if library.snapshot != nil { self?.reveal(link, showing: false) }
            }
            return
        }
        state.tab = .tasks
        defer { if showing { show() } }
        let target = URL(filePath: link.path).standardizedFileURL.path
        // The deepest granted folder holding it.
        var found: (root: RootID, path: String)?
        for root in library.roots {
            guard let base = library.url(of: root.id)?.standardizedFileURL.path, target.hasPrefix(base + "/") else { continue }
            let path = String(target.dropFirst(base.count + 1))
            if found.map({ path.count < $0.path.count }) ?? true { found = (root.id, path) }
        }
        guard let found, let snapshot = library.snapshot else { return }
        let items: [IndexedItem] = snapshot.items.filter { $0.root == found.root && $0.item.path == found.path }
        let lines = (try? String(contentsOfFile: target, encoding: .utf8))?.split(separator: "\n", omittingEmptySubsequences: false).count
        let candidates: [ObsidianLink.Candidate] = items.map {
            ObsidianLink.Candidate(line: $0.item.lineNumber, text: $0.item.anchor.text, heading: $0.item.anchor.heading)
        }
        let line = ObsidianLink.land(on: candidates, line: link.line, text: link.text, heading: link.heading,
                                     lineCount: lines ?? candidates.map(\.line).max() ?? 1)
        let item: IndexedItem? = line.flatMap { line in items.first { $0.item.lineNumber == line } }
        let refs: [RootPath] = snapshot.projects.map(\.ref)
        let project = item?.project ?? IndexSnapshot.deepest(refs, containing: RootPath(root: found.root, path: found.path))
        if let item, let project {
            tasks.goTo(item, in: project)
        } else if let project, let name = tasks.scopeName(.project(project)) {
            tasks.showScope(name)
        } else {
            state.setScope(PanelState.allTasks)
        }
    }

    /// The menu bar's View › Search: opens the panel with search open.
    func search() {
        show()
        _ = state.startSearch()
    }

    private func activate() {
        if NSApp.isHidden { NSApp.unhide(nil) }
        if fromMark {
            // A click on a menu bar item never lets the app in front yield,
            // so the cooperative `activate()` is always refused there
            // (BUGS.md, 0.112.0); the click is the user's ask, so insist.
            NSApp.activate(ignoringOtherApps: true)
        } else {
            NSApp.activate()
        }
    }

    /// Set while a click on the menu bar mark is handled.
    private var fromMark = false

    /// Putting the panel away hands the keyboard back to the app you came
    /// from, unless one of ours (Settings, About) is still up.
    private func stepAside() {
        guard NSApp.isActive,
              !NSApp.windows.contains(where: { $0 !== panel && $0.isVisible && $0.styleMask.contains(.titled) })
        else { return }
        NSApp.hide(nil)
    }

    func hide() {
        UserDefaults.app.set(false, forKey: Self.shownKey)
        // Leaving the panel is leaving the view: finished rows go.
        state.leaveView()
        clipboard.stop()
        broughtForward = false
        guard panel.isVisible, let screen = panel.screen else {
            panel.orderOut(nil)
            leaveFullScreen()
            return stepAside()
        }
        let docks = Preferences.shared.dockToEdges
        if !docks || floating { lastPlace = panel.frame }
        animate(to: offscreen(panel.frame, on: screen), from: panel.frame, appearing: false, fade: !docks)
    }

    /// Dock to screen edges off: where it was last let go, if that's on
    /// `screen`, or where the green light floats it.
    private var lastPlace: NSRect? {
        didSet { UserDefaults.app.set(lastPlace.map(NSStringFromRect), forKey: Self.placeKey) }
    }
    /// Reopen where you left it, at launch: the next show floats it at its
    /// kept frame, on whichever screen holds it.
    private var reopensFloating = false

    /// Whether the panel was shown when the app last quit, for Reopen
    /// where you left it.
    var wasShown: Bool { UserDefaults.app.bool(forKey: Self.shownKey) }

    /// Reads back what Reopen where you left it keeps, at launch.
    func restorePlace() {
        let defaults = UserDefaults.app
        guard defaults.bool(forKey: Self.floatingKey),
              let kept = defaults.string(forKey: Self.placeKey).map(NSRectFromString), !kept.isEmpty else { return }
        lastPlace = kept
        reopensFloating = true
    }

    private func placed(on screen: NSScreen) -> NSRect {
        let visible = screen.visibleFrame
        guard var place = lastPlace, visible.contains(NSPoint(x: place.midX, y: place.midY)) else { return floated(on: screen) }
        // Kept on the screen, should it have shrunk.
        place.size.width = min(place.width, visible.width)
        place.size.height = min(place.height, visible.height)
        place.origin.x = min(max(place.minX, visible.minX), visible.maxX - place.width)
        place.origin.y = min(max(place.minY, visible.minY), visible.maxY - place.height)
        return place
    }

    /// Where the green light floats it: clear of its edge's snap distance,
    /// at its own width and about two-thirds of the screen's height.
    private func floated(on screen: NSScreen) -> NSRect {
        let visible = screen.visibleFrame.insetBy(dx: Self.gap, dy: Self.gap)
        let inset = Self.snapDistance + 24
        var target = panel.frame
        target.size.width = min(max(target.width, Self.width), visible.width)
        target.size.height = (visible.height * 2 / 3).rounded()
        target.origin.y = visible.midY - target.height / 2
        target.origin.x = edge == .left ? visible.minX + inset : visible.maxX - inset - target.width
        return target
    }

    /// Settings › General › Dock to screen edges changed. Turned off, a
    /// docked panel is let go where it is; turned on, a floating one docks
    /// at its next show, as a let-go one does.
    func dockingChanged() {
        state.docks = Preferences.shared.dockToEdges
        if !Preferences.shared.dockToEdges, !floating {
            floating = true
            lastPlace = panel.frame
        }
        updateLevel()
    }

    #if DEBUG
    /// Draws the panel's views to a PNG, for checking layout where screen
    /// capture isn't allowed, then runs `done`. `--search` opens search first,
    /// with `--query <text>` typed in it.
    /// `--scope <name>`: the Tasks tab's scope at launch.
    func pick(scope: String) {
        state.setScope(scope)
    }

    /// `--toggle-phase <name>`: opens or folds that phase of the plan in
    /// view (or "fold", the finished phases' line), as its line does but
    /// over 2 s, for a snapshot partway through.
    func togglePhase(named name: String) {
        NotificationCenter.default.post(name: .snapshotTogglePhase, object: name)
    }

    /// `--show-file <plan|tests|bugs>`: Tasks' Show › Plan, Tests or Bugs at launch.
    func pick(file: String) {
        if let file = ShowFile(rawValue: file.lowercased()) { state.show(file) }
    }

    /// `--show <choice>`: the open tab's filter bar choice at launch, by name:
    /// all, tasks, ideas, plan, tests, bugs; drafts, live, published; qa, links, saved.
    func pick(show name: String) {
        let name = name.lowercased()
        switch state.tab {
        case .tasks:
            if let file = ShowFile(rawValue: name) { state.show(file) }
            else if let kind = PanelState.Filter(rawValue: name) { state.show([kind]) }
            else if name == "all" { state.show(Set(PanelState.Filter.allCases)) }
            else if name == "snoozed" { state.showSnoozed() }
        case .posts:
            state.show(name == "all" ? .both : PanelState.PostsShow(rawValue: name) ?? .both)
        case .clipboard:
            if let show = PanelState.ClipShow(rawValue: name) { state.show(show) }
        case .today:
            if let show = PanelState.TodayShow(rawValue: name) { state.show(show) }
        }
    }

    /// `--hide-bar`: the filter bar hidden at launch, as its ⓧ does.
    func hideBar() {
        state.hideBar()
    }

    /// `--tab <name>`: the open tab at launch, by its title.
    func pick(tab: String) {
        if let tab = PanelState.Tab.allCases.first(where: { $0.title.lowercased() == tab.lowercased() }) { state.tab = tab }
    }

    /// Never shown: it's laid out at its docked size and drawn off screen,
    /// so a test run doesn't take the screen or the keyboard.
    /// `scopeMenu` draws the open tab's scope menu instead of the panel.
    func snapshot(to path: String, searching: Bool, scopeMenu: Bool = false, done: @escaping () -> Void = {}) {
        if let screen = NSScreen.main { panel.setFrame(frame(on: screen, edge: edge), display: false) }
        updateCorners()
        // `--floating`: drawn undocked, rounded all round, with the green
        // light's dock glyph, for the site's and help's shots. Only the
        // drawing: the window's level and frame stay as docked.
        if CommandLine.arguments.contains("--floating") {
            state.floating = true
            state.squareCorners = .rounded
        }
        #if DEBUG
        // `--inactive-lights`: the grey dots an inactive panel draws (T226).
        WindowButtons.drawnActive = !CommandLine.arguments.contains("--inactive-lights")
        #endif
        #if DEBUG
        // `--preview-task`: Add as Task open on the first site with an error.
        if CommandLine.arguments.contains("--preview-task"), let site = posts.firstPreviewSite() {
            switch posts.previewState(of: site) {
            case .failed(let report)?, .missing(let report)?: posts.errorTask = (site.ref, report.plainLine)
            default: break
            }
        }
        #endif
        panel.contentView?.layoutSubtreeIfNeeded()
        if searching {
            _ = state.startSearch()
            // `--query <text>`: what's typed in it.
            let args = CommandLine.arguments
            if let at = args.firstIndex(of: "--query"), at + 1 < args.count { state.query = args[at + 1] }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [panel, state, posts] in
            defer { done() }
            if scopeMenu {
                try? scopeMenuImage(state: state)?.representation(using: .png, properties: [:])?
                    .write(to: URL(fileURLWithPath: path))
                return
            }
            guard let view = panel.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            var out = rep
            // `--snapshot-part <part>`: only that part, at the panel's width.
            let args = CommandLine.arguments
            if let at = args.firstIndex(of: "--snapshot-part"), at + 1 < args.count {
                guard let part = SnapshotPart.frame(args[at + 1]), let cropped = SnapshotPart.crop(rep, to: part, in: view.bounds) else {
                    FileHandle.standardError.write(Data("No \(args[at + 1]) on screen to draw; known parts: \(SnapshotPart.names.joined(separator: ", "))\n".utf8))
                    return
                }
                out = cropped
            }
            try? out.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        }
    }

    /// `--start-preview`: presses ▶ on every site in view, then waits until
    /// none is starting (30 s at most), printing each site's state to
    /// stderr, so a snapshot draws a real server running or failed. It
    /// runs `hugo`; the quit after the snapshot stops it.
    func startPreviews(then: @escaping () -> Void) {
        let sites = posts.site(named: state.scope(of: .posts)).map { [$0] } ?? posts.shownSites
        for site in sites { posts.startPreview(site) }
        let start = Date.now
        func wait() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [self] in
                let starting = sites.contains { posts.previewState(of: $0) == .starting }
                guard !starting || Date.now.timeIntervalSince(start) > 30 else { return wait() }
                for site in sites {
                    let line = "--start-preview: \(site.name): \(posts.previewState(of: site).map { "\($0)" } ?? "stopped")\n"
                    FileHandle.standardError.write(Data(line.utf8))
                }
                // A beat for the port to draw.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: then)
            }
        }
        wait()
    }

    /// `--finish-focus`: ticks the focus in the Tasks scope in view, as its
    /// `--new-round`: opens New Round on the first test file in the folders,
    /// for `--snapshot`. Nothing is written until it's confirmed.
    /// `--focus-detail [<title>]`: the focus's detail open at launch, as a
    /// click on the card does: the card's in the scope in view, or the
    /// queued focus titled so, ignoring case (Phase 24, 0.140.0).
    func openFocusDetail(_ title: String?) {
        let scope = tasks.scope(named: state.tasksScope) ?? .today
        guard let shown = tasks.list(scope, within: state.todayProject),
              let focus = title.map({ title in
                  (shown.queue + (tasks.list(.all)?.queue ?? [])).first { item in
                      [item.fileFocus?.title, item.item.displayText].compactMap(\.self)
                          .contains { $0.caseInsensitiveCompare(title) == .orderedSame }
                  }
              }) ?? shown.focus else {
            FileHandle.standardError.write(Data("--focus-detail: no such focus in \(state.tasksScope)\n".utf8))
            return
        }
        tasks.openDetail(focus, state: state)
    }

    /// `--tick-focus`: the box's Tick All ask drawn on the card's focus (or
    /// the detail's), nothing written (0.140.0).
    func askTickAll() {
        let scope = tasks.scope(named: state.tasksScope) ?? .today
        guard let focus = tasks.detailItem ?? tasks.list(scope, within: state.todayProject)?.focus else { return }
        tasks.askTickAllForSnapshot(focus)
    }

    func openFirstRound() {
        guard let file = tasks.library.snapshot?.items.first(where: { $0.item.testState != nil })?.file else { return }
        tasks.openRound(file)
    }

    /// box does, then waits for the "what's next" offer (5 s at most), so
    /// a snapshot can show it. It writes to whatever folder holds the
    /// focus: use it on the demo world.
    func finishFocus(then: @escaping () -> Void) {
        let scope = tasks.scope(named: state.tasksScope) ?? .today
        func list() -> TaskList? { tasks.list(scope, tasks: state.showsTasks, ideas: state.showsIdeas, within: state.todayProject) }
        guard let shown = list(), let focus = shown.focus else {
            FileHandle.standardError.write(Data("--finish-focus: no focus in \(state.tasksScope)\n".utf8))
            return then()
        }
        tasks.finishFocus(focus, in: shown)
        let start = Date.now
        func wait() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                // The offer, then the ticked card's hold and fade.
                if list()?.offer != nil { return DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: then) }
                if Date.now.timeIntervalSince(start) > 5 { return then() }
                wait()
            }
        }
        wait()
    }

    /// `--press <down|up|space|wait>:<n>,…`: presses those keys on the list
    /// in view (Space ticks; a wait presses nothing), one every 50 ms, as the list's own keys do, then draws, so a
    /// snapshot shows the selection scrolled to. Prints the selected row.
    func press(_ steps: [(TasksController.ListKey?, Int)], then: @escaping () -> Void) {
        let keys = steps.flatMap { Array(repeating: $0.0, count: $0.1) }
        func list() -> TaskList? { tasks.list(in: state) }
        func step(_ index: Int) {
            guard index < keys.count, let shown = list() else {
                let selected = list().flatMap { tasks.selection(in: $0) }
                let lines = list().map { TaskLines($0).lines } ?? []
                let at = selected.flatMap { row in lines.firstIndex { $0.id == .row(row) } }
                FileHandle.standardError.write(Data("--press: line \(at.map(String.init) ?? "none") of \(lines.count)\n".utf8))
                FileHandle.standardError.write(Data("--press: selected \(selected.map { "\($0.group) \($0.file.path):\($0.line + 1)" } ?? "nothing")\n".utf8))
                return DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: then)
            }
            if let key = keys[index] { _ = tasks.press(key, in: shown) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { step(index + 1) }
        }
        // At the snapshot's size from the first press, so each scroll is the one it draws,
        // and on `--search --query`'s results, which the snapshot would only open after.
        if let screen = NSScreen.main { panel.setFrame(frame(on: screen, edge: edge), display: false) }
        let args = CommandLine.arguments
        if args.contains("--search") {
            _ = state.startSearch()
            if let at = args.firstIndex(of: "--query"), at + 1 < args.count { state.query = args[at + 1] }
        }
        panel.contentView?.layoutSubtreeIfNeeded()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { step(0) }
    }

    /// `--search-bench <q1,q2,…>`: types each query into search in turn, as
    /// keystrokes would, and prints how long the main thread took to settle
    /// after each: from the change to the end of the last busy stretch
    /// (4 ms or more) before 0.5 s of quiet, then a forced draw of the
    /// panel. `repeat` runs the sequence that many times; the first pass
    /// is printed as a warm-up.
    func benchSearch(_ queries: [String], repeat runs: Int, then: @escaping () -> Void) {
        _ = state.startSearch()
        var busyStart = CFAbsoluteTimeGetCurrent()
        var lastBusyEnd = busyStart
        var busy = 0.0
        var stretches: [String] = []
        var stepStart = busyStart
        let observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.afterWaiting.rawValue
                                                              | CFRunLoopActivity.beforeWaiting.rawValue, true, 0) { _, activity in
            let now = CFAbsoluteTimeGetCurrent()
            if activity == .afterWaiting {
                busyStart = now
            } else if now - busyStart >= 0.004 {
                busy += now - busyStart
                lastBusyEnd = now
                stretches.append(String(format: "+%.0f:%.0f", (busyStart - stepStart) * 1000, (now - busyStart) * 1000))
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        let steps = (0..<runs).flatMap { run in queries.map { (run, $0) } }
        var results: [Int: [(String, Double, Double, Double, Int, Double)]] = [:]
        /// The rows, and how long the list took to build, on its own.
        func rows() -> (Int, Double) {
            let start = CFAbsoluteTimeGetCurrent()
            let list = tasks.list(in: state)
            // A search builds off the main thread: its own build's time.
            let took = state.query.isEmpty ? (CFAbsoluteTimeGetCurrent() - start) * 1000 : tasks.lastSearchBuild
            return (list?.groups.reduce(0) { $0 + $1.sections.reduce(0) { $0 + $1.rows.count } } ?? 0, took)
        }
        func step(_ index: Int) {
            guard index < steps.count else {
                CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
                for run in results.keys.sorted() {
                    for (query, settled, busy, draw, count, build) in results[run] ?? [] {
                        let line = String(format: "[search-bench] run %d %@ %-6@ rows %4d  settled %7.1f ms  busy %7.1f ms  draw %6.1f ms  list %5.1f ms\n",
                                          run, run == 0 ? "warm-up" : "       ", "\"\(query)\"" as NSString, count, settled, busy, draw, build)
                        FileHandle.standardError.write(Data(line.utf8))
                    }
                }
                return then()
            }
            let (run, query) = steps[index]
            let start = CFAbsoluteTimeGetCurrent()
            busyStart = start
            lastBusyEnd = start
            busy = 0
            stepStart = start
            stretches = []
            TaggedText.bodies = [:]
            state.query = query
            func settle() {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [self] in
                    guard CFAbsoluteTimeGetCurrent() - lastBusyEnd >= 0.5 else { return settle() }
                    let settled = (lastBusyEnd - start) * 1000
                    let spent = busy * 1000
                    let drawStart = CFAbsoluteTimeGetCurrent()
                    if let view = panel.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                        view.cacheDisplay(in: view.bounds, to: rep)
                    }
                    let draw = (CFAbsoluteTimeGetCurrent() - drawStart) * 1000
                    let bodies = TaggedText.bodies.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
                    FileHandle.standardError.write(Data("[search-bench] \"\(query)\" bodies: \(bodies)\n".utf8))
                    if ProcessInfo.processInfo.environment["SC_BENCH_TRACE"] != nil {
                        FileHandle.standardError.write(Data("[search-bench] \"\(query)\" stretches \(stretches.joined(separator: " "))\n".utf8))
                    }
                    let (count, build) = rows()
                    results[run, default: []].append((query, settled, spent, draw, count, build))
                    // The draw's own busy stretch ends before the next keystroke.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { step(index + 1) }
                }
            }
            settle()
        }
        if let screen = NSScreen.main { panel.setFrame(frame(on: screen, edge: edge), display: false) }
        panel.contentView?.layoutSubtreeIfNeeded()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { step(0) }
    }
    #endif

    // MARK: Docking

    #if DEBUG
    /// `--panel-size 380x720`: a fixed size, whatever the display, for
    /// snapshots that match from one machine to the next.
    private static let fixedSize: NSSize? = {
        let args = CommandLine.arguments
        guard let flag = args.firstIndex(of: "--panel-size"), flag + 1 < args.count else { return nil }
        let parts = args[flag + 1].lowercased().split(separator: "x").compactMap { Double($0) }
        return parts.count == 2 ? NSSize(width: parts[0], height: parts[1]) : nil
    }()
    #endif

    /// Docked: flush with its edge, the menu bar and the Dock, at full height.
    private func frame(on screen: NSScreen, edge: Edge) -> NSRect {
        let visible = screen.visibleFrame
        #if DEBUG
        if let size = Self.fixedSize {
            let x = edge == .left ? visible.minX : visible.maxX - size.width
            return NSRect(x: x, y: visible.maxY - size.height, width: size.width, height: size.height)
        }
        #endif
        return DockedFrame.frame(in: visible, left: edge == .left, width: max(panel.frame.width, Self.width))
    }

    /// Square where a docked panel meets the screen's edge; a floating
    /// one is rounded all round.
    private func updateCorners() {
        guard let screen = panel.screen ?? NSScreen.main else { return }
        let corners = floating ? .rounded
            : DockedFrame.squareCorners(of: panel.frame, in: screen.visibleFrame, left: edge == .left)
        if state.squareCorners != corners { state.squareCorners = corners }
    }

    /// A display added, removed or rearranged (or the Dock moved): a
    /// docked panel goes back flush, its kept height clamped to the screen.
    private func watchDisplays() {
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.panel.isVisible, !self.floating, !self.moving, let screen = self.panel.screen else { return }
                self.panel.setFrame(self.frame(on: screen, edge: self.edge), display: true)
            }
        }
    }

    func windowDidResize(_ notification: Notification) {
        updateCorners()
    }

    private func offscreen(_ frame: NSRect, on screen: NSScreen) -> NSRect {
        var away = frame
        away.origin.x = edge == .left ? screen.frame.minX - frame.width : screen.frame.maxX
        return away
    }

    /// Bumped by each show or hide, so a hide's completion that lands after
    /// a show (the hotkey pressed twice quickly) leaves the panel up.
    private var animation = 0

    private func animate(to target: NSRect, from start: NSRect, appearing: Bool, fade: Bool = false) {
        let reduceMotion = fade || Preferences.shared.reducesMotion
        moving = true
        animation += 1
        let current = animation
        if reduceMotion {
            // Fades in place instead of sliding.
            panel.setFrame(appearing ? target : start, display: true)
            panel.alphaValue = appearing ? 0 : 1
        } else {
            panel.setFrame(start, display: true)
            panel.alphaValue = 1
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.allowsImplicitAnimation = true
            if reduceMotion {
                panel.animator().alphaValue = appearing ? 1 : 0
            } else {
                panel.animator().setFrame(target, display: true)
            }
        } completionHandler: {
            MainActor.assumeIsolated {
                guard self.animation == current else { return }
                self.moving = false
                if !appearing {
                    self.panel.orderOut(nil)
                    self.leaveFullScreen()
                    self.panel.alphaValue = 1
                    self.stepAside()
                }
            }
        }
    }

    /// A drag is decided once, when it's let go (docs/design/panel.md,
    /// Dragging the panel). A move with the button up (activation, a click
    /// elsewhere) never docks it: that docked it late, after you'd moved it
    /// aside to see something.
    func windowDidMove(_ notification: Notification) {
        traceFrame("move")
        updateCorners()
        // A resize from the bottom or left edge moves the origin too, with
        // the button down, but it's not a drag (BUGS.md, resizing near full height).
        guard !moving, !panel.inLiveResize, dragWatch == nil, NSEvent.pressedMouseButtons & 1 != 0 else { return }
        // The window server moves it, so the mouse-up never reaches the
        // app: the button is watched instead.
        dragWatch = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, NSEvent.pressedMouseButtons & 1 == 0 else { return }
                self.dragWatch?.invalidate()
                self.dragWatch = nil
                self.dropped()
            }
        }
    }

    /// Dropped within `snapDistance` of the screen's left or right edge, it
    /// snaps there and docks; anywhere else, it stays, at its size.
    private func dropped() {
        traceFrame("dropped")
        guard let screen = panel.screen else { return }
        guard Preferences.shared.dockToEdges else {
            floating = true
            keepBottomInReach(on: screen)
            lastPlace = panel.frame
            return
        }
        let visible = screen.visibleFrame
        let near: Edge? = if panel.frame.minX - visible.minX <= Self.snapDistance { .left }
                          else if visible.maxX - panel.frame.maxX <= Self.snapDistance { .right }
                          else { nil }
        guard let near else {
            floating = true
            keepBottomInReach(on: screen)
            lastPlace = panel.frame
            return
        }
        floating = false
        edge = near
        moving = true
        panel.setFrame(frame(on: screen, edge: edge), display: true, animate: true)
        moving = false
    }

    /// A floating panel let go with its bottom edge below the screen shortens
    /// to fit, its top staying where it was let go, unless another screen
    /// below holds that edge (docs/design/panel.md, Dropping a panel past the
    /// screen's edge).
    private func keepBottomInReach(on screen: NSScreen) {
        let frame = panel.frame
        let edge = NSPoint(x: frame.midX, y: frame.minY + 1)
        guard !NSScreen.screens.contains(where: { $0.visibleFrame.contains(edge) }) else { return }
        let target = DockedFrame.shortened(frame, toFit: screen.visibleFrame)
        guard target != frame else { return }
        moving = true
        panel.setFrame(target, display: true, animate: !Preferences.shared.reducesMotion)
        moving = false
    }

    /// The green light (docs/design/panel.md, Stoplights). Docked, it floats,
    /// inset from its edge at its own width and about two-thirds of the
    /// screen's height. Floating, it docks to the nearer edge, as a drop
    /// there does; with ⌥ it goes full height where it is instead.
    func floatOrDock(fullHeight: Bool) {
        guard let screen = panel.screen else { return }
        let visible = screen.visibleFrame.insetBy(dx: Self.gap, dy: Self.gap)
        var target = panel.frame
        // Dock to screen edges off: it never docks, so a click goes full height.
        if floating, fullHeight || !Preferences.shared.dockToEdges {
            target.origin.y = visible.minY
            target.size.height = visible.height
        } else if floating {
            edge = panel.frame.midX < visible.midX ? .left : .right
            floating = false
            target = frame(on: screen, edge: edge)
        } else {
            // Clear of the edge's snap distance, so it reads as let go.
            target = floated(on: screen)
            floating = true
        }
        moving = true
        panel.setFrame(target, display: true, animate: !Preferences.shared.reducesMotion)
        moving = false
        if floating { lastPlace = panel.frame }
    }

    private static func isCopy(_ event: NSEvent) -> Bool {
        event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.numericPad, .function, .capsLock]) == .command
            && event.charactersIgnoringModifiers == "c"
    }

    /// ⌘C on Clipboard copies the open tile in the mode in view: with Q&A
    /// on, Copy Answers (nothing while none is answered); otherwise as its
    /// Copy button does, the chips' clean-ups applied. No new tile is
    /// listed either way, and a selection in a text field copies as usual
    /// (docs/design/clipboard.md, ⌘C copies the open tile). False when
    /// there's nothing of ours to copy.
    func copyOpenTile() -> Bool {
        if let text = panel.firstResponder as? NSTextView, text.selectedRange().length > 0 { return false }
        guard isShown, state.tab == .clipboard, let id = clipboard.expanded,
              let entry = clipboard.entries.first(where: { $0.id == id }) else { return false }
        if entry.qa, entry.questions != nil {
            if entry.answers.values.contains(where: { !$0.isEmpty }) { clipboard.copyAnswers(entry) }
        } else {
            clipboard.copy(entry)
        }
        return true
    }

    func windowWillStartLiveResize(_ notification: Notification) {
        traceFrame("resize starts")
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        traceFrame("resize ends")
        defer { traceFrame("after resize") }
        // An animated setFrame of ours counts as a live resize; only a drag decides.
        guard !moving, let screen = panel.screen else { return }
        // Docked, a drag of the inner side edge stays docked; the top, the
        // bottom or the edge against the screen floats it at that size
        // (docs/design/panel.md, Resizing a docked panel undocks it). Either
        // way its width is kept.
        if !floating, DockedFrame.staysDocked(panel.frame, in: screen.visibleFrame, left: edge == .left) {
            panel.setFrame(frame(on: screen, edge: edge), display: true)
        } else {
            floating = true
            keepBottomInReach(on: screen)
            lastPlace = panel.frame
        }
        UserDefaults.app.set(Double(panel.frame.width), forKey: Self.widthKey)
    }
}

/// A borderless panel that can still be key, for ⌘F search and the
/// keyboard, without activating the app (except in app mode).
private final class Panel: NSPanel {
    var keyHandler: (NSEvent) -> Bool = { _ in false }
    var cancelHandler: () -> Bool = { false }
    /// Edit › Copy, reaching the panel when no view takes it.
    var copyHandler: () -> Bool = { false }
    /// The list's plain keys: arrows, Space, 0–4, F, S and Return.
    var listKeyHandler: (NSEvent) -> Bool = { _ in false }
    /// ↓ in search's field, which hands the keyboard to the list.
    var searchDownHandler: () -> Bool = { false }
    /// App mode: a click brings the app forward, in case the window server
    /// still treats the panel as non-activating after its style changed.
    var activatesOnClick = false
    /// App mode: a click that brings the app forward, held until it's
    /// active. Activating mid-click cancelled SwiftUI's taps (a card, a
    /// row) and doubled the mouse-up, so the click is replayed whole once
    /// the app is active, with one mouse-up per mouse-down.
    private var held: [NSEvent] = []
    private var activation: NSObjectProtocol?
    /// A mouse-down was delivered and its mouse-up hasn't been: a mouse-up
    /// without one (the window server's doubled one) is dropped.
    private var pressed: Set<NSEvent.EventType> = []

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        #if DEBUG
        if Self.tracing, [.leftMouseDown, .leftMouseUp].contains(event.type) {
            NSLog("[windows] panel %@ #%ld active %@, at %@ in %@", event.type == .leftMouseDown ? "down" : "up", event.eventNumber, "\(NSApp.isActive)",
                  NSStringFromPoint(event.locationInWindow), NSStringFromSize(frame.size))
        }
        #endif
        if hold(event) { return }
        if !paired(event) { return }
        // Ahead of the views, so the scroll view doesn't take the arrows,
        // but never while search's field has the keyboard.
        if event.type == .keyDown, !(firstResponder is NSText), listKeyHandler(event) { return }
        // Ahead of the field editor, which would take ↓ to the line's end.
        if event.type == .keyDown, event.keyCode == 125, firstResponder is NSText,
           event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty, searchDownHandler() { return }
        super.sendEvent(event)
    }

    /// True when `event` is held: the mouse-down of a click that activates
    /// the app, or what follows it before the app is active.
    private func hold(_ event: NSEvent) -> Bool {
        let mouse: Set<NSEvent.EventType> = [.leftMouseDown, .leftMouseUp, .leftMouseDragged,
                                             .rightMouseDown, .rightMouseUp, .rightMouseDragged]
        guard mouse.contains(event.type) else { return false }
        if held.isEmpty {
            guard activatesOnClick, !NSApp.isActive, [.leftMouseDown, .rightMouseDown].contains(event.type) else { return false }
            held = [event]
            activation = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification,
                                                                object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.replay() }
            }
            NSApp.activate()
            // If the app isn't let forward, the click still lands.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.replay() }
            return true
        }
        // One mouse-up per mouse-down: the doubled one is dropped.
        let downs = held.count { [.leftMouseDown, .rightMouseDown].contains($0.type) }
        let ups = held.count { [.leftMouseUp, .rightMouseUp].contains($0.type) }
        if [.leftMouseUp, .rightMouseUp].contains(event.type), ups >= downs { return true }
        held.append(event)
        return true
    }

    private func replay() {
        if let activation { NotificationCenter.default.removeObserver(activation) }
        activation = nil
        let events = held
        held = []
        for event in events where paired(event) { super.sendEvent(event) }
    }

    /// Records a mouse-down, and says whether a mouse-up has one to pair with.
    private func paired(_ event: NSEvent) -> Bool {
        switch event.type {
        case .leftMouseDown: pressed.insert(.leftMouseUp)
        case .rightMouseDown: pressed.insert(.rightMouseUp)
        case .leftMouseUp, .rightMouseUp: return pressed.remove(event.type) != nil
        default: break
        }
        return true
    }

    #if DEBUG
    private static let tracing = CommandLine.arguments.contains("--trace-windows")
    #endif

    @objc func copy(_ sender: Any?) {
        if !copyHandler() { NSSound.beep() }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        keyHandler(event) || super.performKeyEquivalent(with: event)
    }

    override func cancelOperation(_ sender: Any?) {
        // Esc puts search away, or stops picking a focus. Otherwise it
        // leaves the panel open, since it's meant to stay while you work.
        _ = cancelHandler()
    }
}
