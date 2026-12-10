import AppKit
import ImageIO
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI
import UniformTypeIdentifiers

/// The result, with a Sage edge; the original, in Dim, with a Faint one.
/// All of it shows: past about half the panel's height it scrolls in its
/// own box, so a long list copied from a session can be read in full.
struct ClipPreview: View {
    let text: String
    let original: Bool
    let mono: Bool
    let toggle: () -> Void
    @Environment(\.panelHeight) private var panelHeight
    @Environment(\.colorScheme) private var colorScheme
    @State private var height: CGFloat = 0

    var body: some View {
        // The original reads Dim with a Faint edge; the result, Text with Sage.
        ScrollView {
            PreviewText(text: text, font: mono ? Typeface.nsCode() : Typeface.nsBody(),
                        colour: NSColor(original ? Palette.dim : Palette.text), link: NSColor(Palette.sage),
                        help: original ? "Show the result" : "Show the original", scheme: colorScheme, click: toggle)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollIndicators(.automatic)
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(height, panelHeight / 2))
        .background(Palette.overlay, in: .rect(cornerRadius: 7))
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 7, bottomLeadingRadius: 7)
                .fill(original ? Palette.faint : Palette.sage)
                .frame(width: 2)
                .allowsHitTesting(false)
        }
    }
}

/// The preview's text, in AppKit, so a link can underline on hover, which
/// SwiftUI's Text can't do (docs/design/clipboard.md, Copied URLs). Links are
/// Sage, with no underline at rest. A click on one opens it; a click anywhere
/// else, its margins included, is `click`. Nothing in it can be selected and
/// it never takes the keyboard, so ⌘C and the list's keys still reach the panel.
struct PreviewText: NSViewRepresentable {
    let text: String
    let font: NSFont
    let colour: NSColor
    let link: NSColor
    let help: String
    /// Only so a change of appearance redraws its resolved colours.
    let scheme: ColorScheme
    let click: () -> Void

    private static let margins = NSSize(width: 12, height: 10)
    private static let linkKey = NSAttributedString.Key("spaceCommand.previewLink")
    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    final class LinkText: NSTextView {
        var click: () -> Void = {}
        private var hovered: NSRange?

        override var acceptsFirstResponder: Bool { false }
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func menu(for event: NSEvent) -> NSMenu? { nil }
        // Only ever the arrow or, set below, the pointing hand.
        override func resetCursorRects() {}
        override func cursorUpdate(with event: NSEvent) { hover(at: event) }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .cursorUpdate, .activeAlways, .inVisibleRect],
                                           owner: self))
        }

        override func mouseMoved(with event: NSEvent) { hover(at: event) }
        override func mouseEntered(with event: NSEvent) { hover(at: event) }
        override func mouseExited(with event: NSEvent) { underline(nil) }

        // Taken from the text view's own handling: nothing here selects.
        override func mouseDown(with event: NSEvent) {}
        override func mouseDragged(with event: NSEvent) {}

        override func mouseUp(with event: NSEvent) {
            let place = convert(event.locationInWindow, from: nil)
            guard bounds.contains(place) else { return }
            if let (url, _) = link(at: place) {
                NSWorkspace.shared.open(url)
            } else {
                click()
            }
        }

        private func hover(at event: NSEvent) {
            let found = link(at: convert(event.locationInWindow, from: nil))
            underline(found?.1)
            (found == nil ? NSCursor.arrow : NSCursor.pointingHand).set()
        }

        /// The link under `place`: a character's own box, not just the
        /// nearest character, so the blank end of a line isn't a link.
        private func link(at place: NSPoint) -> (URL, NSRange)? {
            guard let layoutManager, let textContainer, let textStorage, textStorage.length > 0 else { return nil }
            let inContainer = NSPoint(x: place.x - textContainerOrigin.x, y: place.y - textContainerOrigin.y)
            var fraction: CGFloat = 0
            let index = layoutManager.characterIndex(for: inContainer, in: textContainer, fractionOfDistanceBetweenInsertionPoints: &fraction)
            guard index < textStorage.length else { return nil }
            let glyphs = layoutManager.glyphRange(forCharacterRange: NSRange(location: index, length: 1), actualCharacterRange: nil)
            guard layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer).contains(inContainer) else { return nil }
            var range = NSRange()
            guard let url = textStorage.attribute(PreviewText.linkKey, at: index, effectiveRange: &range) as? URL else { return nil }
            return (url, range)
        }

        /// A temporary attribute, so the text itself never changes.
        func underline(_ range: NSRange?) {
            guard range != hovered, let layoutManager else { return }
            if let hovered, let length = textStorage?.length, NSMaxRange(hovered) <= length {
                layoutManager.removeTemporaryAttribute(.underlineStyle, forCharacterRange: hovered)
            }
            hovered = range
            if let range {
                layoutManager.addTemporaryAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, forCharacterRange: range)
            }
        }

        func forgetHover() { hovered = nil }
    }

    func makeNSView(context: Context) -> LinkText {
        // TextKit 1: a layout manager from the start, for the hit tests and
        // temporary attributes above.
        let storage = NSTextStorage()
        let layout = NSLayoutManager()
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        let view = LinkText(frame: .zero, textContainer: container)
        view.isEditable = false
        view.isSelectable = false
        view.drawsBackground = false
        view.isVerticallyResizable = false
        view.isHorizontallyResizable = false
        view.textContainerInset = Self.margins
        return view
    }

    func updateNSView(_ view: LinkText, context: Context) {
        view.click = click
        view.toolTip = help
        let new = attributed
        if view.textStorage?.isEqual(to: new) != true {
            view.forgetHover()
            view.textStorage?.setAttributedString(new)
            view.invalidateIntrinsicContentSize()
        }
        #if DEBUG
        // `--hover-link`: draws the first link hovered, for `--snapshot`.
        if CommandLine.arguments.contains("--hover-link"), let storage = view.textStorage {
            storage.enumerateAttribute(Self.linkKey, in: NSRange(location: 0, length: storage.length)) { value, range, stop in
                guard value != nil else { return }
                view.underline(range)
                stop.pointee = true
            }
        }
        #endif
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView view: LinkText, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, let layout = view.layoutManager, let container = view.textContainer else { return nil }
        container.size = NSSize(width: max(width - Self.margins.width * 2, 1), height: .greatestFiniteMagnitude)
        layout.ensureLayout(for: container)
        return CGSize(width: width, height: ceil(layout.usedRect(for: container).height) + Self.margins.height * 2)
    }

    private var attributed: NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4
        let out = NSMutableAttributedString(string: text, attributes: [.font: font, .foregroundColor: colour, .paragraphStyle: paragraph])
        Self.detector?.enumerateMatches(in: text, range: NSRange(location: 0, length: out.length)) { match, _, _ in
            guard let match, let url = match.url, ["http", "https", "mailto"].contains(url.scheme?.lowercased() ?? "") else { return }
            out.addAttributes([Self.linkKey: url, .foregroundColor: link], range: match.range)
        }
        return out
    }
}
