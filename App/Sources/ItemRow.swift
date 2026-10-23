import SpaceCommandCore
import SwiftUI

/// One item shape everywhere (docs/design/README.md): the box or ring, the text at
/// full width with its tags as chips where they were written, and context on
/// a faint line underneath. Clicking the row reveals `detail` in place; the
/// box is its own control.
struct ItemRow<Detail: View>: View {
    let item: Item
    /// Project and source, when the row isn't already under them.
    var context: String?
    /// Tags to leave out. None by default: a row shows its line as written,
    /// each tag where it is (docs/design/tasks.md, Tags stay where they're
    /// written, question 40).
    var hides: (TagRole) -> Bool = TaggedText.hidesNone
    /// Completes or reopens the item. Without it, the box is just a marker.
    var onToggle: (() -> Void)?
    /// Opens the item in its editor: a click on a row without detail, a
    /// double-click on one with it.
    var onOpen: (() -> Void)?
    /// While picking a focus, a click on the row picks it instead, and
    /// hovering outlines it in Leaf. The box still completes.
    var onPick: (() -> Void)?
    /// Picked with the arrow keys: a Sage ring, or Leaf while picking a
    /// focus, since Return then picks it.
    var selected = false
    /// A click selects the row too, before it expands or opens.
    var onSelect: (() -> Void)?
    /// Text in Dim: a row tracked in another project, read-only here, or a
    /// snoozed one search found.
    var dim = false
    @ViewBuilder var detail: () -> Detail

    @State private var expanded = false
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ItemMarker(kind: item.kind, done: item.isDone, test: item.testState, onToggle: onToggle)
                .frame(width: 18, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                // Folded to two lines until the row is opened.
                TaggedText(text: item.displayText, done: item.isDone, hides: hides, dim: dim,
                           lineLimit: expanded || TaggedText.unfolds ? nil : 2)
                if let context {
                    Text(context)
                        .font(Typeface.meta())
                        .foregroundStyle(Palette.faint)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                if expanded {
                    detail()
                        .padding(.top, 6)
                        .transition(Motion.reveal)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 4)
        .background(hovering && onPick == nil ? Palette.overlay : .clear, in: .rect(cornerRadius: 7))
        .overlay {
            if hovering && onPick != nil || selected {
                RoundedRectangle(cornerRadius: 7).strokeBorder((onPick != nil ? Palette.leaf : Palette.sage).opacity(0.6))
            }
        }
        .contentShape(.rect)
        .onHover { hovering = $0 }
        // Esc, or another row picked, folds it back.
        .onChange(of: selected) { _, now in
            if !now, expanded { withAnimation(Motion.open) { expanded = false } }
        }
        .onTapGesture {
            if let onPick { return onPick() }
            onSelect?()
            guard Detail.self != EmptyView.self else { return onOpen?() ?? () }
            withAnimation(Motion.open) { expanded.toggle() }
        }
        // The first click of the pair shows the actions for a moment and
        // the second puts them away, as it opens (docs/design/tasks.md).
        .simultaneousGesture(TapGesture(count: 2).onEnded {
            guard onPick == nil, Detail.self != EmptyView.self else { return }
            onOpen?()
        })
    }
}

extension ItemRow where Detail == EmptyView {
    init(item: Item, context: String? = nil, hides: @escaping (TagRole) -> Bool = TaggedText.hidesNone,
         onToggle: (() -> Void)? = nil, onOpen: (() -> Void)? = nil, onPick: (() -> Void)? = nil, selected: Bool = false,
         onSelect: (() -> Void)? = nil, dim: Bool = false) {
        self.init(item: item, context: context, hides: hides, onToggle: onToggle, onOpen: onOpen, onPick: onPick,
                  selected: selected, onSelect: onSelect, dim: dim) {
            EmptyView()
        }
    }
}

/// A box for tasks, a Sage ring for ideas. Done fills the box with Moss.
struct ItemMarker: View {
    let kind: ItemKind
    let done: Bool
    /// A test file's box, which has three states: passed is ticked in Moss,
    /// failed is crossed in Terracotta, not run is empty.
    var test: TestState? = nil
    var onToggle: (() -> Void)?
    @State private var hovering = false
    @Environment(\.refused) private var refused

    /// An open idea: its ring, which isn't a control.
    private var ring: Bool { kind == .idea && !done }

