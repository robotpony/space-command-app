import AppKit
import SpaceCommandCore
import SwiftUI

/// A menu bar app at launch (`LSUIElement`), which becomes a regular app,
/// in the Dock and ⌘-Tab with its own menus, when Settings › General says so
/// (app mode). The menu bar item is the way in either way, so the app is
/// AppKit at the top, with SwiftUI inside its windows.
@main
enum SpaceCommandApp {
    static func main() {
        MainActor.assumeIsolated {
            let app = NSApplication.shared
            // An offscreen run (--snapshot, --search-bench) may never become
            // the active app, so it can't take focus from what you're typing
            // in: set before anything launches or draws (BUGS.md, T144).
            if AppDelegate.offscreenRun { app.setActivationPolicy(.prohibited) }
            let delegate = AppDelegate()
            app.delegate = delegate
            app.run()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: StatusItemController?
    private let updates = Updates()
    private let library = Library()
    private let services = ClipboardServices()
    private lazy var panel = DockPanel(library: library, opener: opener)
    private lazy var settings = SettingsWindow(library: library, updates: updates,
                                               sites: { [unowned self] in panel.sites },
                                               resetPanel: { [unowned self] in panel.resetState() },
                                               folderInView: { [unowned self] in panel.folderInView },
                                               openAt: { [unowned self] file, line in opener.open(file, root: nil, line: line) })
    private lazy var opener = Opener(library: library)
    private var appKeys: Any?
    /// SIGTERM (a plain `kill`, as tools/debug.sh sends) quits as ⌘Q does,
    /// so running previews are stopped rather than left orphaned.
    private var terminateSignal: DispatchSourceSignal?
    private var menu: AppMenu?
    private lazy var about = WindowPresenter(title: "About Space Command", transient: true) { AboutView() }
    private let welcomeFlow = WelcomeFlow()
    private lazy var welcome: WindowPresenter<WelcomeView> = WindowPresenter(title: "Welcome to Space Command", bare: true) { [unowned self] in
        WelcomeView(flow: welcomeFlow, library: library,
                    showSettings: { [unowned self] in settings.show($0) },
                    finish: { [unowned self] in
                        welcome.close()
                        panel.show()
                    },
                    close: { [unowned self] in welcome.close() })
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        // From the run loop, not inside this main-queue block: terminate
        // waits for the index and servers in a nested run loop, and the
        // MainActor work that ends that wait runs on the main queue, which
        // can't run while this block does.
        source.setEventHandler { RunLoop.main.perform { NSApp.terminate(nil) } }
        source.resume()
        terminateSignal = source
        // Before anything else: a second copy hands over to the running one.
        SingleCopy.claim { [self] in
            launch()
            launched = true
            // Links that came while this copy was deciding whether to run.
            let waiting = waitingURLs
            waitingURLs = []
            application(NSApp, open: waiting)
        }
    }

    private func launch() {
        // Before anything reads what they clear. --reset-all is the only
        // one that touches folders and editor settings, and is never implied.
        var forgettingFolders = false
        // Preview servers a crash left running.
        ServerProcesses.sweep()
        #if DEBUG
        let resetAll = CommandLine.arguments.contains("--reset-all")
        if resetAll || CommandLine.arguments.contains("--reset-state") { DockPanel.forgetState() }
        if resetAll {
            for key in Preferences.editorKeys + Preferences.folderKeys + PostsController.keys + Tour.keys + TasksController.keptKeys + ProjectLooks.keys { UserDefaults.app.removeObject(forKey: key) }
            forgettingFolders = true
        }
        #endif
        let prefs = Preferences.shared
        prefs.applyAppearance()
        // The clipboard transforms outside the panel: Services and hotkeys.
        NSApp.servicesProvider = services
        NSUpdateDynamicServices()
        // The panel's hotkey hides it when it's in front, and otherwise
        // shows it or brings it back over other windows.
        HotKeys.shared.togglePanel = { [unowned self] in panel.toggleHere() }
        HotKeys.shared.start()
        prefs.onIndexSettingsChange = { [library] in library.update($0) }
        prefs.onPanelLevelChange = { [unowned self] in panel.updateLevel() }
        prefs.onDockingChange = { [unowned self] in panel.dockingChanged() }
        Tour.shared.library = library
        library.start(settings: prefs.indexSettings, forgettingFolders: forgettingFolders)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didMountNotification, object: nil,
                                                          queue: .main) { [library] _ in
            MainActor.assumeIsolated { library.retryUnavailable() }
        }
        let menu = AppMenu(showPanel: { [unowned self] in panel.show() },
                           showAbout: { [unowned self] in about.show() },
                           showSettings: { [unowned self] in settings.show() })
        self.menu = menu
        appKeys = menu.appKeys()
        applyAppMode(prefs.showInDock)
        prefs.onShowInDockChange = { [unowned self] in applyAppMode($0) }
        panel.appMenu = { [unowned self] in menu.make(hidePanel: { self.panel.hide() }) }
        // The header's mark toggles About, as a popover's button does.
        panel.showAbout = { [unowned self] in about.toggle() }
        panel.showSettings = { [unowned self] in settings.show(.folders) }
        panel.showSettingsTab = { [unowned self] in settings.show($0) }
        panel.showSiteSettings = { [unowned self] in settings.show(site: $0) }
        // An offscreen run (--snapshot, --search-bench) puts no mark in the
        // menu bar, so it can't be mistaken for the copy in use.
        if !Self.offscreenRun {
            statusItem = StatusItemController(menu: menu, panelClick: { [unowned self] in
                // Shown here and uncovered hides it; covered, it comes forward;
                // anywhere else, it comes here.
                panel.toggleHere(fromMark: true)
            })
            statusItem?.p0Items = { [unowned self] in panel.p0MenuItems() }
        }
        // A Terracotta dot beside the mark while any open #p0 exists
        // (docs/architecture.md, UI surface): the signal, without notifications.
        statusItem?.quiet = prefs.quietMode
        statusItem?.dotAllowed = prefs.menuBarDot
        prefs.onQuietModeChange = { [unowned self] in statusItem?.quiet = $0 }
        prefs.onMenuBarDotChange = { [unowned self] in statusItem?.dotAllowed = $0 }
        // Hidden needs another way in; with none left since, it comes back.
        prefs.checkMenuBarIcon()
        statusItem?.look = prefs.menuBarIcon
        statusItem?.appMode = prefs.showInDock
        prefs.onMenuBarIconChange = { [unowned self] in statusItem?.look = $0 }
        library.onRefresh = { [unowned self] snapshot in
            // A site's preview stops when its folder goes, or it's no longer a site.
            HugoPreview.shared.keep(only: Set(snapshot.sites.map { library.folder(of: $0.ref) }))
            // Tasks and bugs only: a #p0 idea shows on Today's p0 card, not
            // the dot. Tags left out of the tooltip, which names the item.
            statusItem?.p0 = TasksController.p0(in: snapshot).filter { [.todo, .bug].contains($0.item.kind) }.map { indexed in
                indexed.item.displayText.split(separator: " ").filter { !$0.hasPrefix("#") }.joined(separator: " ")
            }
        }
        SingleCopy.answer { [unowned self] in panel.show() }
        // Sparkle keeps its state in the app's own defaults, even on a
        // --store run, so an offscreen run never starts it, and its first-run
        // ask can't come up behind a snapshot.
        if !Self.offscreenRun { updates.start() }
        offerWelcome()
        adoptSharedPreview()
        // Reopen where you left it: shown or hidden, floating or docked, and
        // where it was, as at the last quit (question 74). Shown as a click
        // on the mark shows it.
        if prefs.reopenWhereLeft, !Self.offscreenRun {
            panel.restorePlace()
            if panel.wasShown { panel.show() }
        }
        #if DEBUG
        // Each --grant adds a folder; it can be given more than once.
        let args = CommandLine.arguments
        let grants = args.indices.filter { args[$0] == "--grant" && $0 + 1 < args.count }.map { URL(filePath: args[$0 + 1]) }
        if !grants.isEmpty { library.add(grants, opening: false) }
        // `--treat-blog <folder>` (with --store only): Treat as Blog on that
        // folder in the test index, for --snapshot; can be given more than once.
        if args.contains("--store") {
            for at in args.indices where args[at] == "--treat-blog" && at + 1 < args.count {
                library.debugTreatAsBlog(URL(filePath: args[at + 1]))
            }
        }
        // The copy log is gone (Debug only, 0.170.6 to 0.171.6): its file
        // beside the index goes too, and a test run's beside its store.
        let store = Library.storeURL
        for log in [store.deletingLastPathComponent().appending(path: "clipboard-log.jsonl"),
                    store.deletingPathExtension().appendingPathExtension("clipboard-log.jsonl")] {
            try? FileManager.default.removeItem(at: log)
        }
        // --mark-png <png>: the menu bar mark's looks, with and without the
        // dot, on a light and a dark bar, at 4×, then quits.
        if let flag = args.firstIndex(of: "--mark-png"), flag + 1 < args.count {
            MenuBarMark.writeSheet(to: URL(filePath: args[flag + 1]))
            exit(0)
        }
        if let flag = CommandLine.arguments.firstIndex(of: "--resolve"), flag + 1 < CommandLine.arguments.count {
            let file = URL(filePath: CommandLine.arguments[flag + 1])
            for choice in opener.resolve(file, root: nil) {
                print(choice.editor?.name ?? "System default", "·", choice.reason)
            }
            exit(0)
        }
        if let flag = CommandLine.arguments.firstIndex(of: "--open"), flag + 1 < CommandLine.arguments.count {
            let (path, line) = Self.pathAndLine(CommandLine.arguments[flag + 1])
            opener.open(URL(filePath: path), root: nil, line: line)
        }
        // `--increase-contrast`: draws as Increase Contrast does, for `--snapshot`.
        if args.contains("--increase-contrast") { Palette.forcesContrast = true }
        if CommandLine.arguments.contains("--dark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
        if CommandLine.arguments.contains("--light") { NSApp.appearance = NSAppearance(named: .aqua) }
        if let flag = CommandLine.arguments.firstIndex(of: "--tab"), flag + 1 < CommandLine.arguments.count {
            panel.pick(tab: CommandLine.arguments[flag + 1])
        }
        if let flag = CommandLine.arguments.firstIndex(of: "--scope"), flag + 1 < CommandLine.arguments.count {
            panel.pick(scope: CommandLine.arguments[flag + 1])
        }
        if let flag = CommandLine.arguments.firstIndex(of: "--show-file"), flag + 1 < CommandLine.arguments.count {
            panel.pick(file: CommandLine.arguments[flag + 1])
        }
        if let flag = CommandLine.arguments.firstIndex(of: "--show"), flag + 1 < CommandLine.arguments.count {
            panel.pick(show: CommandLine.arguments[flag + 1])
        }
        if CommandLine.arguments.contains("--hide-bar") { panel.hideBar() }
        if CommandLine.arguments.contains("--show-panel") { panel.show() }
        if CommandLine.arguments.contains("--show-about") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { menu.showAbout() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                NSLog("[windows] active %d", NSApp.isActive ? 1 : 0)
                for window in NSApp.windows {
                    NSLog("[windows] %@ '%@' visible %d key %d frame %@", String(describing: type(of: window)), window.title,
                          window.isVisible ? 1 : 0, window.isKeyWindow ? 1 : 0, NSStringFromRect(window.frame))
                }
            }
        }
        if CommandLine.arguments.contains("--trace-windows") {
            for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification,
                         NSMenu.didBeginTrackingNotification, NSMenu.didEndTrackingNotification] {
                NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                    NSLog("[windows] %@", name.rawValue)
                }
            }
            NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification,
                                                              object: nil, queue: .main) { _ in
                NSLog("[windows] active Space changed")
            }
            for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification, NSWindow.willCloseNotification] {
                NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { note in
                    let window = note.object as? NSWindow
                    NSLog("[windows] %@ %@ %@ %@ mouse %@", name.rawValue, window.map { String(describing: type(of: $0)) } ?? "nil", window?.title ?? "", NSStringFromRect(window?.frame ?? .zero), NSStringFromPoint(NSEvent.mouseLocation))
                }
            }
        }
        if let flag = args.firstIndex(of: "--search-bench"), flag + 1 < args.count {
            // `--search-bench <q1,q2,…> [--bench-runs n]`: times each query typed into search, then quits.
            let runs = args.firstIndex(of: "--bench-runs").flatMap { $0 + 1 < args.count ? Int(args[$0 + 1]) : nil } ?? 3
            waitForFirstScan { [panel] in
                panel.benchSearch(args[flag + 1].components(separatedBy: ","), repeat: runs) { Self.quitAfterSnapshot() }
            }
        } else if let flag = CommandLine.arguments.firstIndex(of: "--snapshot"), flag + 1 < CommandLine.arguments.count,
           let step = args.firstIndex(of: "--welcome").flatMap({ $0 + 1 < args.count ? WelcomeFlow.Step(rawValue: args[$0 + 1]) : nil }) {
            // `--welcome <step>`: the welcome at that step, with the --grant
            // folders as its choice, once they're scanned.
            welcomeFlow.folders = grants
            welcomeFlow.tourFolder = grants.first
            welcomeFlow.step = step
            welcomeFlow.drawsScanning = args.contains("--scanning")
            waitForFirstScan { [self] in
                welcome.snapshot(to: CommandLine.arguments[flag + 1]) { Self.quitAfterSnapshot() }
            }
        } else if let flag = CommandLine.arguments.firstIndex(of: "--snapshot"), flag + 1 < CommandLine.arguments.count,
           CommandLine.arguments.contains("--about") {
            about.snapshot(to: CommandLine.arguments[flag + 1]) { Self.quitAfterSnapshot() }
        } else if let flag = CommandLine.arguments.firstIndex(of: "--snapshot"), flag + 1 < CommandLine.arguments.count,
                  let tab = CommandLine.arguments.firstIndex(of: "--settings").flatMap({ $0 + 1 < CommandLine.arguments.count
                      ? SettingsTab(rawValue: CommandLine.arguments[$0 + 1]) : nil }) {
            if CommandLine.arguments.contains("--add-format") {
                settings.snapshotAddFormat(to: CommandLine.arguments[flag + 1]) { Self.quitAfterSnapshot() }
            } else {
                // After the first scan, so Settings › Sites lists its sites.
                waitForFirstScan { [settings] in
                    settings.snapshot(tab, to: CommandLine.arguments[flag + 1]) { Self.quitAfterSnapshot() }
                }
            }
        } else if let flag = CommandLine.arguments.firstIndex(of: "--snapshot"), flag + 1 < CommandLine.arguments.count {
            // Waits for the first scan of a --grant folder, then quits once it's drawn.
            waitForFirstScan { [panel, library] in
                let draw = {
                    panel.snapshot(to: CommandLine.arguments[flag + 1], searching: CommandLine.arguments.contains("--search"),
                                   scopeMenu: CommandLine.arguments.contains("--scope-menu")) {
                        Self.quitAfterSnapshot()
                    }
                }
                // `--reveal <url>`: a spacecommand:// link, as the plugin sends it.
                let args = CommandLine.arguments
                if let at = args.firstIndex(of: "--reveal"), at + 1 < args.count, let url = URL(string: args[at + 1]),
                   let link = ObsidianLink.reveal(url) {
                    panel.reveal(link, showing: false)
                    return DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: draw)
                }
                // `--toggle-phase <name>`: opens or folds that plan phase over 2 s,
                // so the snapshot catches it partway.
                if let at = args.firstIndex(of: "--toggle-phase"), at + 1 < args.count {
                    panel.togglePhase(named: args[at + 1])
                }
                if args.contains("--new-round") { panel.openFirstRound() }
                // `--focus-detail [<title>]` and `--tick-focus` (Focus, simpler, 0.140.0).
                if let at = args.firstIndex(of: "--focus-detail") {
                    let title = at + 1 < args.count && !args[at + 1].hasPrefix("--") ? args[at + 1] : nil
                    panel.openFocusDetail(title)
                }
                if args.contains("--tick-focus") { panel.askTickAll() }
                // `--keep-done`: done lines kept, as finished a minute ago, so a
                // fresh test index still lists them (0.143.1). `--store` only.
                if args.contains("--keep-done"), args.contains("--store") {
                    Task {
                        await library.keepDone()
                        try? await Task.sleep(for: .seconds(1))
                        draw()
                    }
                    return
                }
                // `--new-lines <n>`: n open lines marked as added this morning,
                // so Today's New has rows (0.136.4).
                if let at = args.firstIndex(of: "--new-lines"), at + 1 < args.count, let count = Int(args[at + 1]) {
                    Task {
                        await library.markNew(count)
                        try? await Task.sleep(for: .seconds(1))
                        draw()
                    }
                    return
                }
                // `--add-tour`: the tour, written into the first --grant folder,
                // as the welcome's Add Tour does.
                if args.contains("--add-tour"), let root = library.roots.first {
                    let hugo = !(library.snapshot?.sites.isEmpty ?? true) && Preferences.shared.postsForSites
                    Task {
                        if let problem = await Tour.shared.add(in: root.id, hugo: hugo) { NSLog("Add Tour: \(problem)") }
                        try? await Task.sleep(for: .seconds(2))
                        if args.contains("--tour-done") {
                            await Tour.shared.finishForShot()
                            try? await Task.sleep(for: .seconds(2))
                        }
                        draw()
                    }
                    return
                }
                if let at = args.firstIndex(of: "--press"), at + 1 < args.count {
                    // `space` ticks the selected row; `wait:<n>` waits n × 50 ms.
                    let steps = args[at + 1].split(separator: ",").compactMap { step -> (TasksController.ListKey?, Int)? in
                        let parts = step.split(separator: ":")
                        let count = parts.count > 1 ? Int(parts[1]) ?? 1 : 1
                        switch parts.first {
                        case "up": return (.up, count)
                        case "down": return (.down, count)
                        case "space": return (.complete, count)
                        case "wait": return (nil, count)
                        default: return nil
                        }
                    }
                    panel.press(steps, then: draw)
                } else if CommandLine.arguments.contains("--finish-focus") {
                    panel.finishFocus(then: draw)
                } else if args.contains("--start-preview") {
                    panel.startPreviews(then: draw)
                } else {
                    draw()
                }
            }
        }
        #endif
    }

    /// The old shared Preview command goes into each Hugo site without its
    /// own, once the first scan has found the sites (question 94). A launch
    /// that never gets there leaves it for the next.
    private func adoptSharedPreview(since start: Date = .now) {
        guard Preferences.shared.sharedHugoPreview != nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
            guard let snapshot = library.snapshot, library.adding.isEmpty, !library.catchingUp else {
                if Date.now.timeIntervalSince(start) < 120 { adoptSharedPreview(since: start) }
                return
            }
            Preferences.shared.adoptSharedPreview(into: snapshot.sites.filter { $0.system == .hugo }.map(\.ref))
        }
    }

    /// The welcome, once the index has read what it has, when no folder is
    /// granted: a first launch, or one after every folder was removed.
    private func offerWelcome(since start: Date = .now) {
        #if DEBUG
        if Self.offscreenRun || CommandLine.arguments.contains("--grant") { return }
        #endif
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [self] in
            guard library.snapshot != nil else {
                if Date.now.timeIntervalSince(start) < 10 { offerWelcome(since: start) }
                return
            }
            // The snapshot's own grants, which can't be out of step with it (T168).
            if library.snapshot?.roots.isEmpty == true, library.roots.isEmpty, library.adding.isEmpty { welcome.show() }
        }
    }

    /// App mode on: a regular app with the full main menu, and a panel that
    /// activates it. Off: the menu bar app, with the hidden main menu and a
    /// non-activating panel, exactly as before. Launching as an accessory
    /// (`LSUIElement`) and switching here means the Dock icon only ever
    /// appears, never flickers away. A snapshot run stays out of the Dock.
    private func applyAppMode(_ on: Bool) {
        guard let menu else { return }
        #if DEBUG
        let on = on && !Self.offscreenRun
        #endif
        panel.appMode = on
        NSApp.mainMenu = on
            ? menu.makeMain(hidePanel: { [unowned self] in panel.hide() },
                            pickTab: { [unowned self] in panel.show(tab: $0) },
                            search: { [unowned self] in panel.search() })
            : menu.makeHidden()
        let settingsOpen = settings.isVisible
        NSApp.setActivationPolicy(Self.offscreenRun ? .prohibited : on ? .regular : .accessory)
        // Once macOS has made (or dropped) the Dock tile and moved the app
        // out of the way: a badge written before is lost with the tile, and
        // Settings, where the switch is, went behind (BUGS.md, T28).
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [self] in
            statusItem?.appMode = on
            if settingsOpen { settings.show() }
        }
    }

    /// Set once this copy has claimed its place and launched; until then,
    /// links wait, so a second copy that's about to quit shows nothing.
    private var launched = false
    private var waitingURLs: [URL] = []

    /// `spacecommand://reveal?path=&line=&text=&heading=`, from the
    /// Obsidian plugin's Open in Space Command.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard launched else { return waitingURLs += urls }
        for url in urls {
            if let link = ObsidianLink.reveal(url) { panel.reveal(link) }
        }
    }

    /// A click on the Dock icon: shows the panel when it's hidden, and
    /// brings it forward when it's covered.

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if panel.appMode { panel.show() }
        return false
    }

    /// Choosing the app in ⌘-Tab: shows or brings forward the panel, unless
    /// one of our other windows (Settings, say) came forward with the app.
    func applicationDidBecomeActive(_ notification: Notification) {
        guard panel.appMode else { return }
        // A turn later, once macOS has handed key back to whichever window had it.
        DispatchQueue.main.async { [self] in
            guard NSApp.isActive, NSApp.keyWindow == nil || panel.isKey else { return }
            panel.show()
        }
    }

    /// A Debug run that draws or times the panel off screen and quits:
    /// no mark, no Dock icon, no welcome.
    static var offscreenRun: Bool {
        #if DEBUG
        CommandLine.arguments.contains("--snapshot") || CommandLine.arguments.contains("--search-bench")
        #else
        false
        #endif
    }

    #if DEBUG
    /// Quits once a snapshot is written. From the run loop, not the main
    /// queue: quitting waits for the index to stop, on the main actor,
    /// which a quit from inside a main-queue block would never let run.
    private static func quitAfterSnapshot() {
        NSApp.perform(#selector(NSApplication.terminate(_:)), with: nil, afterDelay: 0)
    }

    /// `--treat-blog` folders not yet blogs.
    private var blogsPending: Bool {
        #if DEBUG
        library.debugBlogsPending > 0
        #else
        false
        #endif
    }

    /// Runs `then` once the index has read every folder, `--grant` ones
    /// included: two seconds at least, and a minute at most.
    private func waitForFirstScan(since start: Date = .now, then: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [self] in
            let waited = Date.now.timeIntervalSince(start)
            let scanned = library.snapshot != nil && library.adding.isEmpty && !blogsPending && !library.catchingUp
            // `--hold-read`: the launch wait is what's drawn (T197), past its 3 s step.
            let holding = LaunchTrace.hold > .zero && waited >= 3.5
            if waited >= 60 || (waited >= 2 && scanned) || holding { return then() }
            waitForFirstScan(since: start, then: then)
        }
    }

    /// `path/to/file.md:42` as the path and the line.
    private static func pathAndLine(_ argument: String) -> (String, Int?) {
        guard let colon = argument.lastIndex(of: ":"), let line = Int(argument[argument.index(after: colon)...]) else {
            return (argument, nil)
        }
        return (String(argument[..<colon]), line)
    }
    #endif

    /// Stops every preview server, and saves where each folder's history
    /// was left before quitting, so the next launch catches up from there.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // The servers to wait for, noted before stopAll forgets them.
        let servers = ServerProcesses.stopAll()
        HugoPreview.shared.stopAll()
        Task { [library] in
            async let stopped: Void = servers.value
            await library.stop()
            await stopped
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

/// Opens one window per kind and brings it back to the front when asked
/// again, instead of making a second one.
@MainActor
final class WindowPresenter<Content: View> {
    private let title: String
    private let content: () -> Content
    private let transient: Bool
    private let bare: Bool
    private var window: NSWindow?
    /// When a transient window last closed, so the click that closed it
    /// doesn't open it again straight away.
    private var closedAt: Date = .distantPast

    /// A `transient` window runs its content up to the top edge, with no
    /// title bar buttons, and closes like a popover. A `bare` one looks the
    /// same but stays until it's closed (Esc or ⌘W), and moves by its
    /// background: the welcome.
    init(title: String, transient: Bool = false, bare: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.transient = transient
        self.bare = bare || transient
        self.content = content
    }

    func close() {
        window?.close()
    }

    func show() {
        makeWindow()
        #if DEBUG
        // `--background` (`tools/debug.sh test`): until you first click the
        // app, its windows come up behind what you're typing in, never
        // taking focus (BUGS.md, T144).
        if CommandLine.arguments.contains("--background"), !NSApp.isActive {
            window?.orderFront(nil)
            return
        }
        #endif
        // One focus rule: a window of ours that takes the keyboard makes
        // the app active first (docs/design/panel.md, One focus rule).
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }


    /// The window, made once, laid out and centred but not shown.
    private func makeWindow() {
        if window == nil {
            let host = NSHostingController(rootView: content())
            if bare { host.safeAreaRegions = [] }
            // The window follows its content, as About's Acknowledgements open.
            host.sizingOptions = [.preferredContentSize]
            let window: NSWindow
            if transient {
                let panel = TransientWindow(contentViewController: host)
                panel.onClose = { [weak self] in self?.closedAt = .now }
                window = panel
            } else {
                let key = KeyWindow(contentViewController: host)
                key.closesOnEscape = bare
                window = key
            }
            window.title = title
            window.styleMask = [.titled, .closable]
            if bare {
                window.styleMask.insert(.fullSizeContentView)
                window.isMovableByWindowBackground = !transient
                window.titlebarAppearsTransparent = true
                window.titleVisibility = .hidden
                for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                    window.standardWindowButton(button)?.isHidden = true
                }
            }
            window.isReleasedWhenClosed = false
            // Opens on the desktop you're on, not the one it was first shown on.
            window.collectionBehavior.insert(.moveToActiveSpace)
            if transient {
                // Over a full-screen app too, as a popover would be: without
                // these it opened on another Space, out of reach of every way
                // of closing it (BUGS.md, About over a full-screen app).
                window.collectionBehavior.insert(.fullScreenAuxiliary)
                window.level = .floating
            }
            // Sized before it's first shown and centred: otherwise it opens at
            // 1×0, takes key, and grows down from the middle once laid out.
            window.setContentSize(host.view.fittingSize)
            window.center()
            self.window = window
        }
    }

    /// Closes the window if it's up, or shows it. A click outside a
    /// transient window closes it before the click lands, so a click on its
    /// own button finds it just closed, and leaves it closed.
    func toggle() {
        #if DEBUG
        if CommandLine.arguments.contains("--trace-windows") {
            NSLog("[windows] %@ toggle, visible %@", title, "\(window?.isVisible == true)")
        }
        #endif
        if window?.isVisible == true {
            window?.close()
        } else if Date.now.timeIntervalSince(closedAt) > 0.4 {
            show()
        }
    }

    #if DEBUG
    /// Draws the window's content to a PNG, like the panel's `--snapshot`,
    /// then runs `done`. Never shown: it's laid out and drawn off screen, so
    /// a test run doesn't take the screen or the keyboard.
    func snapshot(to path: String, done: @escaping () -> Void = {}) {
        makeWindow()
        window?.contentView?.layoutSubtreeIfNeeded()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [window] in
            defer { done() }
            guard let view = window?.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        }
    }
    #endif
}

