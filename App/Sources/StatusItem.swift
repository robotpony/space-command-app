import AppKit

/// The app's menu: Show Panel, Settings, About, Space Command Help and Quit. Right-clicking the
/// mark opens it, and so does the ⋮ in the panel, which leads with Hide
/// Panel instead of Show Panel.
@MainActor
struct AppMenu {
    let showPanel: () -> Void
    let showAbout: () -> Void
    let showSettings: () -> Void

    /// The help pages on space-command.ca, in the browser.
    static let helpURL = URL(string: "https://space-command.ca/help/")!

    /// By use, in groups (docs/design/settings.md, Menu order): the panel,
    /// then Settings…, then About and Help, then Quit. The panel's copy,
    /// given `hidePanel`, has Hide Panel where Show Panel is; its tab's list
    /// items go in their own group after it (`DockPanel.addListItems`).
    /// When an item comes or goes, check the order and groups again rather
    /// than slotting it in. The mark's copy, while its #p0 dot shows, leads
    /// with `p0` (Focus, or Remove Focus) in a group of its own, since the
    /// dot is what it answers.
    func make(hidePanel: (() -> Void)? = nil, p0: [NSMenuItem] = []) -> NSMenu {
        let menu = NSMenu()
        if !p0.isEmpty {
            for item in p0 { menu.addItem(item) }
            menu.addItem(.separator())
        }
        if let hidePanel {
            menu.addItem(ClosureMenuItem(title: "Hide Panel", keyEquivalent: "w", handler: hidePanel))
        } else {
            // A standard way to the panel, alongside the hotkey (which ships unbound).
            menu.addItem(ClosureMenuItem(title: "Show Panel", handler: showPanel))
        }
        // How the panel shows things, with the panel (projects.md, Quiet Mode).
        let quiet = ClosureMenuItem(title: "Quiet") { Preferences.shared.quietMode.toggle() }
        quiet.state = Preferences.shared.quietMode ? .on : .off
        menu.addItem(quiet)
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "Settings…", keyEquivalent: ",", handler: showSettings))
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "About Space Command", handler: showAbout))
        menu.addItem(ClosureMenuItem(title: "Space Command Help") { NSWorkspace.shared.open(Self.helpURL) })
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "Quit Space Command", keyEquivalent: "q") { NSApp.terminate(nil) })
        return menu
    }
}