    var body: some View {
        // One shape for both, so an idea made a task morphs its ring into
        // the box (docs/design/motion.md, Idea → task).
        if let onToggle {
            Button(action: onToggle) { mark }
                .buttonStyle(.plain)
                .allowsHitTesting(!ring)
                .onHover { hovering = $0 && !ring }
                .help(ring ? "" : test.map(Self.testHelp) ?? "")
                .accessibilityLabel(test.map(Self.testLabel) ?? (done ? "Reopen" : "Complete"))
                .accessibilityHidden(ring)
        } else {
            mark
        }
    }

    /// What a click does next, and ⌥-click.
    private static func testHelp(_ state: TestState) -> String {
        switch state {
        case .notRun: "Not run. Click to pass, ⌥-click to fail."
        case .pass: "Passed. Click to fail."
        case .fail: "Failed. Click to pass, ⌥-click to clear."
        }
    }

    private static func testLabel(_ state: TestState) -> String {
        switch state {
        case .notRun: "Not run"
        case .pass: "Passed"
        case .fail: "Failed"
        }
    }

    /// The 14 pt box, or the 12 pt Sage ring centred where it sits.
    private var mark: some View {
        let failed = test == .fail
        let fill = failed ? Palette.terracotta : done ? Palette.moss : Color.clear
        let edge = ring ? Palette.sage : refused || failed ? Palette.terracotta : done || hovering ? Palette.moss : Palette.faint
        let side: CGFloat = ring ? 12 : 14
        let corner: CGFloat = ring ? 6 : 4
        return RoundedRectangle(cornerRadius: corner)
            .strokeBorder(edge, lineWidth: 1.5)
            .background(fill, in: .rect(cornerRadius: corner))
            .overlay {
                if done || failed {
                    Image(systemName: failed ? "xmark" : "checkmark")
                        .font(.system(size: 8, weight: .heavy))
                        .foregroundStyle(Palette.base)
                }
            }
            .frame(width: side, height: side)
            .frame(width: 14, height: 14)
            .animation(Motion.morph, value: ring)
            // A 24pt hit area around the 14pt box.
            .padding(5)
            .contentShape(.rect)
            .padding(-5)
            .padding(.top, 2.5)
    }
}

/// An item's text with its tags drawn as chips, in place, and its inline
/// Markdown drawn as bold, italic and SF Mono code. Hidden tags (a section
/// heading's own `#todo`) are taken out with their space. Done strikes the
/// words through and takes the colour out of the chips: done isn't a
/// current priority.
struct TaggedText: View {
    let text: String
    var done = false
    var hides: (TagRole) -> Bool = Self.hidesNone
    var size: CGFloat = Typeface.bodySize
    var weight: Font.Weight = .regular
    /// Section labels sit in Dim.
    var dim = false
    /// At most this many lines, ending in "…", while the row is folded
    /// (docs/design/tasks.md, Long items). Chips stay where they're
    /// written, so a chip past the cut goes with the words. nil shows it all.
    var lineLimit: Int?
    @Environment(\.search) private var search
    @Environment(\.wikiNotes) private var wikiNotes
    @State private var fullHeight: CGFloat = 0
    @State private var limitHeight: CGFloat = .infinity
    @State private var width: CGFloat = 0

    /// Debug `--unfold`: every row, and the focus card, shows its whole
    /// text, for `--snapshot`.
    static var unfolds: Bool {
        #if DEBUG
        CommandLine.arguments.contains("--unfold")
        #else
        false
        #endif
    }

    /// Every tag shows, where it's written (question 40).
    nonisolated static func hidesNone(_ role: TagRole) -> Bool { false }

    /// A section heading's block tags: the box says these (a task, an idea,
    /// a failed test), and `#focus` says the section is the focus. Only
    /// headings hide them now.
    nonisolated static func hidesLifecycle(_ role: TagRole) -> Bool {
        role == .todo || role == .todone || role == .idea || role == .fail
    }

    var body: some View {
        Group {
            if let lineLimit, fullHeight > limitHeight + 1 {
                let words = segments.filter { if case .words = $0 { true } else { false } }
                styled(compose(segments, from: leadIn(words, lines: lineLimit))).lineLimit(lineLimit)
            } else {
                styled(compose(segments))
            }
        }
        .background(alignment: .topLeading) {
            // How tall it all is, and how tall the limit is, measured unseen.
            if let lineLimit {
                ZStack(alignment: .topLeading) {
                    compose(segments)
                        .fixedSize(horizontal: false, vertical: true)
                        .onGeometryChange(for: CGSize.self) { $0.size } action: {
                            fullHeight = $0.height
                            width = $0.width
                        }
                    Text(Array(repeating: "X", count: lineLimit).joined(separator: "\n"))
                        .font(Typeface.ui(size, weight: weight))
                        .fixedSize()
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { limitHeight = $0 }
                }
                .hidden()
            }
        }
    }

