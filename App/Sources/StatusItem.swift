import AppKit

/// The menu bar item. Right-click opens Settings, About and Quit; left-click
/// will open the tray popover once it exists, and shows the same menu until
/// then. An `NSStatusItem` rather than `MenuBarExtra`, which can't tell the
/// two clicks apart (ARCHITECTURE.md, UI surface).
@MainActor
final class StatusItemController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let showSettings: () -> Void
    private let showAbout: () -> Void

    /// The Terracotta dot beside the mark, when any `#p0` exists.
    var showsDot = false {
        didSet { item.button?.image = MenuBarMark.image(dot: showsDot) }
    }

    init(showSettings: @escaping () -> Void, showAbout: @escaping () -> Void) {
        self.showSettings = showSettings
        self.showAbout = showAbout
        super.init()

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
        // Attaching the menu only for this click keeps the button's action
        // for left-clicks once the tray popover arrives.
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    @objc private func settings() { showSettings() }
    @objc private func about() { showAbout() }
}

/// The ␣⌘ glyph from `favicon.svg`, with lighter strokes for the menu bar,
/// drawn in the label colour with an optional Terracotta dot, as one
/// non-template image (the look chosen in `spikes/menubar-dot`).
enum MenuBarMark {
    private static let svg = """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="7 18 49 28" width="28" height="16">
    <g fill="none" stroke="black" stroke-linecap="round" stroke-linejoin="round">
    <path d="M9.5 36.5v6.5h13v-6.5" stroke-width="2.3"/>
    <path transform="translate(27 17) scale(1.25)" stroke-width="1.75" d="M18 3a3 3 0 0 0-3 3v12a3 3 0 0 0 3 3 3 3 0 0 0 3-3 3 3 0 0 0-3-3H6a3 3 0 0 0-3 3 3 3 0 0 0 3 3 3 3 0 0 0 3-3V6a3 3 0 0 0-3-3 3 3 0 0 0-3 3 3 3 0 0 0 3 3h12a3 3 0 0 0 3-3 3 3 0 0 0-3-3z"/>
    </g></svg>
    """

    private static let glyph: NSImage = {
        let image = NSImage(data: Data(svg.utf8)) ?? NSImage()
        image.size = NSSize(width: 28, height: 16)
        return image
    }()

    /// The bright tone on a dark menu bar, the deeper one on a light one.
    /// Moves to the palette tokens when they land.
    private static let terracotta = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.0, green: 0.392, blue: 0.353, alpha: 1)   // #ff645a
            : NSColor(srgbRed: 0.839, green: 0.227, blue: 0.192, alpha: 1) // #d63a31
    }

    /// Drawn at display time, so both colours follow the menu bar's appearance.
    static func image(dot: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: dot ? 36 : 28, height: 16), flipped: false) { _ in
            let rect = NSRect(x: 0, y: 0, width: 28, height: 16)
            glyph.draw(in: rect)
            NSColor.labelColor.set()
            rect.fill(using: .sourceAtop)
            if dot {
                terracotta.setFill()
                NSBezierPath(ovalIn: NSRect(x: 30, y: 5, width: 6, height: 6)).fill()
            }
            return true
        }
        image.isTemplate = false
        return image
    }
}
