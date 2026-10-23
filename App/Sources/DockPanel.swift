import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The dockable panel: floating, non-activating (but see `appMode`), attached to the left or
/// right edge of a screen at its full height. Dragging it toward the other
/// edge docks it there. It slides in from its edge (Reduce Motion: fades in
/// place) and takes keys without pulling the app in front of your work.
@MainActor
final class DockPanel: NSObject, NSWindowDelegate {
    enum Edge: String { case left, right }

    private static let width: CGFloat = 380
    private static let gap: CGFloat = 8
    private static let edgeKey = "panel.edge"
    private static let widthKey = "panel.width"
    /// The panel's state kept across launches: its side, the tab and
    /// scopes, the focus prompts, open cards and offers. Folders, editor
    /// settings and the index aren't part of it.
    static let stateKeys = [edgeKey, widthKey] + PanelState.keys + TasksController.keys + ProjectLooks.keys
        + [ObsidianHint.key]
        + ClipboardController.keys + PostsController.stateKeys

    /// Clears the panel's state before it's built: `--reset-state`.
    static func forgetState() {
        for key in stateKeys { UserDefaults.app.removeObject(forKey: key) }
    }

    private let panel: Panel
    private let state = PanelState()
    private let tasks: TasksController
    private let posts: PostsController
    private let clipboard: ClipboardController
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
            state.floating = floating
            updateLevel()
        }
    }
    /// A drag in progress, watched until the button comes up.
    private var dragWatch: Timer?
    /// How close to an edge a drop has to be to dock there.
    private static let snapDistance: CGFloat = 40

    init(library: Library, opener: Opener) {
        tasks = TasksController(library: library, opener: opener)
        posts = PostsController(library: library, opener: opener, tasks: tasks)
        clipboard = ClipboardController(library: library)
        // The Clipboard tab's scopes: the projects, then the sites on Posts
        // that aren't projects, so a site's copies have somewhere to show.
        clipboard.scopes = { [tasks, posts] in
            guard let snapshot = tasks.library.snapshot else { return [] }
            let projects: [(name: String, place: RootPath)] = TaskList.scopes(in: snapshot).compactMap { entry in
                if case .project(let ref) = entry.scope { (entry.name, ref) } else { nil }
            }
            let names = Set(projects.map(\.name)), places = Set(projects.map(\.place))
            return projects + posts.scopeSites.filter { !places.contains($0.ref) }.map { site in
                (names.contains(site.name) ? "\(site.name) (site)" : site.name, site.ref)
            }
        }
        // The width you last dragged it to, never narrower than the default.
        let width = max(UserDefaults.app.double(forKey: Self.widthKey), Self.width)
        panel = Panel(contentRect: NSRect(x: 0, y: 0, width: width, height: 600),
                      styleMask: [.borderless, .resizable], backing: .buffered, defer: true)
        super.init()
        // A copy belongs to the place in view when it's noticed: the project
        // on Tasks, the site (or the post's site) on Posts, or the Clipboard
        // tab's own scope. Today, All tasks, All sites and All copies give none,
        // and so does a closed panel, where only a tag places a copy.
        clipboard.currentProject = { [weak self, state, tasks, posts, clipboard] in
            guard self?.isShown == true else { return nil }
            let scope = state.scope(of: state.tab)
            let place: RootPath? = switch state.tab {
            case .tasks:
                if case .project(let ref)? = tasks.scope(named: scope) { ref } else { nil }
            case .posts: scope == posts.detailScope ? posts.detailPost?.site.ref : posts.site(named: scope)?.ref
            case .clipboard: clipboard.place(named: scope)
            }
            guard let place, clipboard.scopes().contains(where: { $0.place == place }) else { return nil }
            return place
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
        // Docked, it floats over other apps' windows, since a docked panel
        // that's covered has failed. Let go, it floats only with Keep panel
        // in front, and otherwise is covered like any window you leave open.
        updateLevel()
        panel.hidesOnDeactivate = false
        // It follows you across desktops, and into full-screen apps' Spaces
        // too unless Show over full-screen apps is off.
        joinEveryDesktop()
        // Sleep or a display change can leave it tied to one desktop, so
        // it's told again (BUGS.md, the menu bar icon on every desktop).
        for (center, name) in [(NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification),
                               (NotificationCenter.default, NSApplication.didChangeScreenParametersNotification)] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.joinEveryDesktop() }
            }
        }
        traceSpaceChanges()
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
        panel.cancelHandler = { [state, tasks] in state.returnToSearchField() || state.endSearch() || tasks.stopAdding() || tasks.cancelFocus() || tasks.cancelPicking() || tasks.clearSelection()
            || tasks.closeCard() }
        panel.listKeyHandler = { [state, tasks, posts] event in
            // F on Posts: the expanded post, or the one in detail, becomes
            // the focus, or stops being it.
            if state.tab == .posts {
                let detail = state.scope(of: .posts) == posts.detailScope ? posts.detailPost?.post.file : nil
                guard event.charactersIgnoringModifiers?.lowercased() == "f",
                      event.modifierFlags.intersection([.command, .option, .control]).isEmpty,
                      let file = posts.expanded ?? detail else { return false }
                posts.toggleFocus(file)
                return true
            }
            // The board isn't a list of items.
            guard state.tab == .tasks, state.scope(of: .tasks) != PanelState.allProjects,
                  let key = TasksController.ListKey(event),
                  let list = tasks.list(tasks.scope(named: state.scope(of: .tasks)) ?? .today,
                                        tasks: state.showsTasks, ideas: state.showsIdeas,
                                        search: SearchQuery(state.query), files: state.fileChoice) else { return false }
            return tasks.press(key, in: list)
        }
        panel.searchDownHandler = { [state] in state.searchFocused && state.enterList() }
        state.enterList = { [state, tasks] in
            guard state.tab == .tasks, state.scope(of: .tasks) != PanelState.allProjects,
                  let list = tasks.list(tasks.scope(named: state.scope(of: .tasks)) ?? .today,
                                        tasks: state.showsTasks, ideas: state.showsIdeas,
                                        search: SearchQuery(state.query), files: state.fileChoice) else { return false }
            state.leaveSearchField()
            if tasks.selection(in: list) == nil { _ = tasks.press(.down, in: list) }
            return true
        }
        state.moreScopes = { [tasks, posts, clipboard] tab in
            switch tab {
            case .tasks: tasks.scopeNames
            case .posts: posts.scopeNames
            case .clipboard: clipboard.scopes().map(\.name)
            }
        }
        state.scopeImage = { [state, tasks, posts] name in
            state.tab == .posts && name == posts.detailScope ? NSImage(systemSymbolName: "doc.text", accessibilityDescription: nil)
                : tasks.healthImage(scope: name)
        }
        state.postsBack = { [posts] in posts.back(from: $0) }
        state.detailSite = { [posts] in $0 == posts.detailScope ? posts.detailPost?.site.name : nil }
        state.quietScopes = { [tasks, posts] tab in
            guard Preferences.shared.quietMode else { return [] }
            switch tab {
            case .tasks, .clipboard: return tasks.quietScopeNames
            case .posts: return posts.quietSiteNames
            }
        }
        state.hasFile = { [state, tasks] file in
            guard let snapshot = tasks.library.snapshot else { return false }
            return TaskList.has(file, in: snapshot, scope: tasks.scope(named: state.scope(of: .tasks)) ?? .today)
        }
        state.placeOf = { [tasks, posts, clipboard] tab, name in
            switch tab {
            case .tasks:
                guard case .project(let ref)? = tasks.scope(named: name) else { return nil }
                return ref
            case .clipboard: return clipboard.place(named: name)
            case .posts: return name == posts.detailScope ? posts.detailPost?.site.ref : posts.site(named: name)?.ref
            }
        }
        state.scopeAt = { [tasks, posts, clipboard] tab, ref in
            switch tab {
            case .tasks: return tasks.scopeName(.project(ref))
            case .clipboard: return clipboard.scopes().first { $0.place == ref }?.name
            case .posts: return posts.scopeSites.first { $0.ref == ref }?.name
            }
        }
        state.scopeDepths = { [state, tasks, posts] in state.tab == .posts ? posts.scopeDepths() : tasks.scopeDepths() }
        state.scopeMenu = { [state, tasks, posts] name in
            switch state.tab {
            case .tasks: tasks.projectMenu(scope: name)
            case .posts: posts.siteMenu(scope: name, state: state)
            case .clipboard: tasks.projectMenu(scope: name)
            }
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
        state.undo = { [state, tasks, posts, clipboard] in
            // On Clipboard, a clear or removal comes back first.
            if state.tab == .clipboard, clipboard.undo() { return }
            if state.tab == .posts {
                return posts.undo(visible: posts.visiblePosts(scope: state.scope(of: .posts), query: state.query),
                                  undid: tasks.undid, elsewhere: elsewhere)
            }
            // Other tabs show only Today's card.
            let onList = state.tab == .tasks && state.scope(of: .tasks) != PanelState.allProjects
            let scope = onList ? tasks.scope(named: state.scope(of: .tasks)) ?? .today : .today
            let search = onList ? SearchQuery(state.query) : SearchQuery("")
            // The list in view holds while the undo is read back, so a row it
            // reopens can pause before it moves.
            let files = onList ? state.fileChoice : nil
            let shown = onList ? tasks.list(scope, tasks: state.showsTasks, ideas: state.showsIdeas, search: search, files: files)
                .map(tasks.displayed) : nil
            tasks.undo(visible: tasks.visibleRows(in: scope, cardOnly: !onList, tasks: state.showsTasks, ideas: state.showsIdeas,
                                                  search: search, files: files),
                       shown: shown, elsewhere: elsewhere)
        }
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

    /// Waiting for the app to come forward with the panel non-activating.
    private var awaitingActivation: NSObjectProtocol?

    /// Makes the panel key now by making the app active. macOS may decline,
    /// as it did once for the menu bar mark (BUGS.md, 0.75.3): then, until
    /// the app is active, the panel is non-activating, which can be key
    /// without it, and the refusal is logged (`[windows]`), so it's seen
    /// rather than worked around quietly.
    private func takeKeyboard() {
        activate()
        if !NSApp.isActive {
            // Activation lands a moment later; still not by then, it was refused.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if !NSApp.isActive { NSLog("[windows] activation refused: the panel is key without the app active") }
            }
            // `--fixed-spaces` never changes the style mask.
            guard !Self.fixedSpaces else { return }
            panel.styleMask.insert(.nonactivatingPanel)
            if awaitingActivation == nil {
                awaitingActivation = NotificationCenter.default.addObserver(
                    forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.restoreActivation() }
                }
            }
        }
    }

    /// The panel as it should be: activating.
    private func restoreActivation() {
        if let awaitingActivation { NotificationCenter.default.removeObserver(awaitingActivation) }
        awaitingActivation = nil
        panel.styleMask.remove(.nonactivatingPanel)
    }

    /// The panel's level: floating while docked, and while let go only
    /// with Settings › General › Keep panel in front. Set again on every
    /// dock and drop.
    func updateLevel() {
        let on = !floating || Preferences.shared.keepPanelInFront
        panel.level = on ? .floating : .normal
        panel.isFloatingPanel = on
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

    /// Squash Done in the scope ("Squash Done in Today"), after Hide Panel,
    /// greyed out when nothing in view is finished.
    private func addListItems(to menu: NSMenu) {
        if state.tab == .clipboard {
            // The list in view: a project scope's copies, or all of them.
            let project: RootPath? = if case .project(let ref)? = tasks.scope(named: state.scope(of: .clipboard)) { ref } else { nil }
            let clear = ClosureMenuItem(title: "Clear Clipboard History") { [clipboard] in clipboard.clear(in: project) }
            clear.isEnabled = !clipboard.entries(in: project).isEmpty
            menu.autoenablesItems = false
            let at = menu.items.firstIndex(where: \.isSeparatorItem).map { $0 + 1 } ?? 0
            menu.insertItem(clear, at: at)
            menu.insertItem(.separator(), at: at + 1)
            return
        }
        guard state.tab == .tasks, state.scope(of: .tasks) != PanelState.allProjects else { return }
        let scope = tasks.scope(named: state.scope(of: .tasks)) ?? .today
        let finished = tasks.list(scope, tasks: state.showsTasks, ideas: state.showsIdeas,
                                  search: SearchQuery(state.query), files: state.fileChoice)?.finished ?? []
        let squash = ClosureMenuItem(title: "Squash Done in \(state.scope(of: .tasks))") { [tasks] in tasks.squash(finished) }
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
        if panel.isVisible, let screen = panel.screen {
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
        guard case .project(let ref)? = tasks.scope(named: state.scope(of: .tasks)) else { return nil }
        return ref.root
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
    func toggleHere() {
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
    /// desktop makes the panel count as visible on all of them, even a
    /// full-screen app's (with Show over full-screen apps off, it's ordered
    /// out there), and another display's.
    private var isHere: Bool {
        panel.isVisible && panel.isOnActiveSpace && panel.screen == Self.screenUnderPointer
    }

    private static var screenUnderPointer: NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }

    /// Every desktop, plus full-screen apps' Spaces with Settings › General ›
    /// Show over full-screen apps on.
    private var everyDesktop: NSWindow.CollectionBehavior {
        Preferences.shared.showOverFullScreen ? [.canJoinAllSpaces, .fullScreenAuxiliary] : [.canJoinAllSpaces]
    }

    /// Sets the Spaces behaviour afresh: setting the same value again
    /// doesn't reach the window server, so it's cleared first.
    func joinEveryDesktop() {
        if Self.fixedSpaces {
            // Set once, at launch, and left to macOS from then on.
            guard !spacesFixed else { return }
            spacesFixed = true
            panel.collectionBehavior = everyDesktop
            return
        }
        panel.collectionBehavior = []
        panel.collectionBehavior = everyDesktop
        followFullScreen()
    }

    /// Debug's `--fixed-spaces`: the Spaces behaviour is set once at launch,
    /// from Show over full-screen apps, the panel is never non-activating,
    /// and Space changes are left to macOS (no ordering out or back), to
    /// tell whether it keeps the panel off full-screen Spaces by itself.
    #if DEBUG
    static let fixedSpaces = CommandLine.arguments.contains("--fixed-spaces")
    #else
    static let fixedSpaces = false
    #endif
    private var spacesFixed = false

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
                    NSLog("[windows] Space change, %.1f s on: visible %d, on active Space %d, full-screen app %d, out for full screen %d, fixed spaces %d",
                          delay, panel.isVisible ? 1 : 0, panel.isOnActiveSpace ? 1 : 0,
                          Self.fullScreenAppInFront(on: panel.screen ?? Self.screenUnderPointer) ? 1 : 0,
                          self?.outForFullScreen == true ? 1 : 0, Self.fixedSpaces ? 1 : 0)
                }
            }
        }
        #endif
    }

    /// Ordered out on a full-screen app's Space, to come back on the next
    /// desktop. Showing or hiding the panel forgets it.
    private var outForFullScreen = false
    private var spaceChange: NSObjectProtocol?

    /// With Show over full-screen apps off: `.canJoinAllSpaces` alone still
    /// lets the panel onto a full-screen app's Space on macOS 26, so it's
    /// ordered out when one becomes active, and back when you leave.
    private func followFullScreen() {
        if Preferences.shared.showOverFullScreen {
            if let spaceChange { NSWorkspace.shared.notificationCenter.removeObserver(spaceChange) }
            spaceChange = nil
            spaceWatch?.cancel()
            if outForFullScreen {
                outForFullScreen = false
                panel.orderFrontRegardless()
            }
            return
        }
        guard spaceChange == nil else { return }
        spaceChange = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.watchSpaceChange() }
        }
    }

    private var spaceWatch: Task<Void, Never>?

    /// The window list catches up with a Space change only as the slide
    /// between Spaces runs, and the panel slides in with it. So it's read
    /// every 50 ms for 1.2 s, and the panel goes out the moment a full-screen
    /// app shows; it comes back only once the slide is over, so a pass
    /// through a desktop between two full-screen apps doesn't flash it, and
    /// a misreading mid-slide is put right at the end.
    private func watchSpaceChange() {
        spaceWatch?.cancel()
        spaceWatch = Task { @MainActor [weak self] in
            let start = ContinuousClock.now
            while ContinuousClock.now - start < .milliseconds(1200) {
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled, let self else { return }
                self.stepAroundFullScreen(comingBack: false)
            }
            guard !Task.isCancelled else { return }
            self?.stepAroundFullScreen(comingBack: true)
        }
    }

    /// Orders the panel out over a full-screen app, and, with `comingBack`,
    /// back in once there's none.
    private func stepAroundFullScreen(comingBack: Bool) {
        guard !Preferences.shared.showOverFullScreen else { return }
        let fullScreen = Self.fullScreenAppInFront(on: panel.screen ?? Self.screenUnderPointer)
        #if DEBUG
        if CommandLine.arguments.contains("--trace-windows"), (fullScreen && panel.isVisible) || comingBack {
            NSLog("[windows] space change: full-screen app %d, visible %d, out for full screen %d",
                  fullScreen ? 1 : 0, panel.isVisible ? 1 : 0, outForFullScreen ? 1 : 0)
        }
        #endif
        if fullScreen, panel.isVisible {
            outForFullScreen = true
            panel.orderOut(nil)
        } else if !fullScreen, outForFullScreen, comingBack {
            outForFullScreen = false
            panel.orderFrontRegardless()
        }
    }

    /// A full-screen app's Space is showing on `screen`: Finder's desktop
    /// window isn't on it, and another app's window spans it from the menu
    /// bar down. A full-screen window sits below a notch (1728×1084 of
    /// 1728×1117), so it's no bigger than a zoomed one; the missing desktop
    /// tells them apart.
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
        let desktop = list.contains { info in
            info[kCGWindowOwnerName as String] as? String == "Finder"
                && info[kCGWindowLayer as String] as? Int == desktopIcons
                && bounds(info) == frame
        }
        guard !desktop else { return false }
        return list.contains { info in
            guard info[kCGWindowLayer as String] as? Int == 0,
                  info[kCGWindowOwnerPID as String] as? Int != ours,
                  let rect = bounds(info) else { return false }
            return rect.minX == frame.minX && rect.width == frame.width
                && rect.maxY == frame.maxY && rect.height >= screen.visibleFrame.height
        }
    }

    /// Brings a covered panel back over other apps' windows, without
    /// activating the app unless it's in app mode.
    func bringForward() {
        takeKeyboard()
        panel.orderFrontRegardless()
        panel.makeKey()
        traceKey("bring forward")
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
        outForFullScreen = false
        guard !isHere else { return bringForward() }
        guard let screen = Self.screenUnderPointer else { return }
        broughtForward = false
        if panel.isVisible {
            panel.orderOut(nil)
            joinEveryDesktop()
        }
        floating = false
        let docked = frame(on: screen, edge: edge)
        takeKeyboard()
        panel.makeKeyAndOrderFront(nil)
        // Over the frontmost app's windows, though the app isn't active.
        panel.orderFrontRegardless()
        animate(to: docked, from: offscreen(docked, on: screen), appearing: true)
        traceKey("show")
    }

    /// The menu bar's View menu: opens the panel at `tab`.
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
        state.tab = .tasks
        defer { if showing { show() } }
        let library = tasks.library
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
        NSApp.activate()
    }

    /// Putting the panel away hands the keyboard back to the app you came
    /// from, unless one of ours (Settings, About) is still up.
    private func stepAside() {
        guard NSApp.isActive,
              !NSApp.windows.contains(where: { $0 !== panel && $0.isVisible && $0.styleMask.contains(.titled) })
        else { return }
        NSApp.hide(nil)
    }

    func hide() {
        // Leaving the panel is leaving the view: finished rows go.
        state.leaveView()
        clipboard.stop()
        broughtForward = false
        outForFullScreen = false
        restoreActivation()
        guard panel.isVisible, let screen = panel.screen else {
            panel.orderOut(nil)
            return stepAside()
        }
        animate(to: offscreen(panel.frame, on: screen), from: panel.frame, appearing: false)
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

    /// `--tab <name>`: the open tab at launch, by its title.
    func pick(tab: String) {
        if let tab = PanelState.Tab.allCases.first(where: { $0.title.lowercased() == tab.lowercased() }) { state.tab = tab }
    }

    /// Never shown: it's laid out at its docked size and drawn off screen,
    /// so a test run doesn't take the screen or the keyboard.
    /// `scopeMenu` draws the open tab's scope menu instead of the panel.
    func snapshot(to path: String, searching: Bool, scopeMenu: Bool = false, done: @escaping () -> Void = {}) {
        if let screen = NSScreen.main { panel.setFrame(frame(on: screen, edge: edge), display: false) }
        #if DEBUG
        WindowButtons.drawnActive = true
        #endif
        panel.contentView?.layoutSubtreeIfNeeded()
        if searching {
            _ = state.startSearch()
            // `--query <text>`: what's typed in it.
            let args = CommandLine.arguments
            if let at = args.firstIndex(of: "--query"), at + 1 < args.count { state.query = args[at + 1] }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [panel, state] in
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
        sites.forEach(posts.startPreview)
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
    func openFirstRound() {
        guard let file = tasks.library.snapshot?.items.first(where: { $0.item.testState != nil })?.file else { return }
        tasks.openRound(file)
    }

    /// box does, then waits for the "what's next" offer (5 s at most), so
    /// a snapshot can show it. It writes to whatever folder holds the
    /// focus: use it on the demo world.
    func finishFocus(then: @escaping () -> Void) {
        let scope = tasks.scope(named: state.scope(of: .tasks)) ?? .today
        func list() -> TaskList? { tasks.list(scope, tasks: state.showsTasks, ideas: state.showsIdeas) }
        guard let shown = list(), let focus = shown.focus else {
            FileHandle.standardError.write(Data("--finish-focus: no focus in \(state.scope(of: .tasks))\n".utf8))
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

    private func frame(on screen: NSScreen, edge: Edge) -> NSRect {
        let visible = screen.visibleFrame.insetBy(dx: Self.gap, dy: Self.gap)
        #if DEBUG
        if let size = Self.fixedSize {
            let x = edge == .left ? visible.minX : visible.maxX - size.width
            return NSRect(x: x, y: visible.maxY - size.height, width: size.width, height: size.height)
        }
        #endif
        let width = min(max(panel.frame.width, Self.width), visible.width)
        let x = edge == .left ? visible.minX : visible.maxX - width
        return NSRect(x: x, y: visible.minY, width: width, height: visible.height)
    }

    private func offscreen(_ frame: NSRect, on screen: NSScreen) -> NSRect {
        var away = frame
        away.origin.x = edge == .left ? screen.frame.minX - frame.width : screen.frame.maxX
        return away
    }

    private func animate(to target: NSRect, from start: NSRect, appearing: Bool) {
        let reduceMotion = Preferences.shared.reducesMotion
        moving = true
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
                self.moving = false
                if !appearing {
                    self.panel.orderOut(nil)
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
        let visible = screen.visibleFrame
        let near: Edge? = if panel.frame.minX - visible.minX <= Self.snapDistance { .left }
                          else if visible.maxX - panel.frame.maxX <= Self.snapDistance { .right }
                          else { nil }
        guard let near else {
            floating = true
            return
        }
        floating = false
        edge = near
        moving = true
        panel.setFrame(frame(on: screen, edge: edge), display: true, animate: true)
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
        if floating, fullHeight {
            target.origin.y = visible.minY
            target.size.height = visible.height
        } else if floating {
            edge = panel.frame.midX < visible.midX ? .left : .right
            floating = false
            target = frame(on: screen, edge: edge)
        } else {
            // Clear of the edge's snap distance, so it reads as let go.
            let inset = Self.snapDistance + 24
            target.size.height = (visible.height * 2 / 3).rounded()
            target.origin.y = visible.midY - target.height / 2
            target.origin.x = edge == .left ? visible.minX + inset : visible.maxX - inset - target.width
            floating = true
        }
        moving = true
        panel.setFrame(target, display: true, animate: !Preferences.shared.reducesMotion)
        moving = false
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
        guard let screen = panel.screen else { return }
        // A floating panel keeps its place; only its width is kept.
        if !floating { panel.setFrame(frame(on: screen, edge: edge), display: true) }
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
            NSLog("[windows] panel %@ #%ld active %@", event.type == .leftMouseDown ? "down" : "up", event.eventNumber, "\(NSApp.isActive)")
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
