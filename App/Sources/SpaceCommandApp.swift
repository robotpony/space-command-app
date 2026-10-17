import AppKit
import SwiftUI

/// A menu bar app: no Dock icon and no visible main menu (`LSUIElement`).
/// The menu bar item is the way in, so the app is AppKit at the top, with SwiftUI
/// inside its windows.
@main
enum SpaceCommandApp {
    static func main() {
        MainActor.assumeIsolated {
            let app = NSApplication.shared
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
    private let panel = DockPanel()
    private let library = Library()
    private lazy var settings = SettingsWindow(library: library, updates: updates)
    private lazy var opener = Opener(library: library)
    private var appKeys: Any?
    private lazy var about = WindowPresenter(title: "About Space Command", transient: true) { AboutView() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let prefs = Preferences.shared
        prefs.applyAppearance()
        prefs.onIndexSettingsChange = { [library] in library.update($0) }
        library.start(settings: prefs.indexSettings)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didMountNotification, object: nil,
                                                          queue: .main) { [library] _ in
            MainActor.assumeIsolated { library.retryUnavailable() }
        }
        // The panel and the tray are never open together: a click on the
        // mark puts the panel away first, and showing the panel closes the tray.
        let menu = AppMenu(showPanel: { [unowned self] in
                               statusItem?.hideTray()
                               panel.show()
                           },
                           showAbout: { [unowned self] in about.show() },
                           showSettings: { [unowned self] in settings.show() })
        NSApp.mainMenu = menu.makeMain()
        appKeys = menu.appKeys()
        panel.appMenu = { menu.make(showPanelItem: false) }
        panel.showAbout = menu.showAbout
        statusItem = StatusItemController(menu: menu, hidePanel: { [unowned self] in
            guard panel.isShown else { return false }
            panel.hide()
            return true
        })
        updates.start()
        #if DEBUG
        if let flag = CommandLine.arguments.firstIndex(of: "--grant"), flag + 1 < CommandLine.arguments.count {
            library.add([URL(filePath: CommandLine.arguments[flag + 1])])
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
        if CommandLine.arguments.contains("--dark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
        if CommandLine.arguments.contains("--show-tray") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.statusItem?.showTray() }
        }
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
            for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification] {
                NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                    NSLog("[windows] %@", name.rawValue)
                }
            }
            for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification, NSWindow.willCloseNotification] {
                NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { note in
                    let window = note.object as? NSWindow
                    NSLog("[windows] %@ %@ %@ %@ mouse %@", name.rawValue, window.map { String(describing: type(of: $0)) } ?? "nil", window?.title ?? "", NSStringFromRect(window?.frame ?? .zero), NSStringFromPoint(NSEvent.mouseLocation))
                }
            }
        }
        if let flag = CommandLine.arguments.firstIndex(of: "--snapshot"), flag + 1 < CommandLine.arguments.count,
           CommandLine.arguments.contains("--about") {
            about.snapshot(to: CommandLine.arguments[flag + 1])
        } else if let flag = CommandLine.arguments.firstIndex(of: "--snapshot"), flag + 1 < CommandLine.arguments.count,
                  let tab = CommandLine.arguments.firstIndex(of: "--settings").flatMap({ $0 + 1 < CommandLine.arguments.count
                      ? SettingsTab(rawValue: CommandLine.arguments[$0 + 1]) : nil }) {
            settings.snapshot(tab, to: CommandLine.arguments[flag + 1])
        } else if let flag = CommandLine.arguments.firstIndex(of: "--snapshot"), flag + 1 < CommandLine.arguments.count {
            panel.show()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [panel] in
                panel.snapshot(to: CommandLine.arguments[flag + 1], searching: CommandLine.arguments.contains("--search"))
            }
        }
        #endif
    }

    #if DEBUG
    /// `path/to/file.md:42` as the path and the line.
    private static func pathAndLine(_ argument: String) -> (String, Int?) {
        guard let colon = argument.lastIndex(of: ":"), let line = Int(argument[argument.index(after: colon)...]) else {
            return (argument, nil)
        }
        return (String(argument[..<colon]), line)
    }
    #endif

    /// Saves where each folder's history was left before quitting, so the
    /// next launch catches up from there.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task { [library] in
            await library.stop()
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
    private var window: NSWindow?

    /// A `transient` window runs its content up to the top edge, with no
    /// title bar buttons, and closes like a popover.
    init(title: String, transient: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.transient = transient
        self.content = content
    }

    func show() {
        if window == nil {
            let host = NSHostingController(rootView: content())
            if transient { host.safeAreaRegions = [] }
            let window = transient ? TransientWindow(contentViewController: host) : NSWindow(contentViewController: host)
            window.title = title
            window.styleMask = [.titled, .closable]
            if transient {
                // A panel that takes key without activating the app, like the
                // dock panel: a menu bar app often can't bring itself forward.
                window.styleMask.insert(.nonactivatingPanel)
                window.styleMask.insert(.fullSizeContentView)
                window.titlebarAppearsTransparent = true
                window.titleVisibility = .hidden
                for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                    window.standardWindowButton(button)?.isHidden = true
                }
            }
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        // A menu bar app isn't active on its own, and macOS may refuse to
        // activate it, so the window is also put in front regardless.
        if !transient { NSApp.activate() }
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }

    #if DEBUG
    /// Draws the window's content to a PNG, like the panel's `--snapshot`.
    func snapshot(to path: String) {
        show()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [window] in
            guard let view = window?.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        }
    }
    #endif
}

/// Closes like a popover: on Esc, on ⌘W, or on a click anywhere outside it,
/// in another app or in one of ours. Clicks inside don't close it, since its
/// controls take them.
private final class TransientWindow: NSPanel {
    private var outsideClicks: Any?

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        close()
    }

    /// ⌘W here rather than through the main menu's Close, since the
    /// window's close button is hidden.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.charactersIgnoringModifiers == "w" {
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
        if outsideClicks == nil {
            outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            }
        }
    }

    override func resignKey() {
        super.resignKey()
        close()
    }

    override func close() {
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
        super.close()
    }
}

struct AboutView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        return "Version \(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }

    var body: some View {
        VStack(spacing: 6) {
            Text("Space Command").font(.headline)
            Text(version).font(.caption).foregroundStyle(.secondary)
            Spacer().frame(height: 8)
            // The flag is drawn larger than the line so it reads, and
            // nudged down onto the baseline.
            Text("© 2026 Bruce Alderson · Built in Canada \(Text("🇨🇦").font(.system(size: 16)).baselineOffset(-2))")
                .font(Typeface.ui(10.5))
                .foregroundStyle(Palette.faint)
        }
        // Clears the stripe and the title bar's close button.
        .padding(.top, 38)
        .frame(width: 320, height: 200)
        .overlay(alignment: .top) { AboutStripe() }
        .background(Palette.base)
    }
}

/// The teaser site's stripe across About's top edge, 16pt thick: Moss,
/// Amber, Clay and Terracotta blocks at each end of a long Sage bar.
private struct AboutStripe: View {
    var body: some View {
        let ends = [Palette.stripe.moss, Palette.stripe.amber, Palette.stripe.clay, Palette.stripe.terracotta]
        HStack(spacing: 0) {
            ForEach(ends.indices, id: \.self) { ends[$0].frame(width: 24) }
            Palette.stripe.sage
            ForEach(ends.indices.reversed(), id: \.self) { ends[$0].frame(width: 24) }
        }
        .frame(height: 16)
    }
}
