import AppKit
import SwiftUI

/// The dockable panel: floating, non-activating, attached to the left or
/// right edge of a screen at its full height. Dragging it toward the other
/// edge docks it there. It slides in from its edge (Reduce Motion: fades in
/// place) and takes keys without pulling the app in front of your work.
@MainActor
final class DockPanel: NSObject, NSWindowDelegate {
    enum Edge: String { case left, right }

    private static let width: CGFloat = 360
    private static let gap: CGFloat = 8
    private static let edgeKey = "panel.edge"

    private let panel: Panel
    private var edge: Edge {
        get { Edge(rawValue: UserDefaults.standard.string(forKey: Self.edgeKey) ?? "") ?? .right }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: Self.edgeKey) }
    }
    private var moving = false

    override init() {
        panel = Panel(contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 600),
                      styleMask: [.borderless, .nonactivatingPanel, .resizable], backing: .buffered, defer: true)
        super.init()
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        let host = NSHostingView(rootView: PanelView())
        // The panel's frame is the dock's to set. Left to itself, the hosting
        // view sizes the window to its content, which floats it mid-screen.
        host.sizingOptions = []
        panel.contentView = host
    }

    var isShown: Bool { panel.isVisible }

    func toggle() {
        isShown ? hide() : show()
    }

    func show() {
        guard !panel.isVisible else { return panel.makeKey() }
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        guard let screen else { return }
        let docked = frame(on: screen, edge: edge)
        panel.makeKeyAndOrderFront(nil)
        animate(to: docked, from: offscreen(docked, on: screen), appearing: true)
    }

    func hide() {
        guard panel.isVisible, let screen = panel.screen else { return panel.orderOut(nil) }
        animate(to: offscreen(panel.frame, on: screen), from: panel.frame, appearing: false)
    }

    // MARK: Docking

    private func frame(on screen: NSScreen, edge: Edge) -> NSRect {
        let visible = screen.visibleFrame.insetBy(dx: Self.gap, dy: Self.gap)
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
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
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
                }
            }
        }
    }

    /// After a drag, docks to whichever edge of the screen it was let go
    /// nearer to.
    func windowDidMove(_ notification: Notification) {
        guard !moving, NSEvent.pressedMouseButtons == 0, let screen = panel.screen else { return }
        edge = panel.frame.midX < screen.visibleFrame.midX ? .left : .right
        moving = true
        panel.setFrame(frame(on: screen, edge: edge), display: true, animate: true)
        moving = false
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        guard let screen = panel.screen else { return }
        panel.setFrame(frame(on: screen, edge: edge), display: true)
    }
}

/// A borderless panel that can still be key, for ⌘F search and the
/// keyboard, without activating the app.
private final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        // Esc puts search away first, once there's search; until then it
        // leaves the panel open, since it's meant to stay while you work.
    }
}

struct PanelView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(nsImage: AppMark.image)
                    .resizable()
                    .frame(width: 24, height: 24)
                Text("Today")
                    .font(Typeface.ui(16, weight: .semibold))
                    .foregroundStyle(Palette.text)
                Spacer()
            }
            .padding(.horizontal, 4)
            Spacer()
        }
        .padding(EdgeInsets(top: 14, leading: 12, bottom: 12, trailing: 12))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Solid charcoal, not Liquid Glass: an anchor, not a toy.
        .background(Palette.base, in: .rect(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Palette.edge))
    }
}
