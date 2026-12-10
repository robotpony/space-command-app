import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// One item shape everywhere (docs/design/README.md): the box or ring, the text at
/// full width with its tags as chips where they were written, and context on
/// a faint line underneath. Clicking the row reveals `detail` in place; the
/// box is its own control.
struct ItemRow<Detail: View>: View {
    let item: Item
    /// Project and source, when the row isn't already under them.
    var context: String?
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
    /// A snoozed row's `moon.zzz`, pressed, in the box's place: a click
    /// lifts it, the box fades in, and this unsnoozes (docs/design/tasks.md,
    /// The moon takes the box's place).
    /// Nil shows no icon: a row that isn't snoozed, or one snoozed only by
    /// its heading.
    var onUnsnooze: (() -> Void)? = nil
    @ViewBuilder var detail: () -> Detail

    @State private var expanded = false
    @State private var hovering = false
    @Environment(\.rowStamp) private var stamp

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Group {
                // A snoozed row's moon sits in the box's place (tasks.md, The
                // moon takes the box's place); Space and Complete still tick it.
                if let onUnsnooze {
                    SnoozedMark(kind: item.kind, action: onUnsnooze)
                } else {
                    ItemMarker(kind: item.kind, done: item.isDone, test: item.testState, onToggle: onToggle)
                }
            }
            .frame(width: 18, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                // Folded to two lines until the row is opened.
                TaggedText(text: item.displayText, done: item.isDone, dim: dim,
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
            if let stamp {
                RowStamp(stamp: stamp)
                    .padding(.top, Typeface.scaled(2))
            }
        }
        .padding(.vertical, 5)
        // A row that woke today, on New's Unsnoozed today, in a Sage wash.
        .background(stamp == .unsnoozed ? Palette.sage.opacity(0.09) : .clear, in: .rect(cornerRadius: 7))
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
    init(item: Item, context: String? = nil,
         onToggle: (() -> Void)? = nil, onOpen: (() -> Void)? = nil, onPick: (() -> Void)? = nil, selected: Bool = false,
         onSelect: (() -> Void)? = nil, dim: Bool = false, onUnsnooze: (() -> Void)? = nil) {
        self.init(item: item, context: context, onToggle: onToggle, onOpen: onOpen, onPick: onPick,
                  selected: selected, onSelect: onSelect, dim: dim, onUnsnooze: onUnsnooze) {
            EmptyView()
        }
    }
}

/// The Snoozed choice's `moon.zzz`, pressed, on a snoozed row where its box
/// would be: a click lifts it, the snooze is off, and the box fades in
/// where it was before the row leaves (docs/design/tasks.md, The moon takes
/// the box's place).
struct SnoozedMark: View {
    let kind: ItemKind
    let action: () -> Void
    @State private var lifted = false
    @State private var gone = false
    @State private var hovering = false