extension AppMenu {
    /// The main menu in app mode, shown while the app is in front
    /// (docs/design/panel.md, App mode), in the HIG's order: the app menu,
    /// Edit, View, Window, Help. Off, the app keeps `makeHidden()`.
    func makeMain(hidePanel: @escaping () -> Void, pickTab: @escaping (PanelState.Tab) -> Void,
                  search: @escaping () -> Void) -> NSMenu {
        let main = NSMenu()
        let app = NSMenu(title: "Space Command")
        app.addItem(ClosureMenuItem(title: "About Space Command", handler: showAbout))
        app.addItem(.separator())
        app.addItem(ClosureMenuItem(title: "Settings…", keyEquivalent: ",", handler: showSettings))
        app.addItem(.separator())
        let services = NSMenu(title: "Services")
        let servicesItem = NSMenuItem(title: "Services", action: nil, keyEquivalent: "")
        servicesItem.submenu = services
        NSApp.servicesMenu = services
        app.addItem(servicesItem)
        app.addItem(.separator())
        app.addItem(NSMenuItem(title: "Hide Space Command", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"))
        let others = NSMenuItem(title: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)),
                                keyEquivalent: "h")
        others.keyEquivalentModifierMask = [.command, .option]
        app.addItem(others)
        app.addItem(NSMenuItem(title: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)),
                               keyEquivalent: ""))
        app.addItem(.separator())
        app.addItem(ClosureMenuItem(title: "Quit Space Command", keyEquivalent: "q") { NSApp.terminate(nil) })

        // The panel answers its own keys first while it's key (`Panel`), so
        // these are for clicks, and for the keys from Settings or About.
        let view = NSMenu(title: "View")
        for (index, tab) in PanelState.Tab.allCases.enumerated() {
            view.addItem(ClosureMenuItem(title: tab.title, keyEquivalent: "\(index + 1)") { pickTab(tab) })
        }

        let window = NSMenu(title: "Window")
        window.addItem(ClosureMenuItem(title: "Show Panel", handler: showPanel))
        window.addItem(ClosureMenuItem(title: "Hide Panel", keyEquivalent: "w", handler: hidePanel))

        let help = NSMenu(title: "Help")
        help.addItem(ClosureMenuItem(title: "Space Command Help", keyEquivalent: "?") { NSWorkspace.shared.open(Self.helpURL) })
        NSApp.helpMenu = help

        for submenu in [app, Self.editMenu(search: search), view, window, help] {
            let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
            item.submenu = submenu
            main.addItem(item)
        }
        return main
    }

    /// The main menu as a menu bar app, never shown, for the editing keys
    /// in text fields. It holds nothing the app's menu does: a pop-up menu
    /// sharing key equivalents with the main menu closed as soon as it
    /// opened (0.8.5). ⌘Q, ⌘, and ⌘W are answered by `appKeys()` instead.
    func makeHidden() -> NSMenu {
        let main = NSMenu()
        for submenu in [NSMenu(title: "Space Command"), Self.editMenu()] {
            let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
            item.submenu = submenu
            main.addItem(item)
        }
        return main
    }

    /// Edit, with Find › Find… (⌘F) in app mode, where the HIG puts it.
    /// Search filters the list rather than stepping through matches, so
    /// there's no Find Next or Find Previous.
    private static func editMenu(search: (() -> Void)? = nil) -> NSMenu {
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
        if let search {
            edit.addItem(.separator())
            let find = NSMenu(title: "Find")
            find.addItem(ClosureMenuItem(title: "Find…", keyEquivalent: "f", handler: search))
            let item = NSMenuItem(title: "Find", action: nil, keyEquivalent: "")
            item.submenu = find
            edit.addItem(item)
        }
        return edit
    }

    /// ⌘Q and ⌘, wherever the app has the keyboard: the panel, Settings,
    /// About. ⌘W closes a window with a close button, such as Settings; the
    /// panel and About answer it themselves. Returns the monitor, to keep.
    func appKeys() -> Any? {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.numericPad, .function, .capsLock]) == .command else { return event }
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "q":
                NSApp.terminate(nil)
                return nil
            case ",":
                MainActor.assumeIsolated { showSettings() }
                return nil
            case "w":
                let closed = MainActor.assumeIsolated {
                    guard let window = NSApp.keyWindow,
                          window.standardWindowButton(.closeButton)?.isHidden == false else { return false }
                    window.performClose(nil)
                    return true
                }
                return closed ? nil : event
            default:
                return event
            }
        }
    }
}

/// The menu bar item. Left-click goes to the panel; right-click opens the
/// app's menu. The tray popover is out of scope until it comes back
/// (PLAN.md, Future). An `NSStatusItem` rather than `MenuBarExtra`, which
/// can't tell the two clicks apart (docs/architecture.md, UI surface).
@MainActor
final class StatusItemController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu: AppMenu
    private let panelClick: () -> Void
    /// Focus for the #p0s, or Remove Focus, leading the menu while the dot shows.
    var p0Items: () -> [NSMenuItem] = { [] }

    /// The open `#p0` items' text. The Terracotta dot shows beside the
    /// mark while there are any, unless it's turned off or in Quiet Mode,
    /// with a tooltip that counts them, or names the one.
    var p0: [String] = [] {
        didSet { if p0 != oldValue { updateDot() } }
    }
    var quiet = false {
        didSet { updateDot() }
    }
    /// Settings › General › Show a dot in the menu bar for #p0 tasks.
    var dotAllowed = true {
        didSet { updateDot() }
    }
    /// Settings › General › Menu bar icon.
    var look = Preferences.MenuBarIcon.monochrome {
        didSet { updateDot() }
    }
    /// App mode: the dot shows as a Dock badge too.
    var appMode = false {
        didSet { updateDot() }
    }

    private var dotShows: Bool { !p0.isEmpty && dotAllowed && !quiet }

    private func updateDot() {
        let shows = dotShows
        item.isVisible = look != .hidden
        item.button?.image = MenuBarMark.image(dot: shows, colour: look == .colour)
        item.button?.toolTip = !shows ? nil : p0.count == 1 ? "1 #p0: \(p0[0])" : "\(p0.count) #p0 tasks"
        // Whenever the app is in the Dock (panel.md, question 94).
        NSApp.dockTile.badgeLabel = shows && appMode ? "\(p0.count)" : nil
    }

    /// `panelClick` shows the panel, brings it forward when it's covered,
    /// or puts it away when it's in front.
    init(menu: AppMenu, panelClick: @escaping () -> Void) {
        self.menu = menu
        self.panelClick = panelClick
        super.init()

        if let button = item.button {
            button.image = MenuBarMark.image(dot: false)
            button.setAccessibilityLabel("Space Command")
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        // Increase Contrast draws Colour as Monochrome, so redraw when it changes.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateDot() }
        }
    }

    @objc private func clicked() {
        guard let button = item.button else { return }
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            // Attached only for this click, so left-clicks keep the action.
            item.menu = menu.make(p0: dotShows ? p0Items() : [])
            button.performClick(nil)
            item.menu = nil
        } else {
            panelClick()
        }
    }
}