/// A window of ours that takes key: Settings, the welcome. It's shown with
/// the app made active first (docs/design/panel.md, One focus rule), so its
/// switches are coloured and its first click lands.
class KeyWindow: NSPanel {
    /// A bare window has no close button to click, so Esc closes it.
    var closesOnEscape = false

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        if closesOnEscape { close() } else { super.cancelOperation(sender) }
    }

    /// ⌘W too, since the menu bar app's hidden main menu may have no Close (T168).
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if closesOnEscape, event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.numericPad, .function, .capsLock]) == .command,
           event.charactersIgnoringModifiers?.lowercased() == "w" {
            close()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override init(contentRect: NSRect, styleMask style: NSWindow.StyleMask, backing: NSWindow.BackingStoreType, defer flag: Bool) {
        super.init(contentRect: contentRect, styleMask: style, backing: backing, defer: flag)
        isFloatingPanel = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
    }
}

/// Closes like a popover: on Esc, on ⌘W, or on a click anywhere outside it,
/// in another app or in one of ours. Clicks inside don't close it, since its
/// controls take them.
final class TransientWindow: NSPanel {
    private var outsideClicks: Any?
    private var spaceChanges: Any?
    /// Set by `stayOpen()` until it's closed.
    private var staying = false
    var onClose: () -> Void = {}