    var body: some View {
        Button {
            guard !lifted else { return }
            withAnimation(.easeOut(duration: 0.25)) { lifted = true }
            withAnimation(.easeOut(duration: 0.6).delay(0.2)) { gone = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { action() }
        } label: {
            ZStack {
                // The box (or an idea's ring) it gives way to.
                ItemMarker(kind: kind, done: false)
                    .opacity(gone ? 1 : 0)
                Image(systemName: PanelState.snoozedSymbol)
                    .font(.system(size: Typeface.scaled(10), weight: .medium))
                    .foregroundStyle(lifted ? Palette.faint : hovering ? Palette.text : Palette.dim)
                    .frame(width: 18, height: 18)
                    .background(lifted ? .clear : Palette.overlay, in: .rect(cornerRadius: 5))
                    .overlay {
                        if !lifted { RoundedRectangle(cornerRadius: 5).strokeBorder(Palette.edge) }
                    }
                    .opacity(gone ? 0 : 1)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Snoozed. Click to unsnooze (S).")
        .accessibilityLabel("Snoozed")
        .accessibilityHint("Unsnoozes it")
        .accessibilityAddTraits(lifted ? [] : .isSelected)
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
                // A box has no words: what a click does, and its key.
                .help(ring ? "" : test.map(Self.testHelp) ?? (done ? "Reopen (Space)" : "Complete (Space)"))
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
    /// A section heading's block tags: the box says these (a task, an idea,
    /// a failed test), and `#focus` says the section is the focus. Only
    /// headings hide them; a row shows every tag where it's written
    /// (question 40).
    var hidesLifecycle = false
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

    #if DEBUG
    /// Body evaluations by view, for `--search-bench`.
    @MainActor static var bodies: [String: Int] = [:]
    #endif

    /// Debug `--unfold`: every row, and the focus card, shows its whole
    /// text, for `--snapshot`.
    static var unfolds: Bool {
        #if DEBUG
        CommandLine.arguments.contains("--unfold")
        #else
        false
        #endif
    }

    nonisolated static func isLifecycle(_ role: TagRole) -> Bool {
        role == .todo || role == .todone || role == .idea || role == .fail
    }

    /// A tick's strike follows its box by a beat: `done` turns true, and the
    /// words strike through about 0.25 s later (docs/design/motion.md, One
    /// completion everywhere). Reopening clears it at once. Drawn done from
    /// the start, it's struck from the start.
    @State private var lagging = false
    @State private var lag: Task<Void, Never>?
    private var struck: Bool { done && !lagging }

    var body: some View {
        content
            .onChange(of: done) { _, now in
                lag?.cancel()
                guard now else { return lagging = false }
                lagging = true
                lag = Task {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.15)) { lagging = false }
                }
            }
            .onDisappear { lag?.cancel() }
    }

    @ViewBuilder private var content: some View {
        #if DEBUG
        let _ = Self.bodies["TaggedText", default: 0] += 1
        #endif
        let parsed = Parsed.of(text, hidingLifecycle: hidesLifecycle)
        let found = search.isEmpty ? [] : search.offsets(in: parsed.shown)
        // Chips and marks need the renderer; plain words draw as Text does.
        // While searching every row draws through it, so a keystroke that
        // finds nothing new in a row changes only what the renderer marks.
        let drawn = parsed.hasChips || !search.isEmpty
        if let lineLimit, let first = found.first, let start = leadIn(parsed, first) {
            // A match that may sit past the fold: the folded words, or the
            // lead-in when the words up to the match need more lines than
            // the fold shows. Decided in one layout, with nothing written back.
            FoldLayout {
                Self.unseenWhenLaidOutFlat(styled(compose(parsed, marking: true), parsed, drawn: drawn).lineLimit(lineLimit))
                Self.unseenWhenLaidOutFlat(styled(compose(parsed, from: start, marking: true), parsed, drawn: drawn).lineLimit(lineLimit))
                compose(parsed, through: first.upperBound, marking: true).followed(by: Text(" …").font(Typeface.ui(size, weight: weight)))
                    .fixedSize(horizontal: false, vertical: true)
                    .hidden()
            }
        } else {
            styled(compose(parsed), parsed, drawn: drawn, marks: marks(parsed)).lineLimit(lineLimit)
        }
    }

    /// What search found in each run of words, by its segment, in
    /// characters of those words: `ChipRenderer` marks them as it draws,
    /// so the text itself is the same whatever's typed (question 149).
    private func marks(_ parsed: Parsed) -> [Int: [Range<Int>]] {
        guard !search.isEmpty else { return [:] }
        var marks: [Int: [Range<Int>]] = [:]
        for (index, segment) in parsed.segments.enumerated() {
            guard case .words(let words) = segment else { continue }
            let found = search.offsets(in: words.spans.map(\.text).joined())
            if !found.isEmpty { marks[index] = found }
        }
        return marks
    }

    /// How many characters of the words always fit before the fold: about
    /// a line at the panel's narrowest. A match ending sooner shows as it is.
    private static let alwaysShown = 40

    /// Where folded words start while searching, when the first match is
    /// late enough that two lines may not reach it: "…" and a few words
    /// before it lead them, so the row shows why it's there
    /// (docs/design/tasks.md, Search on Tasks). In characters of the words
    /// as shown; nil leaves them as they are.
    private func leadIn(_ parsed: Parsed, _ first: Range<Int>) -> Int? {
        guard first.upperBound > Self.alwaysShown else { return nil }
        // A few words back, from the start of a word.
        let characters = Array(parsed.shown)
        var start = max(first.lowerBound - 16, 0)
        while start > 0, characters[start - 1] != " " { start -= 1 }
        return start > 0 ? start : nil
    }

    /// A candidate in `FoldLayout`: its own height when laid out with no
    /// height given, nothing drawn when given none. The frame needs its
    /// `minHeight`: without one it never shrinks below the text, so the
    /// candidate not chosen drew over the chosen one.
    private static func unseenWhenLaidOutFlat(_ view: some View) -> some View {
        view.frame(minHeight: 0, maxHeight: .infinity, alignment: .top).clipped()
    }

    /// The words, with their inline Markdown, and the chips, as one Text.
    /// `start` drops that many characters of the words as shown, for a "…"
    /// instead; `end` stops after that many. With `marking`, what search
    /// found is marked in the text; without, each span carries where it
    /// sits, for `ChipRenderer` to mark.
    private func compose(_ parsed: Parsed, from start: Int = 0, through end: Int? = nil, marking: Bool = false) -> Text {
        let segments = parsed.segments
        var skip = start
        // Characters of the words still to show, when `end` cuts them.
        var budget = end.map { $0 - start } ?? .max
        return segments.indices.reduce(start > 0 ? Text("…").font(Typeface.ui(size, weight: weight)) : Text("")) { line, index in
            guard budget > 0 else { return line }
            switch segments[index] {
            case .words(let words):
                // Only a space, as between two chips: it stays, so they
                // never touch.
                if words.trailing == words.text { return skip > 0 ? line : line.followed(by: Text(words.text).font(Typeface.ui(size, weight: weight))) }
                var spans = words.spans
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
                if budget < .max {
                    var kept: [InlineMarkdown.Span] = []
                    for var span in spans where budget > 0 {
                        if span.text.count > budget { span.text = String(span.text.prefix(budget)) }
                        budget -= span.text.count
                        kept.append(span)
                    }
                    spans = kept
                }
                guard !spans.isEmpty else { return line }
                let found = search.isEmpty || !marking ? [] : search.offsets(in: spans.map(\.text).joined())
                var offset = 0
                let styled = spans.reduce(Text("")) { text, span in
                    defer { offset += span.text.count }
                    let url = span.link.flatMap(InlineMarkdown.openable) ?? span.wiki.flatMap { wikiNotes?.resolve($0) }
                    let run = Self.text(span, url: url, quiet: struck || dim, found: found, at: offset)
                    return text.followed(by: (marking ? run : run.customAttribute(SpanMark(segment: index, offset: offset, count: span.text.count)))
                        .font(span.code ? Typeface.mono(size - 1, weight: weight)
                                        : Typeface.ui(size, weight: span.bold ? (weight == .regular ? .semibold : .bold) : weight))
                        .italic(span.italic))
                }
                // The space before a chip isn't struck through.
                return line.followed(by: styled
                    .foregroundStyle(struck ? Palette.faint : dim ? Palette.dim : Palette.text)
                    .strikethrough(struck, color: Palette.faint))
                    .followed(by: Text(words.trailing).font(Typeface.ui(size, weight: weight)))
            case .tag(let tag):
                // Before a search's lead-in, it goes with the words cut.
                if skip > 0 { return line }
                // A word joiner in the body font, so a line holding only a
                // chip keeps the text's line height, and the chip can't wrap
                // apart from it.
                return line.followed(by: Text(lead(segments, index)).font(Typeface.ui(size, weight: weight)))
                    .followed(by: TagChip.text(tag, done: struck, found: marking && !search.isEmpty && search.matches(["#" + tag.raw]),
                                               match: marking ? nil : "#" + tag.raw))
                    .followed(by: touches(segments, index + 1, \.first) ? Text(Self.gap).font(Typeface.ui(size, weight: weight)) : Text(""))
            case .mention(let handle):
                if skip > 0 { return line }
                return line.followed(by: Text(lead(segments, index)).font(Typeface.ui(size, weight: weight)))
                    .followed(by: TagChip.text(mention: handle, done: struck, found: marking && !search.isEmpty && search.matches(["@" + handle]),
                                               match: marking ? nil : "@" + handle))
                    .followed(by: touches(segments, index + 1, \.first) ? Text(Self.gap).font(Typeface.ui(size, weight: weight)) : Text(""))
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
        if case .words(let words) = segments[index - 1], words.text.last == "(" || words.text.last == "[" { return "\u{2060}" }
        return Self.gap
    }

    /// Whether the words at `index` meet the chip with no space between:
    /// their last character before it, or their first after it. A space
    /// already parts them, as it parts two chips.
    private func touches(_ segments: [Segment], _ index: Int, _ side: KeyPath<String, Character?>) -> Bool {
        guard segments.indices.contains(index), case .words(let words) = segments[index],
              let character = words.text[keyPath: side] else { return false }
        return !character.isWhitespace
    }

    @ViewBuilder
    private func styled(_ text: Text, _ parsed: Parsed, drawn: Bool, marks: [Int: [Range<Int>]] = [:]) -> some View {
        let view = Group {
            if parsed.hasLinks {
                HoverLinks(text: text, underline: struck ? Palette.faint : dim ? Palette.dim : Palette.sage, marks: marks, search: search)
            } else if drawn {
                text.textRenderer(ChipRenderer(marks: marks, search: search))
            } else {
                text
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        // Links are Sage and underline on hover, as in an opened copy; a done
        // or dim row's keep its colour, underlined faintly, or they'd vanish
        // into it. A click on one opens it; a click anywhere else is the row's.
        .tint(struck ? Palette.faint : dim ? Palette.dim : Palette.sage)
        .environment(\.openURL, OpenURLAction { url in
            // A wiki link's note opens in its editor, as a row's file does; a
            // file URL only ever comes from one (resolved inside the root).
            // Anything else opens only as a web or mail address.
            if url.isFileURL { wikiNotes?.open(url) } else if InlineMarkdown.openable(url.absoluteString) != nil { NSWorkspace.shared.open(url) }
            return .handled
        })
        // Where the text's links go, for the tooltip.
        if parsed.links.isEmpty { view } else { view.help(parsed.links.joined(separator: "\n")) }
    }

    /// A span as text, the runs in `found` marked (character offsets in the
    /// words, the span starting `at` one): a link carries its URL, so a
    /// click opens it. A wiki link that names no one note has none, and
    /// reads as plain text.
    private static func text(_ span: InlineMarkdown.Span, url: URL?, quiet: Bool, found: [Range<Int>], at offset: Int) -> Text {
        if found.isEmpty, url == nil { return Text(span.text) }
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
            if let url {
                if quiet { run = run.underline(color: Palette.faint) }
                run = run.customAttribute(LinkMark(url: url))
            }
            return text.followed(by: marked ? run.customAttribute(SearchMark()) : run)
        }
    }

    fileprivate struct Words {
        /// As written, spaces collapsed.
        var text: String
        /// Its inline Markdown, without the trailing space.
        var spans: [InlineMarkdown.Span]
        /// The space after it, before a chip, which isn't struck through.
        var trailing: String
    }

    fileprivate enum Segment {
        case words(Words)
        case tag(Tag)
        /// An `@handle`: who the task is assigned to or waiting on.
        case mention(String)
    }

    /// A line read into words and chips, once: every list and keystroke
    /// draws it again, and reading its tags, mentions and Markdown each
    /// time was most of a long list's cost.
    fileprivate struct Parsed {
        var segments: [Segment]
        /// The words as shown, for search's lead-in.
        var shown: String
        var links: [String]
        var hasChips: Bool
        /// A link or a wiki link in the words, which may underline on hover.
        var hasLinks: Bool

        private struct Key: Hashable {
            var text: String
            var hidingLifecycle: Bool
        }

        @MainActor private static var known: [Key: Parsed] = [:]

        @MainActor static func of(_ text: String, hidingLifecycle: Bool) -> Parsed {
            let key = Key(text: text, hidingLifecycle: hidingLifecycle)
            if let parsed = known[key] { return parsed }
            let parsed = Parsed(text, hidingLifecycle: hidingLifecycle)
            // A bound, so edits over a long run don't keep every old line.
            if known.count >= 10_000 { known.removeAll(keepingCapacity: true) }
            known[key] = parsed
            return parsed
        }

        private init(_ text: String, hidingLifecycle: Bool) {
            let utf16 = Array(text.utf16)
            var pieces: [(words: String?, chip: Segment?)] = []
            var position = 0
            var words = ""
            // Tags and mentions in the order written; neither starts inside the other.
            let chips = (TagExtractor.tags(in: text).map { (range: $0.range, segment: Segment.tag($0)) }
                + MentionExtractor.matches(in: text).map { (range: $0.range, segment: Segment.mention($0.handle)) })
                .sorted { $0.range.lowerBound < $1.range.lowerBound }
            for chip in chips {
                words += String(decoding: utf16[position..<chip.range.lowerBound], as: UTF16.self)
                position = chip.range.upperBound
                if case .tag(let tag) = chip.segment, hidingLifecycle, TaggedText.isLifecycle(tag.role) { continue }
                pieces.append((words, nil))
                words = ""
                pieces.append((nil, chip.segment))
            }
            words += String(decoding: utf16[position...], as: UTF16.self)
            pieces.append((words, nil))
            // Spaces left behind by hidden tags.
            var segments: [Segment] = pieces.compactMap { piece in
                guard let words = piece.words else { return piece.chip }
                let collapsed = words.replacing(/\s+/, with: " ")
                return collapsed.isEmpty ? nil : .words(Words(text: collapsed, spans: [], trailing: ""))
            }
            if case .words(let last) = segments.last {
                segments[segments.count - 1] = .words(Words(text: Self.trimmed(last.text), spans: [], trailing: ""))
            }
            if case .words(let first) = segments.first {
                segments[0] = .words(Words(text: String(first.text.drop { $0 == " " }), spans: [], trailing: ""))
            }
            var shown = ""
            var links: [String] = []
            self.segments = segments.map { segment in
                guard case .words(var words) = segment else { return segment }
                let trimmed = Self.trimmed(words.text)
                words.trailing = String(words.text.dropFirst(trimmed.count))
                words.spans = trimmed.isEmpty ? [] : InlineMarkdown.spans(trimmed)
                shown += words.spans.map(\.text).joined()
                links += InlineMarkdown.spans(words.text).compactMap(\.link).filter { InlineMarkdown.openable($0) != nil }
                return .words(words)
            }
            self.shown = shown
            self.links = links
            hasLinks = self.segments.contains { segment in
                guard case .words(let words) = segment else { return false }
                return words.spans.contains { $0.link.flatMap(InlineMarkdown.openable) != nil || $0.wiki != nil }
            }
            hasChips = self.segments.contains { if case .words = $0 { false } else { true } }
        }

        private static func trimmed(_ words: String) -> String {
            String(words.reversed().drop { $0 == " " }.reversed())
        }
    }
}

/// Shows the first of two texts, or the second when the third, measured
/// unseen, needs more lines than the first shows: a fold that's decided
/// from one layout, not from sizes written back to state, which laid every
/// row out twice. The text not chosen is given no height, so draws nothing.
private struct FoldLayout: Layout {
    /// The choice and its size at each width asked, since layout asks
    /// again at the same width (sizing, then placing) and each answer lays
    /// out two or three texts.
    struct Cache {
        var fits: [CGFloat?: (chosen: Int, size: CGSize)] = [:]
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) { cache = Cache() }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        fit(proposal.width, subviews, &cache).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let width = ProposedViewSize(width: bounds.width, height: nil)
        let chosen = fit(bounds.width, subviews, &cache).chosen
        for index in 0..<2 {
            subviews[index].place(at: bounds.origin, proposal: index == chosen ? width : ProposedViewSize(width: bounds.width, height: 0))
        }
        subviews[2].place(at: bounds.origin, proposal: width)
    }

    private func fit(_ width: CGFloat?, _ subviews: Subviews, _ cache: inout Cache) -> (chosen: Int, size: CGSize) {
        if let known = cache.fits[width] { return known }
        let proposal = ProposedViewSize(width: width, height: nil)
        let folded = subviews[0].sizeThatFits(proposal)
        let chosen = subviews[2].sizeThatFits(proposal).height > folded.height + 1 ? 1 : 0
        let found = (chosen, chosen == 0 ? folded : subviews[1].sizeThatFits(proposal))
        cache.fits[width] = found
        return found
    }
}

/// A tag's colour comes from its role (docs/design/README.md, Colour roles).
enum TagChip {
    struct Look: TextAttribute {
        var fill: Color
        var dashed = false
        /// A solid outline in `fill`, nothing inside: a spent snooze.
        var outlined = false
        /// Search found it: a Sage tint over the fill.
        var found = false
        /// What search matches it by, for `ChipRenderer` to decide as it draws.
        var match: String?
    }

    static func text(_ tag: Tag, done: Bool, found: Bool = false, match: String? = nil) -> Text {
        var (ink, look) = colours(tag.role, done: done)
        // A dated snooze past its day is spent: solid Faint, not dashed.
        if !done, let day = tag.snoozeDay, day.start() <= Date() {
            ink = Palette.faint
            look = Look(fill: Palette.faint.opacity(0.6), outlined: true)
        }
        look.found = found
        look.match = match
        // Figure spaces pad its background without letting a line break
        // inside the chip.
        return Text("\u{2007}#\(tag.raw)\u{2007}")
            .font(Typeface.control())
            .foregroundStyle(ink)
            .customAttribute(look)
    }

    /// An `@handle`, in Dim on Overlay like a category tag. Not a control yet.
    static func text(mention handle: String, done: Bool, found: Bool = false, match: String? = nil) -> Text {
        var (ink, look) = colours(.category, done: done)
        look.found = found
        look.match = match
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
        case .triage: return tinted(Palette.oak)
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

/// A span of a row's words: which run of words it's in, and where in it,
/// in characters, for `ChipRenderer` to mark what search found.
struct SpanMark: TextAttribute {
    var segment: Int
    var offset: Int
    var count: Int
}

extension EnvironmentValues {
    /// What search is looking for, so the text it found is marked.
    @Entry var search = SearchQuery("")
}

extension Text {
    /// Plain text with what `search` found marked; draw it through
    /// `ChipRenderer`.
    init(_ text: String, marking search: SearchQuery) {
        self = search.pieces(of: text).reduce(Text("")) { line, piece in
            line.followed(by: piece.found ? Text(piece.text).customAttribute(SearchMark()) : Text(piece.text))
        }
    }

    /// This text, then the next, as `+` joined them before macOS 26
    /// deprecated it. Interpolation keeps each part's font, colour,
    /// strikethrough and custom attributes, which `ChipRenderer` reads.
    func followed(by next: Text) -> Text {
        Text("\(self)\(next)")
    }
}

/// Draws a rounded background behind each chip run, and a Sage tint behind
/// what search found, then the text.
struct ChipRenderer: TextRenderer {
    static let found = Palette.sage.opacity(0.32)
    /// The pointer, in the text's own space, and the colour a link under it
    /// underlines in.
    var hover: CGPoint?
    var underline = Palette.sage
    /// What search found, by `SpanMark.segment`, and the query, for chips.
    var marks: [Int: [Range<Int>]] = [:]
    var search = SearchQuery("")

    /// The link under `hover`, whichever line that part of it is on.
    /// Debug `--hover-link`: the first link, for `--snapshot`.
    private func hovered(in layout: Text.Layout) -> LinkMark? {
        #if DEBUG
        if CommandLine.arguments.contains("--hover-link") {
            for line in layout { for run in line { if let mark = run[LinkMark.self] { return mark } } }
        }
        #endif
        guard let hover else { return nil }
        for line in layout {
            for run in line {
                if let mark = run[LinkMark.self], run.typographicBounds.rect.contains(hover) { return mark }
            }
        }
        return nil
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let link = hovered(in: layout)
        // Where each marked span starts, so a run of it on a later line,
        // when it wraps, still knows which of its characters are marked.
        var starts: [SpanMark: Text.Layout.CharacterIndex] = [:]
        if !marks.isEmpty {
            for line in layout {
                for run in line {
                    guard let span = run[SpanMark.self], marks[span.segment] != nil, let first = run.characterIndices.min() else { continue }
                    starts[span] = min(starts[span] ?? first, first)
                }
            }
        }
        for line in layout {
            defer {
                // Every run of the link, so one that wraps underlines on both lines.
                if let link {
                    for run in line where run[LinkMark.self] == link {
                        let bounds = run.typographicBounds
                        let rule = CGRect(x: bounds.rect.minX, y: bounds.origin.y + 1.5, width: bounds.rect.width, height: 1)
                        context.fill(Path(rule), with: .color(underline))
                    }
                }
            }
            // A line with nothing behind its words draws as it is, without
            // sizing each run.
            guard line.contains(where: { run in
                run[TagChip.Look.self] != nil || run[SearchMark.self] != nil
                    || run[SpanMark.self].map { marks[$0.segment] != nil } == true
            }) else {
                context.draw(line)
                continue
            }
            for run in line {
                if let look = run[TagChip.Look.self] {
                    let bounds = run.typographicBounds.rect.insetBy(dx: 0, dy: -1.5)
                    let shape = RoundedRectangle(cornerRadius: 5).path(in: bounds)
                    if look.dashed {
                        context.stroke(shape, with: .color(look.fill), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                    } else if look.outlined {
                        context.stroke(shape, with: .color(look.fill), style: StrokeStyle(lineWidth: 1))
                    } else {
                        context.fill(shape, with: .color(look.fill))
                    }
                    if look.found || look.match.map({ !search.isEmpty && search.matches([$0]) }) == true {
                        context.fill(shape, with: .color(Self.found))
                    }
                } else if run[SearchMark.self] != nil {
                    let bounds = run.typographicBounds.rect.insetBy(dx: -1, dy: -1)
                    context.fill(RoundedRectangle(cornerRadius: 3).path(in: bounds), with: .color(Self.found))
                } else if let span = run[SpanMark.self], let found = marks[span.segment], let start = starts[span] {
                    // Each glyph by the character it draws, from the span's start:
                    // the marked glyphs in runs, one rounded tint each.
                    let indices = run.characterIndices
                    func marked(_ glyph: Int) -> Bool {
                        let at = span.offset + start.distance(to: indices[glyph])
                        return found.contains { $0.contains(at) }
                    }
                    var glyph = 0
                    while glyph < indices.count {
                        guard marked(glyph) else { glyph += 1; continue }
                        var end = glyph + 1
                        while end < indices.count, marked(end) { end += 1 }
                        let rect = run[glyph..<end].typographicBounds.rect.insetBy(dx: -1, dy: -1)
                        context.fill(RoundedRectangle(cornerRadius: 3).path(in: rect), with: .color(Self.found))
                        glyph = end
                    }
                }
            }
            // The words in one go, over every background: drawn run by run,
            // they cost most of a search's redraw.
            context.draw(line)
        }
    }
}


/// Marks a link's run, so `ChipRenderer` can find it under the pointer.
struct LinkMark: TextAttribute {
    let url: URL
}

/// Words with links in them: tracks the pointer, so the link under it
/// underlines. SwiftUI's Text can't say which link is hovered, so the
/// renderer works that out from the runs it draws.
private struct HoverLinks: View {
    let text: Text
    let underline: Color
    var marks: [Int: [Range<Int>]] = [:]
    var search = SearchQuery("")
    @State private var pointer: CGPoint?

    var body: some View {
        text.textRenderer(ChipRenderer(hover: pointer, underline: underline, marks: marks, search: search))
            .onContinuousHover { phase in
                switch phase {
                case .active(let place): pointer = place
                case .ended: pointer = nil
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
    /// The date a row on Today's Top, New or Stale shows beside it.
    @Entry var rowStamp: TaskList.Stamp? = nil
}

/// A row's date on Today's Top, New or Stale: its age ("9 d", "3 wk",
/// "4 mo"), the time it was first seen ("2:14 pm"), or a stale age in Amber.
struct RowStamp: View {
    let stamp: TaskList.Stamp

    var body: some View {
        if stamp == .unsnoozed {
            // In place of the time, on New's Unsnoozed today.
            HStack(spacing: 3) {
                Image(systemName: "sunrise")
                Text("Unsnoozed")
            }
            .font(Typeface.meta(.semibold))
            .foregroundStyle(Palette.sage)
            .lineLimit(1)
            .fixedSize()
        } else {
            Text(Self.text(stamp))
                .font(Typeface.meta())
                .monospacedDigit()
                .foregroundStyle(stamp.isStale ? Palette.amber : Palette.faint)
                .lineLimit(1)
                .fixedSize()
        }
    }

    static func text(_ stamp: TaskList.Stamp, now: Date = Date()) -> String {
        switch stamp {
        case .time(let date):
            let format = Date.FormatStyle(date: .omitted, time: .shortened)
            let time = date.formatted(format).lowercased().replacingOccurrences(of: "\u{202F}", with: " ")
            return Calendar.current.isDate(date, inSameDayAs: now) ? time : date.formatted(.dateTime.month(.abbreviated).day())
        case .age(let date), .stale(let date):
            return age(since: date, now: now)
        case .wakes(let day):
            return wakes(day, now: now)
        case .unsnoozed:
            return "Unsnoozed"
        }
    }

    /// The day a snooze wakes: its weekday within the coming week ("Tue"),
    /// else its date ("Dec 14", "Jan 7"), with the year once it's not this one.
    static func wakes(_ day: SnoozeDay, now: Date = Date(), calendar: Calendar = .current) -> String {
        let start = day.start(calendar)
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: start).day ?? 0
        if (1...6).contains(days) { return start.formatted(.dateTime.weekday(.abbreviated)) }
        if calendar.component(.year, from: start) != calendar.component(.year, from: now), days > 300 {
            return start.formatted(.dateTime.month(.abbreviated).day().year())
        }
        return start.formatted(.dateTime.month(.abbreviated).day())
    }

    /// Days under two weeks, weeks under two months, then months.
    static func age(since date: Date, now: Date = Date()) -> String {
        let days = max(0, Int(now.timeIntervalSince(date) / 86_400))
        if days < 14 { return "\(days) d" }
        if days < 60 { return "\(days / 7) wk" }
        return "\(days / 30) mo"
    }
}

extension TaskList.Stamp {
    var isStale: Bool {
        if case .stale = self { return true }
        return false
    }
}
