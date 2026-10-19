import CoreGraphics

/// What a click on the menu bar mark (or the panel hotkey) does to the
/// panel, decided from what's on screen rather than from key status, which
/// goes stale: after sleep or a lock screen the panel can sit uncovered
/// without the keyboard, and a click that only brought it forward did
/// nothing you could see (BUGS.md, the overnight bug, 0.65.4).
public enum PanelToggle: Equatable, Sendable {
    /// Up here and uncovered: put it away.
    case hide
    /// Up here but covered by another window at its level: bring it forward.
    case bringForward
    /// Hidden, or up on another desktop or display: bring it here.
    case bringHere

    /// A window in the window server's list, front to back.
    public struct Window: Equatable, Sendable {
        public var number: Int
        public var bounds: CGRect
        public var layer: Int
        public var alpha: Double

        public init(number: Int, bounds: CGRect, layer: Int, alpha: Double = 1) {
            self.number = number
            self.bounds = bounds
            self.layer = layer
            self.alpha = alpha
        }
    }

    /// How much two windows have to overlap, each way, to count as covering.
    static let minimumOverlap: CGFloat = 8

    /// `here`: AppKit says the panel is visible on this desktop and display.
    /// `onScreen`: the window server's on-screen list, front to back, from
    /// the front down to the panel, or nil when it couldn't be read.
    /// `isKey`: the fallback when there's no list. `broughtForward`: the
    /// last click brought it forward and nothing has come forward since,
    /// so if it still reads as covered, the click hides it instead: every
    /// click does something visible.
    public static func decide(panel: Int, here: Bool, onScreen: [Window]?, isKey: Bool,
                              broughtForward: Bool) -> PanelToggle {
        guard here else { return .bringHere }
        let covered: Bool
        if let onScreen {
            // AppKit's visible but not on screen: a stale desktop after sleep.
            guard let own = onScreen.firstIndex(where: { $0.number == panel }) else { return .bringHere }
            covered = isCovered(onScreen[own], by: onScreen[..<own])
        } else {
            covered = !isKey
        }
        return covered && !broughtForward ? .bringForward : .hide
    }

    /// Covered by a window above it at its own level. A window at a higher
    /// level (the Dock, the menu bar, another app's floating panel or an
    /// invisible overlay) doesn't count: bringing the panel forward can't
    /// get it above those.
    static func isCovered(_ panel: Window, by above: some Collection<Window>) -> Bool {
        above.contains { window in
            guard window.layer == panel.layer, window.alpha > 0 else { return false }
            let overlap = window.bounds.intersection(panel.bounds)
            return !overlap.isNull && overlap.width >= minimumOverlap && overlap.height >= minimumOverlap
        }
    }
}
