import CoreGraphics

/// Where a docked panel sits: flush with its side of the screen's usable
/// area, the menu bar and the Dock (or the screen's bottom), at full height.
/// Dragging its top or bottom edge floats it (docs/design/panel.md, Resizing
/// a docked panel undocks it).
public enum DockedFrame {
    /// The shortest a panel gets from a drag, when the screen has room.
    public static let minHeight: CGFloat = 320

    /// The frame docked to `left` or the right of `visible`, `width` wide
    /// (no wider than the screen), at full height.
    public static func frame(in visible: CGRect, left: Bool, width: CGFloat) -> CGRect {
        let width = min(width, visible.width)
        let x = left ? visible.minX : visible.maxX - width
        return CGRect(x: x, y: visible.minY, width: width, height: visible.height)
    }

    /// Whether a docked panel resized to `frame` stays docked: only its inner
    /// side edge moved. Moving the top, the bottom or the edge against the
    /// screen floats it.
    public static func staysDocked(_ frame: CGRect, in visible: CGRect, left: Bool) -> Bool {
        let side = left ? frame.minX - visible.minX : frame.maxX - visible.maxX
        return abs(side) < 0.5 && abs(frame.minY - visible.minY) < 0.5 && abs(frame.maxY - visible.maxY) < 0.5
    }

    /// `frame` let go with its bottom edge below `visible`: its top stays and
    /// it shortens to fit, no shorter than `minHeight` (or `frame`'s own height,
    /// if that's already shorter), which moves the top up if it has to.
    public static func shortened(_ frame: CGRect, toFit visible: CGRect) -> CGRect {
        guard frame.minY < visible.minY else { return frame }
        let height = min(max(frame.maxY - visible.minY, min(minHeight, frame.height)), visible.height)
        return CGRect(x: frame.minX, y: visible.minY, width: frame.width, height: height)
    }

    /// `frame` with its top edge moved to `y`, its bottom left where it is:
    /// no higher than the usable area's top, and no shorter than `minHeight`
    /// (or `frame`'s own height, if that's already shorter).
    public static func frame(_ frame: CGRect, topAt y: CGFloat, in visible: CGRect) -> CGRect {
        let lowest = frame.minY + min(minHeight, frame.height)
        let top = max(min(y, visible.maxY), lowest)
        return CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: top - frame.minY)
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