    /// Stops closing on its own for the rest of this showing: About's links
    /// open the browser, and About stays behind it to go back to, as other
    /// apps' About windows do. Esc, ⌘W and its button still close it.
    func stayOpen() {
        staying = true
        stopWatching()
    }

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        close()
    }

    /// ⌘W here rather than through the main menu's Close, since the
    /// window's close button is hidden.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.numericPad, .function, .capsLock]) == .command,
           event.charactersIgnoringModifiers?.lowercased() == "w" {
            close()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func orderFrontRegardless() {
        super.orderFrontRegardless()
        hidesOnDeactivate = false
        // Clicks in other apps never reach us as events, and the app may
        // never have been active, so key alone can't tell us about them.
        if outsideClicks == nil, !staying {
            outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            }
        }
        // Moving to another Space closes it too, so it's never left open
        // where you can't see it.
        if spaceChanges == nil, !staying {
            spaceChanges = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            }
        }
    }

    private func stopWatching() {
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        if let spaceChanges { NSWorkspace.shared.notificationCenter.removeObserver(spaceChanges) }
        (outsideClicks, spaceChanges) = (nil, nil)
    }

    override func resignKey() {
        super.resignKey()
        if !staying { close() }
    }

    override func close() {
        stopWatching()
        staying = false
        if isVisible { onClose() }
        super.close()
    }
}