/// The ␣⌘ glyph from `favicon.svg`, smaller, with lighter strokes and a
/// tighter gap for the menu bar, drawn in the label colour with an optional
/// Terracotta dot, as one non-template image (the look chosen in
/// `spikes/menubar-dot`). Colour draws the ␣ in Sage, on every ground, and
/// the ⌘ in the label colour (look B, `mocks/menubar-colour.html`).
enum MenuBarMark {
    private static func svg(_ path: String) -> String {
        """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="8.5 18 48 28" width="24" height="14">
        <g fill="none" stroke="black" stroke-linecap="round" stroke-linejoin="round">\(path)</g></svg>
        """
    }

    private static let spacePath = #"<path d="M12 36.5v6.5h13v-6.5" stroke-width="2.6"/>"#
    private static let commandPath = #"<path transform="translate(27 17) scale(1.25)" stroke-width="2" d="M18 3a3 3 0 0 0-3 3v12a3 3 0 0 0 3 3 3 3 0 0 0 3-3 3 3 0 0 0-3-3H6a3 3 0 0 0-3 3 3 3 0 0 0 3 3 3 3 0 0 0 3-3V6a3 3 0 0 0-3-3 3 3 0 0 0-3 3 3 3 0 0 0 3 3h12a3 3 0 0 0 3-3 3 3 0 0 0-3-3z"/>"#

    private static func glyph(_ path: String) -> NSImage {
        let image = NSImage(data: Data(svg(path).utf8)) ?? NSImage()
        image.size = NSSize(width: 24, height: 14)
        return image
    }

    private static let space = glyph(spacePath)
    private static let command = glyph(commandPath)

    /// The bright tone on a dark menu bar, the deeper one on a light one.
    private static let terracotta = Palette.ns(Palette.terracotta)
    private static let sage = Palette.ns(Palette.sage)

    /// Drawn at display time, so the colours follow the menu bar's
    /// appearance. Under Increase Contrast, Colour draws as Monochrome.
    static func image(dot: Bool, colour: Bool = false) -> NSImage {
        let image = NSImage(size: NSSize(width: dot ? 32 : 24, height: 14), flipped: false) { _ in
            let rect = NSRect(x: 0, y: 0, width: 24, height: 14)
            let colour = colour && !NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
            for (glyph, tint) in [(space, colour ? sage : NSColor.labelColor), (command, NSColor.labelColor)] {
                // Each part tinted on its own layer, so one tint doesn't spill onto the other.
                let part = NSImage(size: rect.size, flipped: false) { bounds in
                    glyph.draw(in: bounds)
                    tint.set()
                    bounds.fill(using: .sourceAtop)
                    return true
                }
                part.draw(in: rect)
            }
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

#if DEBUG
extension MenuBarMark {
    /// `--mark-png`: Monochrome and Colour, each without and with the dot,
    /// on a light bar (top) and a dark one (bottom), at 4×.
    static func writeSheet(to url: URL) {
        let scale: CGFloat = 4
        let cell = NSSize(width: 44, height: 22)
        let size = NSSize(width: cell.width * 4, height: cell.height * 2)
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale),
                                            pixelsHigh: Int(size.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
                                            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
                                            bitsPerPixel: 0) else { return }
        bitmap.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        for (row, name) in [NSAppearance.Name.aqua, .darkAqua].enumerated() {
            NSAppearance(named: name)?.performAsCurrentDrawingAppearance {
                let y = size.height - CGFloat(row + 1) * cell.height
                (row == 0 ? NSColor(white: 0.93, alpha: 1) : NSColor(white: 0.16, alpha: 1)).setFill()
                NSRect(x: 0, y: y, width: size.width, height: cell.height).fill()
                for (column, (colour, dot)) in [(false, false), (false, true), (true, false), (true, true)].enumerated() {
                    let image = image(dot: dot, colour: colour)
                    image.draw(in: NSRect(x: CGFloat(column) * cell.width + 6, y: y + 4, width: image.size.width, height: 14))
                }
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        try? bitmap.representation(using: .png, properties: [:])?.write(to: url)
    }
}
#endif
