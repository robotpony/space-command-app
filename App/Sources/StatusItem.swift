import AppKit

/// The app's menu: Show Panel, About, Settings and Quit. Right-clicking the
/// mark opens it, and so does the ⋮ in the panel and the tray, so nobody
/// needs to know about the right-click.
@MainActor
struct AppMenu {
    let showPanel: () -> Void
    let showAbout: () -> Void
    let showSettings: () -> Void

    /// In alphabetical order, with Quit last. The panel's copy leaves out
    /// Show Panel.
    func make(showPanelItem: Bool = true) -> NSMenu {
        let menu = NSMenu()
        menu.addItem(ClosureMenuItem(title: "About Space Command", handler: showAbout))
        menu.addItem(ClosureMenuItem(title: "Settings…", keyEquivalent: ",", handler: showSettings))
        if showPanelItem {
            // A standard way to the panel, alongside the hotkey (which ships unbound).
            menu.addItem(ClosureMenuItem(title: "Show Panel", handler: showPanel))
        }
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "Quit Space Command", keyEquivalent: "q") { NSApp.terminate(nil) })
        return menu
    }
}

extension AppMenu {
    /// The main menu, never shown, for the editing keys in text fields and
    /// ⌘W. It holds nothing the app's menu does: a pop-up menu sharing key
    /// equivalents with the main menu closed as soon as it opened. ⌘Q and
    /// ⌘, are answered by `appKeys()` instead.
    func makeMain() -> NSMenu {
        let main = NSMenu()
        let app = NSMenu(title: "Space Command")
        let edit = NSMenu(title: "Edit")
        edit.addItem(NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"))
        let redo = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(redo)
        edit.addItem(.separator())
        edit.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        edit.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        edit.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        edit.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))

        let window = NSMenu(title: "Window")
        window.addItem(NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))

        for submenu in [app, edit, window] {
            let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
            item.submenu = submenu
            main.addItem(item)
        }
        return main
    }

    /// ⌘Q and ⌘, wherever the app has the keyboard: the panel, Settings,
    /// About. Returns the monitor, to keep.
    func appKeys() -> Any? {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command else { return event }
            switch event.charactersIgnoringModifiers {
            case "q":
                NSApp.terminate(nil)
                return nil
            case ",":
                MainActor.assumeIsolated { showSettings() }
                return nil
            default:
                return event
            }
        }
    }
}

/// The menu bar item. Left-click opens the tray popover, or puts the panel
/// away when it's open; right-click opens the app's menu. An `NSStatusItem`
/// rather than `MenuBarExtra`, which can't tell the two clicks apart
/// (ARCHITECTURE.md, UI surface).
@MainActor
final class StatusItemController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu: AppMenu
    private let tray: TrayPopover
    private let hidePanel: () -> Bool

    /// The Terracotta dot beside the mark, when any `#p0` exists.
    var showsDot = false {
        didSet { item.button?.image = MenuBarMark.image(dot: showsDot) }
    }

    /// `hidePanel` handles a click while the panel is open (bringing it
    /// forward when covered, else putting it away) and says whether it was.
    init(menu: AppMenu, hidePanel: @escaping () -> Bool) {
        self.menu = menu
        self.hidePanel = hidePanel
        tray = TrayPopover(menu: { menu.make() }, showAbout: menu.showAbout)
        super.init()

        if let button = item.button {
            button.image = MenuBarMark.image(dot: false)
            button.setAccessibilityLabel("Space Command")
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc private func clicked() {
        guard let button = item.button else { return }
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            // Attached only for this click, so left-clicks keep the action.
            item.menu = menu.make()
            button.performClick(nil)
            item.menu = nil
        } else if !tray.isShown, hidePanel() {
            // With the panel open, a click brings it forward if it's covered
            // or puts it away; the next one opens the tray (on trial,
            // design/README.md, Tray popover).
        } else {
            tray.toggle(from: button)
        }
    }

    /// Puts the tray away, so it's never open at the same time as the panel.
    func hideTray() {
        tray.close()
    }

    /// Opens the tray as a click would, for checking its placement from a
    /// shell (`--show-tray`, Debug builds only).
    func showTray() {
        if let button = item.button, !tray.isShown { tray.toggle(from: button) }
    }
}

/// The ␣⌘ glyph from `favicon.svg`, smaller, with lighter strokes and a
/// tighter gap for the menu bar, drawn in the label colour with an optional
/// Terracotta dot, as one non-template image (the look chosen in
/// `spikes/menubar-dot`).
enum MenuBarMark {
    private static let svg = """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="8.5 18 48 28" width="24" height="14">
    <g fill="none" stroke="black" stroke-linecap="round" stroke-linejoin="round">
    <path d="M12 36.5v6.5h13v-6.5" stroke-width="2.6"/>
    <path transform="translate(27 17) scale(1.25)" stroke-width="2" d="M18 3a3 3 0 0 0-3 3v12a3 3 0 0 0 3 3 3 3 0 0 0 3-3 3 3 0 0 0-3-3H6a3 3 0 0 0-3 3 3 3 0 0 0 3 3 3 3 0 0 0 3-3V6a3 3 0 0 0-3-3 3 3 0 0 0-3 3 3 3 0 0 0 3 3h12a3 3 0 0 0 3-3 3 3 0 0 0-3-3z"/>
    </g></svg>
    """

    private static let glyph: NSImage = {
        let image = NSImage(data: Data(svg.utf8)) ?? NSImage()
        image.size = NSSize(width: 24, height: 14)
        return image
    }()

    /// The bright tone on a dark menu bar, the deeper one on a light one.
    private static let terracotta = Palette.ns(Palette.terracotta)

    /// Drawn at display time, so both colours follow the menu bar's appearance.
    static func image(dot: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: dot ? 32 : 24, height: 14), flipped: false) { _ in
            let rect = NSRect(x: 0, y: 0, width: 24, height: 14)
            glyph.draw(in: rect)
            NSColor.labelColor.set()
            rect.fill(using: .sourceAtop)
            if dot {
                terracotta.setFill()
                NSBezierPath(ovalIn: NSRect(x: 26, y: 4, width: 6, height: 6)).fill()
            }
            return true
        }
        image.isTemplate = false
        return image
    }
}
