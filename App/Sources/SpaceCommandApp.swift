import AppKit
import SwiftUI

/// A menu bar app: no Dock icon and no main menu (`LSUIElement`). The menu
/// bar item is the way in, so the app is AppKit at the top, with SwiftUI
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
    private lazy var settings = WindowPresenter(title: "Settings") { SettingsView() }
    private lazy var about = WindowPresenter(title: "About Space Command") { AboutView() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = AppMenu(showPanel: { [unowned self] in panel.show() },
                           showAbout: { [unowned self] in about.show() },
                           showSettings: { [unowned self] in settings.show() })
        panel.appMenu = { menu.make(showPanelItem: false) }
        statusItem = StatusItemController(menu: menu, hidePanel: { [unowned self] in
            guard panel.isShown else { return false }
            panel.hide()
            return true
        })
        updates.start()
        #if DEBUG
        if CommandLine.arguments.contains("--dark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
        if CommandLine.arguments.contains("--show-tray") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.statusItem?.showTray() }
        }
        if CommandLine.arguments.contains("--show-panel") { panel.show() }
        if let flag = CommandLine.arguments.firstIndex(of: "--snapshot"), flag + 1 < CommandLine.arguments.count {
            panel.show()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [panel] in
                panel.snapshot(to: CommandLine.arguments[flag + 1], searching: CommandLine.arguments.contains("--search"))
            }
        }
        #endif
    }
}

/// Opens one window per kind and brings it back to the front when asked
/// again, instead of making a second one.
@MainActor
final class WindowPresenter<Content: View> {
    private let title: String
    private let content: () -> Content
    private var window: NSWindow?

    init(title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    func show() {
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: content()))
            window.title = title
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        // A menu bar app isn't active on its own, so its windows would open
        // behind the frontmost app.
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

// Placeholders until their own Phase 6 items: Settings with its toolbar tabs,
// and About in the app's palette.

struct SettingsView: View {
    var body: some View {
        Text("Settings")
            .foregroundStyle(.secondary)
            .frame(width: 480, height: 300)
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
        }
        .frame(width: 320, height: 160)
    }
}