    /// Where folded words start while searching: a match past what two
    /// lines hold leads them, after "…" and a few words before it, so the
    /// row shows why it's there (docs/design/tasks.md, Search on Tasks).
    /// In characters of the words as shown; 0 leaves them as they are.
    private func leadIn(_ words: [Segment], lines: Int) -> Int {
        guard !search.isEmpty, width > 0 else { return 0 }
        let shown = words.map { segment -> String in
            guard case .words(let words) = segment else { return "" }
            return InlineMarkdown.spans(Self.trimmed(words)).map(\.text).joined()
        }.joined()
        guard let first = search.offsets(in: shown).first else { return 0 }
        // About half an em a character, less a margin for the "…".
        let fits = Int(width / (size * 0.5)) * lines - 12
        guard first.upperBound > fits else { return 0 }
        // A few words back, from the start of a word.
        let characters = Array(shown)
        var start = max(first.lowerBound - 16, 0)
        while start > 0, characters[start - 1] != " " { start -= 1 }
        return start
    }

    private static func trimmed(_ words: String) -> String {
        String(words.reversed().drop { $0 == " " }.reversed())
    }

    /// The words, with their inline Markdown, and the chips, as one Text,
    /// with what search found marked. `start` drops that many characters of
    /// the words as shown, for a "…" instead.
    private func compose(_ segments: [Segment], from start: Int = 0) -> Text {
        var skip = start
        return segments.indices.reduce(start > 0 ? Text("…").font(Typeface.ui(size, weight: weight)) : Text("")) { line, index in
            switch segments[index] {
            case .words(let words):
                // The space before a chip isn't struck through.
                let trimmed = Self.trimmed(words)
                // Only a space, as between two chips: it stays, so they
                // never touch.
                if trimmed.isEmpty { return skip > 0 ? line : line + Text(words).font(Typeface.ui(size, weight: weight)) }
                var spans = InlineMarkdown.spans(trimmed)
                while skip > 0, !spans.isEmpty {
                    let count = spans[0].text.count
                    if count <= skip {
                        skip -= count
                        spans.removeFirst()
                    } else {
                        spans[0].text = String(spans[0].text.dropFirst(skip))
                        skip = 0
                    }
                }
                guard !spans.isEmpty else { return line }
                let found = search.offsets(in: spans.map(\.text).joined())
                var offset = 0
                let styled = spans.reduce(Text("")) { text, span in
                    defer { offset += span.text.count }
                    let url = span.link.flatMap(URL.init(string:)) ?? span.wiki.flatMap { wikiNotes?.resolve($0) }
                    return text + Self.text(span, url: url, found: found, at: offset)
                        .font(span.code ? Typeface.mono(size - 1, weight: weight)
                                        : Typeface.ui(size, weight: span.bold ? (weight == .regular ? .semibold : .bold) : weight))
                        .italic(span.italic)
                }
                return line + styled
                    .foregroundStyle(done ? Palette.faint : dim ? Palette.dim : Palette.text)
                    .strikethrough(done, color: Palette.faint)
                    + Text(words.dropFirst(trimmed.count)).font(Typeface.ui(size, weight: weight))
            case .tag(let tag):
                // Before a search's lead-in, it goes with the words cut.
                if skip > 0 { return line }
                // A word joiner in the body font, so a line holding only a
                // chip keeps the text's line height, and the chip can't wrap
                // apart from it.
                return line + Text(lead(segments, index)).font(Typeface.ui(size, weight: weight))
                    + TagChip.text(tag, done: done, found: !search.isEmpty && search.matches(["#" + tag.raw]))
                    + (touches(segments, index + 1, \.first) ? Text(Self.gap).font(Typeface.ui(size, weight: weight)) : Text(""))
            case .mention(let handle):
                if skip > 0 { return line }
                return line + Text(lead(segments, index)).font(Typeface.ui(size, weight: weight))
                    + TagChip.text(mention: handle, done: done, found: !search.isEmpty && search.matches(["@" + handle]))
                    + (touches(segments, index + 1, \.first) ? Text(Self.gap).font(Typeface.ui(size, weight: weight)) : Text(""))
            }
        }
    }

    /// About 2.5 pt between a chip and a word or punctuation it touches: two
    /// hair spaces, held by word joiners so neither a line's start nor its
    /// end can take the gap.
    private static let gap = "\u{2060}\u{200A}\u{200A}\u{2060}"

