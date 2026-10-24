import CoreGraphics

/// Where a docked panel sits: flush with its side of the screen's usable
/// area, the menu bar and the Dock (or the screen's bottom), at full height
/// unless its top or bottom edge was dragged (docs/design/panel.md, Docked is
/// flush, and Keep in front gets three choices).
public enum DockedFrame {
    /// The shortest a docked panel gets, when the screen has room.
    public static let minHeight: CGFloat = 320
    /// A dragged edge let go this close to the screen's edge goes flush.
    public static let snap: CGFloat = 16

    /// A height kept apart from full: the gap from the usable area's top to
    /// the panel's, and its height.
    public struct Height: Equatable, Sendable {
        public var top: CGFloat
        public var height: CGFloat

        public init(top: CGFloat, height: CGFloat) {
            self.top = top
            self.height = height
        }
    }

    /// The frame docked to `left` or the right of `visible`, `width` wide
    /// (no wider than the screen), at `height` clamped to the screen, or
    /// full height when it's nil.
    public static func frame(in visible: CGRect, left: Bool, width: CGFloat, height: Height?) -> CGRect {
        let width = min(width, visible.width)
        let x = left ? visible.minX : visible.maxX - width
        let (top, tall) = clamped(height, to: visible)
        return CGRect(x: x, y: visible.maxY - top - tall, width: width, height: tall)
    }

    /// The height to keep after its top or bottom edge was let go at
    /// `frame`: nil once both edges are flush (within `snap`).
    public static func height(after frame: CGRect, in visible: CGRect) -> Height? {
        var top = max(0, visible.maxY - frame.maxY)
        var bottom = max(0, frame.minY - visible.minY)
        if top <= snap { top = 0 }
        if bottom <= snap { bottom = 0 }
        guard top > 0 || bottom > 0 else { return nil }
        let (keptTop, tall) = clamped(Height(top: top, height: visible.height - top - bottom), to: visible)
        return keptTop == 0 && tall == visible.height ? nil : Height(top: keptTop, height: tall)
    }

    private static func clamped(_ height: Height?, to visible: CGRect) -> (top: CGFloat, height: CGFloat) {
        guard let height else { return (0, visible.height) }
        let tall = min(max(height.height, min(minHeight, visible.height)), visible.height)
        return (min(max(height.top, 0), visible.height - tall), tall)
    }

    /// The panel's corners: square on the side it's docked to, and whether
    /// its top and bottom are flush with the menu bar and the screen's
    /// bottom. The inner corners stay rounded even when flush.
    public struct Corners: Equatable, Sendable {
        public var topLeft = false
        public var topRight = false
        public var bottomLeft = false
        public var bottomRight = false
        public var flushTop = false
        public var flushBottom = false

        public init(topLeft: Bool = false, topRight: Bool = false, bottomLeft: Bool = false, bottomRight: Bool = false,
                    flushTop: Bool = false, flushBottom: Bool = false) {
            self.topLeft = topLeft
            self.topRight = topRight
            self.bottomLeft = bottomLeft
            self.bottomRight = bottomRight
            self.flushTop = flushTop
            self.flushBottom = flushBottom
        }

        /// None square: a floating panel.
        public static let rounded = Corners()
    }

    /// Which corners of a docked `frame` meet the edge of `visible`: the
    /// two on its side; and whether its top and bottom are flush, where the
    /// inner corners stay rounded (the user, T96).
    public static func squareCorners(of frame: CGRect, in visible: CGRect, left: Bool) -> Corners {
        Corners(topLeft: left, topRight: !left, bottomLeft: left, bottomRight: !left,
                flushTop: frame.maxY >= visible.maxY - 0.5, flushBottom: frame.minY <= visible.minY + 0.5)
    }
}

/// Settings › General › Keep panel in front: whether the panel floats over
/// other apps' windows. When docked is the default.
public enum KeepInFront: String, CaseIterable, Sendable {
    case never, whenDocked, always

    /// The old switch: on read as Always, off as When docked.
    public init(oldSwitch on: Bool) {
        self = on ? .always : .whenDocked
    }

    /// Whether the panel floats, docked or let go.
    public func floats(docked: Bool) -> Bool {
        switch self {
        case .never: false
        case .whenDocked: docked
        case .always: true
        }
    }
}
