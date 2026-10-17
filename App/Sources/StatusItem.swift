import AppKit

/// The menu bar item. Left-click opens the tray popover, or puts the panel
/// away when it's open; right-click opens Show Panel, About, Settings and
/// Quit. An `NSStatusItem` rather than `MenuBarExtra`,
/// which can't tell the two clicks apart (ARCHITECTURE.md, UI surface).
@MainActor
final class StatusItemController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let tray = TrayPopover()
    private let showSettings: () -> Void
    private let showAbout: () -> Void
    private let togglePanel: () -> Void
    private let hidePanel: () -> Bool

    /// The Terracotta dot beside the mark, when any `#p0` exists.
    var showsDot = false {
        didSet { item.button?.image = MenuBarMark.image(dot: showsDot) }
    }

    /// `hidePanel` puts the panel away and says whether it was open.
    init(showSettings: @escaping () -> Void, showAbout: @escaping () -> Void, togglePanel: @escaping () -> Void,
         hidePanel: @escaping () -> Bool) {
        self.showSettings = showSettings
        self.showAbout = showAbout
        self.togglePanel = togglePanel
        self.hidePanel = hidePanel
        super.init()

        // A standard way to the panel, alongside the hotkey (which ships unbound).
        menu.addItem(withTitle: "Show Panel", action: #selector(panel), keyEquivalent: "").target = self
        menu.addItem(.separator())

        menu.addItem(withTitle: "About Space Command", action: #selector(about), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Settings…", action: #selector(settings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Space Command", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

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
            item.menu = menu
            button.performClick(nil)
            item.menu = nil
        } else if !tray.isShown, hidePanel() {
            // With the panel open, a click puts it away; the next one opens
            // the tray (on trial, design/README.md, Tray popover).
        } else {
            tray.toggle(from: button)
        }
    }

    /// Opens the tray as a click would, for checking its placement from a
    /// shell (`--show-tray`, Debug builds only).
    func showTray() {
        if let button = item.button, !tray.isShown { tray.toggle(from: button) }
    }

    @objc private func settings() { showSettings() }
    @objc private func about() { showAbout() }
    @objc private func panel() { togglePanel() }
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
