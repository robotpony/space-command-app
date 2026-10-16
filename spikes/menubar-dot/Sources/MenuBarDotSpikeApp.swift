import AppKit
import SwiftUI

// Spike: the menu bar mark (the ␣⌘ glyph as a template image) with a Terracotta dot
// when any #p0 exists. Four ways to build it, side by side, to compare on light, dark,
// tinted and highlighted menu bars. Each item's menu names its variant.
//
//   A  template mark only (the no-#p0 state)
//   B  template mark, with the dot as a separate subview of the status button
//   C  one non-template image, mark drawn in the label colour plus the dot
//   D  SwiftUI MenuBarExtra, label = template mark + non-template dot image
//   E  SwiftUI MenuBarExtra, label = C's single combined image

@main
struct MenuBarDotSpikeApp: App {
    @NSApplicationDelegateAdaptor private var delegate: Delegate

    var body: some Scene {
        MenuBarExtra {
            Text("D · SwiftUI MenuBarExtra, template mark + dot image")
            Divider()
            Button("Quit") { NSApp.terminate(nil) }
        } label: {
            HStack(spacing: 2) {
                Image(nsImage: Mark.template)
                Image(nsImage: Mark.dot)
            }
        }
        MenuBarExtra {
            Text("E · SwiftUI MenuBarExtra, one combined image")
            Divider()
            Button("Quit") { NSApp.terminate(nil) }
        } label: {
            Image(nsImage: Mark.combined)
        }
    }
}

enum Mark {
    /// The glyph paths from favicon.svg, with lighter strokes for the menu bar (about 1.3pt
    /// rendered, near the system icons) than the app icon uses (3.6 and 2.6, about 2pt).
    static let svg = """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="7 18 49 28" width="28" height="16">
    <g fill="none" stroke="black" stroke-linecap="round" stroke-linejoin="round">
    <path d="M9.5 36.5v6.5h13v-6.5" stroke-width="2.3"/>
    <path transform="translate(27 17) scale(1.25)" stroke-width="1.75" d="M18 3a3 3 0 0 0-3 3v12a3 3 0 0 0 3 3 3 3 0 0 0 3-3 3 3 0 0 0-3-3H6a3 3 0 0 0-3 3 3 3 0 0 0 3 3 3 3 0 0 0 3-3V6a3 3 0 0 0-3-3 3 3 0 0 0-3 3 3 3 0 0 0 3 3h12a3 3 0 0 0 3-3 3 3 0 0 0-3-3z"/>
    </g></svg>
    """

    static let template: NSImage = {
        let image = NSImage(data: Data(svg.utf8)) ?? NSImage()
        image.size = NSSize(width: 28, height: 16)
        image.isTemplate = true
        return image
    }()

    /// Terracotta from the palette: the bright tone on a dark menu bar, the deeper one on a light one.
    static let terracotta = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.0, green: 0.392, blue: 0.353, alpha: 1)   // #ff645a
            : NSColor(srgbRed: 0.839, green: 0.227, blue: 0.192, alpha: 1) // #d63a31
    }

    /// A 6pt dot, drawn at display time so it follows the menu bar's appearance.
    static let dot: NSImage = {
        let image = NSImage(size: NSSize(width: 6, height: 16), flipped: false) { rect in
            terracotta.setFill()
            NSBezierPath(ovalIn: NSRect(x: 0, y: (rect.height - 6) / 2, width: 6, height: 6)).fill()
            return true
        }
        image.isTemplate = false
        return image
    }()

    /// Variant C: the whole mark in one non-template image, the glyph filled with the label colour.
    static let combined: NSImage = {
        let image = NSImage(size: NSSize(width: 36, height: 16), flipped: false) { _ in
            let glyph = NSRect(x: 0, y: 0, width: 28, height: 16)
            template.draw(in: glyph)
            NSColor.labelColor.set()
            glyph.fill(using: .sourceAtop)
            terracotta.setFill()
            NSBezierPath(ovalIn: NSRect(x: 30, y: 5, width: 6, height: 6)).fill()
            return true
        }
        image.isTemplate = false
        return image
    }()
}

@MainActor final class Delegate: NSObject, NSApplicationDelegate {
    var items: [NSStatusItem] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Status items line up right to left in creation order, so add C, then B, then A.
        add("C · one non-template image, mark in the label colour + dot") { $0.image = Mark.combined }
        add("B · template mark, dot as a subview") { button in
            button.image = Mark.template
            button.imagePosition = .imageLeading
            button.title = "  " // room for the dot
            let dot = NSImageView(image: Mark.dot)
            dot.translatesAutoresizingMaskIntoConstraints = false
            button.addSubview(dot)
            NSLayoutConstraint.activate([
                dot.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -3),
                dot.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            ])
        }
        add("A · template mark only (no #p0)") { $0.image = Mark.template }
    }

    private func add(_ name: String, _ configure: (NSStatusBarButton) -> Void) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button { configure(button) }
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: name, action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        items.append(item)
    }
}