    /// What goes before the chip at `index`: the gap when words touch it,
    /// except after an opening "(" or "[", which sits against the chip as
    /// ")" sits against its words (the user, 2026-10-23). A word joiner
    /// either way, so the chip never wraps apart from what's before it.
    private func lead(_ segments: [Segment], _ index: Int) -> String {
        guard touches(segments, index - 1, \.last) else { return "\u{2060}" }
        if case .words(let words) = segments[index - 1], words.last == "(" || words.last == "[" { return "\u{2060}" }
        return Self.gap
    }

    /// Whether the words at `index` meet the chip with no space between:
    /// their last character before it, or their first after it. A space
    /// already parts them, as it parts two chips.
    private func touches(_ segments: [Segment], _ index: Int, _ side: KeyPath<String, Character?>) -> Bool {
        guard segments.indices.contains(index), case .words(let words) = segments[index],
              let character = words[keyPath: side] else { return false }
        return !character.isWhitespace
    }

    private func styled(_ text: Text) -> some View {
        text
            .textRenderer(ChipRenderer())
            .fixedSize(horizontal: false, vertical: true)
            // Links keep the text's colour, underlined; a click on one opens
            // it, and a click anywhere else is the row's.
            .tint(done ? Palette.faint : dim ? Palette.dim : Palette.text)
            .environment(\.openURL, OpenURLAction { url in
                // A wiki link's note opens in its editor, as a row's file does.
                if url.isFileURL, let wikiNotes { wikiNotes.open(url) } else { NSWorkspace.shared.open(url) }
                return .handled
            })
            .help(links.joined(separator: "\n"))
    }

    /// A span as text, the runs in `found` marked (character offsets in the
    /// words, the span starting `at` one): a link carries its URL, so a
    /// click opens it. A wiki link that names no one note has none, and
    /// reads as plain text.
    private static func text(_ span: InlineMarkdown.Span, url: URL?, found: [Range<Int>], at offset: Int) -> Text {
        let characters = Array(span.text)
        // Each run of the span, cut where a mark starts or stops.
        var cuts = Set([0, characters.count])
        for range in found {
            for bound in [range.lowerBound - offset, range.upperBound - offset] where (0...characters.count).contains(bound) {
                cuts.insert(bound)
            }
        }
        let bounds = cuts.sorted()
        return zip(bounds, bounds.dropFirst()).reduce(Text("")) { text, piece in
            var attributed = AttributedString(String(characters[piece.0..<piece.1]))
            attributed.link = url
            let marked = found.contains { $0.contains(piece.0 + offset) }
            var run = Text(attributed)
            if url != nil { run = run.underline(color: Palette.faint) }
            return text + (marked ? run.customAttribute(SearchMark()) : run)
        }
    }

    /// Where the text's links go, for the tooltip.
    private var links: [String] {
        segments.flatMap { segment -> [String] in
            guard case .words(let words) = segment else { return [] }
            return InlineMarkdown.spans(words).compactMap(\.link)
        }
    }

    fileprivate enum Segment {
        case words(String)
        case tag(Tag)
        /// An `@handle`: who the task is assigned to or waiting on.
        case mention(String)
    }

    private var segments: [Segment] {
        let utf16 = Array(text.utf16)
        var segments: [Segment] = []
        var position = 0
        var words = ""
        // Tags and mentions in the order written; neither starts inside the other.
        let chips = (TagExtractor.tags(in: text).map { (range: $0.range, segment: Segment.tag($0)) }
            + MentionExtractor.matches(in: text).map { (range: $0.range, segment: Segment.mention($0.handle)) })
            .sorted { $0.range.lowerBound < $1.range.lowerBound }
        for chip in chips {
            words += String(decoding: utf16[position..<chip.range.lowerBound], as: UTF16.self)
            position = chip.range.upperBound
            if case .tag(let tag) = chip.segment, hides(tag.role) { continue }
            segments.append(.words(words))
            words = ""
            segments.append(chip.segment)
        }
        words += String(decoding: utf16[position...], as: UTF16.self)
        segments.append(.words(words))
        // Spaces left behind by hidden tags.
        return segments.compactMap { segment in
            guard case .words(let words) = segment else { return segment }
            let collapsed = words.replacing(/\s+/, with: " ")
            return collapsed.isEmpty ? nil : .words(collapsed)
        }.trimmingTrailingSpace()
    }
}

private extension Array where Element == TaggedText.Segment {
    func trimmingTrailingSpace() -> Self {
        var segments = self
        if case .words(let words) = segments.last {
            let trimmed = String(words.reversed().drop { $0 == " " }.reversed())
            segments[segments.count - 1] = .words(trimmed)
        }
        if case .words(let words) = segments.first {
            segments[0] = .words(String(words.drop { $0 == " " }))
        }
        return segments
    }
}

/// A tag's colour comes from its role (docs/design/README.md, Colour roles).
enum TagChip {
    struct Look: TextAttribute {
        var fill: Color
        var dashed = false
        /// Search found it: a Sage tint over the fill.
        var found = false
    }

    static func text(_ tag: Tag, done: Bool, found: Bool = false) -> Text {
        var (ink, look) = colours(tag.role, done: done)
        look.found = found
        // Figure spaces pad its background without letting a line break
        // inside the chip.
        return Text("\u{2007}#\(tag.raw)\u{2007}")
            .font(Typeface.control())
            .foregroundStyle(ink)
            .customAttribute(look)
    }

    /// An `@handle`, in Dim on Overlay like a category tag. Not a control yet.
    static func text(mention handle: String, done: Bool, found: Bool = false) -> Text {
        var (ink, look) = colours(.category, done: done)
        look.found = found
        return Text("\u{2007}@\(handle)\u{2007}")
            .font(Typeface.control())
            .foregroundStyle(ink)
            .customAttribute(look)
    }

    static func colours(_ role: TagRole, done: Bool) -> (Color, Look) {
        if done { return (Palette.faint, Look(fill: Palette.overlay)) }
        switch role {
        case .priority(.p0): return tinted(Palette.terracotta)
        case .priority(.p1): return tinted(Palette.clay)
        case .priority(.p2): return tinted(Palette.amber)
        case .priority(.p3): return tinted(Palette.dim)
        case .priority(.p4): return tinted(Palette.faint)
        case .idea: return tinted(Palette.sage)
        case .fail: return tinted(Palette.terracotta)
        case .snooze: return (Palette.dim, Look(fill: Palette.faint, dashed: true))
        default: return (Palette.dim, Look(fill: Palette.overlay))
        }
    }

    private static func tinted(_ colour: Color) -> (Color, Look) {
        (colour, Look(fill: colour.opacity(0.14)))
    }
}

/// Text search found, marked with a Sage tint behind it, as Mail and Xcode
/// mark found text. Drawn by `ChipRenderer`.
struct SearchMark: TextAttribute {}

extension EnvironmentValues {
    /// What search is looking for, so the text it found is marked.
    @Entry var search = SearchQuery("")
}

extension Text {
    /// Plain text with what `search` found marked; draw it through
    /// `ChipRenderer`.
    init(_ text: String, marking search: SearchQuery) {
        self = search.pieces(of: text).reduce(Text("")) { line, piece in
            line + (piece.found ? Text(piece.text).customAttribute(SearchMark()) : Text(piece.text))
        }
    }
}

/// Draws a rounded background behind each chip run, and a Sage tint behind
/// what search found, then the text.
struct ChipRenderer: TextRenderer {
    static let found = Palette.sage.opacity(0.32)

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            for run in line {
                if let look = run[TagChip.Look.self] {
                    let bounds = run.typographicBounds.rect.insetBy(dx: 0, dy: -1.5)
                    let shape = RoundedRectangle(cornerRadius: 5).path(in: bounds)
                    if look.dashed {
                        context.stroke(shape, with: .color(look.fill), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                    } else {
                        context.fill(shape, with: .color(look.fill))
                    }
                    if look.found { context.fill(shape, with: .color(Self.found)) }
                } else if run[SearchMark.self] != nil {
                    let bounds = run.typographicBounds.rect.insetBy(dx: -1, dy: -1)
                    context.fill(RoundedRectangle(cornerRadius: 3).path(in: bounds), with: .color(Self.found))
                }
                context.draw(run)
            }
        }
    }
}


/// A row's wiki links: the note each names, when it names one Markdown file
/// in the row's root, and how to open it (`TasksController.wikiNotes`).
struct WikiNotes {
    var resolve: (String) -> URL?
    var open: (URL) -> Void
}

extension EnvironmentValues {
    /// Set where a row knows its root; without it, wiki links read as plain text.
    @Entry var wikiNotes: WikiNotes? = nil
    /// The row's last write was refused: its box's border turns Terracotta,
    /// beside the reason, with no shake (docs/design/motion.md, decided 98).
    @Entry var refused = false
}
