import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// A group of sections on a card: a project, an unlinked tag, a vault or a
/// site. Sections are divided by hairlines.
struct GroupCard<Header: View, Lead: View, Content: View>: View {
    @ViewBuilder var header: () -> Header
    /// Above the sections, with no rule under it: the new-task row.
    @ViewBuilder var lead: () -> Lead
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) { header() }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
            lead()
            Group(subviews: content()) { sections in
                ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                    if index > 0 {
                        Rectangle().fill(Palette.edge).frame(height: 1)
                    }
                    section
                        .padding(EdgeInsets(top: index > 0 ? 8 : 2, leading: 12, bottom: 10, trailing: 12))
                }
            }
        }
        .background(Palette.surface, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.edge))
    }
}

extension GroupCard where Lead == EmptyView {
    init(@ViewBuilder header: @escaping () -> Header, @ViewBuilder content: @escaping () -> Content) {
        self.init(header: header, lead: { EmptyView() }, content: content)
    }
}

/// A project's name with its health dot, for a group card's header. With
/// `onOpen`, the name is a link to the project's scope, underlined on hover.
struct GroupName: View {
    let name: String
    var health: Color?
    var onOpen: (() -> Void)?
    @State private var hovering = false

    var body: some View {
        if let health {
            Circle().fill(health).frame(width: 7, height: 7)
        }
        if name.hasPrefix("#") {
            // A tag no project claims: its chip is the header.
            TaggedText(text: name)
                .lineLimit(1)
        } else {
            let text = Text(name)
                .font(Typeface.body(.semibold))
                .foregroundStyle(Palette.text)
                .lineLimit(1)
            if let onOpen {
                text
                    .underline(hovering, color: Palette.faint)
                    .contentShape(.rect)
                    .onHover { hovering = $0 }
                    .onTapGesture(perform: onOpen)
                    .help("Show \(name)")
                    .accessibilityAddTraits(.isLink)
            } else {
                text
            }
        }
    }
}

/// A section: its heading, then its rows.
struct ItemSection<Rows: View>: View {
    let title: String
    var source: String?
    var done = false
    var onOpenSource: (() -> Void)?
    /// Right-click's Add Task Here, where the group takes new tasks.
    var onAddHere: (() -> Void)?
    /// Right-click's Squash Done, while the section has finished rows.
    var onSquash: (() -> Void)?
    /// A test file's section: its tests by state, under the heading.
    var tally: TestTally?
    /// A test file's section: opens New Round, from ↺, the menu, or the
    /// tally once every test has run.
    var onNewRound: (() -> Void)?
    /// Right-click's Focus Section and Focus File, or their Remove Focus,
    /// leading the menu (docs/design/focus.md, Focus a block).
    var focusActions: [HeadingAction] = []
    @ViewBuilder var rows: () -> Rows

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            SectionHeading(title: title, source: source, done: done, onOpenSource: onOpenSource, onAddHere: onAddHere,
                           onSquash: onSquash, onNewRound: onNewRound, focusActions: focusActions)
                .padding(.bottom, 2)
            if let tally { TallyLine(tally: tally, onNewRound: onNewRound).padding(.bottom, 4) }
            rows()
        }
    }
}

/// A test section's tally: passed in Moss and failed in Terracotta on one
/// bar, drawn as the health card's progress bar is, then the counts.
struct TallyLine: View {
    let tally: TestTally
    /// Offered once every test has run.
    var onNewRound: (() -> Void)?

    var body: some View {
        HStack(spacing: 10) {
            GeometryReader { proxy in
                let width = proxy.size.width / CGFloat(max(tally.total, 1))
                HStack(spacing: 0) {
                    Palette.moss.frame(width: width * CGFloat(tally.passed))
                    Palette.terracotta.frame(width: width * CGFloat(tally.failed))
                    Spacer(minLength: 0)
                }
                .background(Palette.overlay)
                .clipShape(.capsule)
                .animation(.snappy(duration: 0.3), value: tally)
            }
            .frame(height: 4)
            Text(words)
                .font(Typeface.meta())
                .monospacedDigit()
                .foregroundStyle(Palette.dim)
                .fixedSize()
                .accessibilityLabel(words)
            if tally.notRun == 0, let onNewRound {
                Button("New Round…", action: onNewRound)
                    .buttonStyle(.plain)
                    .font(Typeface.meta(.medium))
                    .foregroundStyle(Palette.sage)
                    .fixedSize()
                    .help("Every test has run: start the next round")
            }
        }
        .padding(.horizontal, 4)
    }

    private var words: String {
        var parts = ["\(tally.passed) passed"]
        if tally.failed > 0 { parts.append("\(tally.failed) failed") }
        if tally.notRun > 0 { parts.append("\(tally.notRun) to run") }
        return parts.joined(separator: " · ")
    }
}

/// A section's title, ending with a → that opens its source file. The path
/// stays hidden: a click on the heading reveals it underneath in mono, the
/// way the focus card reveals its source. A tagged heading is a label, not
/// an item: its tags show as chips, and it strikes through once all its
/// items are done.
struct SectionHeading: View {
    /// As written, tags included: `Theme refresh #p1`.
    let title: String
    var source: String?
    var done = false
    var onOpenSource: (() -> Void)?
    var onAddHere: (() -> Void)?
    var onSquash: (() -> Void)?
    var onNewRound: (() -> Void)?
    var focusActions: [HeadingAction] = []
    @State private var revealed = false
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .center, spacing: 8) {
                TaggedText(text: title, done: done, hidesLifecycle: true, size: Typeface.controlSize, weight: .medium, dim: true)
                    .layoutPriority(1)
                Spacer(minLength: 0)
                if hovering, let onNewRound {
                    HeadingGlyph(glyph: "↺", help: "New Round…", action: onNewRound)
                }
                if let source, let onOpenSource {
                    OpenArrow(path: source, open: onOpenSource)
                }
            }
            if revealed, let source {
                Text(source)
                    .font(Typeface.code(byMeta: true))
                    .foregroundStyle(Palette.faint)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .transition(Motion.reveal)
            }
        }
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .onTapGesture {
            guard source != nil else { return }
            withAnimation(Motion.open) { revealed.toggle() }
        }
        // Picking a focus: the heading's Focus Section, else Focus File.
        .picksFocus((focusActions.first { $0.title == "Focus Section" } ?? focusActions.first { $0.title == "Focus File" })?.perform)
        .contextMenu {
            if !focusActions.isEmpty {
                ForEach(focusActions) { action in
                    if action.divided { Divider() }
                    Button(action.title, action: action.perform)
                }
                if onNewRound != nil || onAddHere != nil || onSquash != nil { Divider() }
            }
            if let onNewRound {
                Button("New Round…", action: onNewRound)
                if onAddHere != nil || onSquash != nil { Divider() }
            }
            if let onAddHere {
                Button("Add Task Here", action: onAddHere)
            }
            if let onSquash {
                Button("Squash Done", action: onSquash)
            }
        }
    }
}

/// One of a section heading's menu items.
struct HeadingAction: Identifiable {
    let title: String
    let perform: () -> Void
    /// A separator before it: Copy's own group.
    var divided = false
    var id: String { title }
}

extension EnvironmentValues {
    /// While "Select your #focus" waits for a click: picks the focus by
    /// running the action given, putting the ask away (docs/design/focus.md,
    /// Pick anything as the focus). Nil the rest of the time.
    /// A key of its own rather than `@Entry`, which warns that a closure
    /// can't be compared; the closure is set once per ask, so that's fine.
    var focusPick: ((@escaping () -> Void) -> Void)? {
        get { self[FocusPickKey.self] }
        set { self[FocusPickKey.self] = newValue }
    }
}

private struct FocusPickKey: EnvironmentKey {
    static var defaultValue: ((@escaping () -> Void) -> Void)? { nil }
}

extension View {
    /// While a focus is being picked, a click on this sets it with `action`,
    /// the same as its right-click's Focus, and hovering outlines it in Leaf,
    /// as a task row does. Nil, or with nothing being picked, it's as it is.
    func picksFocus(_ action: (() -> Void)?) -> some View {
        modifier(FocusPickTarget(action: action))
    }
}

private struct FocusPickTarget: ViewModifier {
    let action: (() -> Void)?
    @Environment(\.focusPick) private var pick
    @State private var hovering = false

    func body(content: Content) -> some View {
        if let pick, let action {
            content.overlay {
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(Palette.leaf.opacity(hovering ? 0.6 : 0))
                    .padding(-3)
                    .contentShape(.rect)
                    .onHover { hovering = $0 }
                    .onTapGesture { pick(action) }
                    .help("Make this the focus")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("Make this the focus")
            }
        } else {
            content
        }
    }
}

/// A heading's glyph button, as the → is: Dim, brighter on hover, 24×24.
private struct HeadingGlyph: View {
    let glyph: String
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(glyph)
                .font(Typeface.body())
                .foregroundStyle(hovering ? Palette.text : Palette.dim)
                .frame(width: 24, height: 24)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.vertical, -6)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

/// The → that opens a section's file: Dim, brighter on hover, in a 24×24
/// hit area that doesn't add to the heading's height.
private struct OpenArrow: View {
    let path: String
    let open: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: open) {
            Text("→")
                .font(Typeface.body())
                .foregroundStyle(hovering ? Palette.text : Palette.dim)
                .frame(width: 24, height: 24)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.vertical, -6)
        .onHover { hovering = $0 }
        .help("Open \(path)")
        .accessibilityLabel("Open \(path)")
    }
}

extension View {
    /// On a scroll view running to the panel's bottom edge: the list fades
    /// into the panel over about two rows while there's more below, so a
    /// card cut off at the bottom dissolves rather than ending square. No
    /// fade once the end is in view, which sits a margin above the edge.
    /// At the top, scrolled content fades out where the first card starts at
    /// rest, under the header or the pinned focus card, keeping the same
    /// gap; the 8 pt above that line is room for a glow, so it clears as the
    /// list scrolls.
    func fadesWhereCutOff() -> some View {
        modifier(CutOffFade())
    }
}

private struct CutOffFade: ViewModifier {
    @State private var more = false
    /// How far the list has scrolled, up to the glow room: 0 at rest.
    @State private var scrolled: CGFloat = 0
    /// The room each list leaves above its first card for the focus glow
    /// (its content's top padding).
    static let glowRoom: CGFloat = 8

    /// Debug `--scrolled`: every list starts at its end, for `--snapshot`.
    private static var startsScrolled: Bool {
        #if DEBUG
        CommandLine.arguments.contains("--scrolled")
        #else
        false
        #endif
    }

    func body(content: Content) -> some View {
        let shown = 1 - scrolled / Self.glowRoom
        content
            .defaultScrollAnchor(Self.startsScrolled ? .bottom : nil)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.containerSize.height < geometry.contentSize.height - 1
            } action: { _, more in
                self.more = more
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                min(max(geometry.contentOffset.y, 0), Self.glowRoom)
            } action: { _, scrolled in
                self.scrolled = scrolled
            }
            // Clears the glow room as the list scrolls, then fades over about
            // a row under the line, so scrolled content dissolves under what's
            // pinned above it. At rest the fade is solid, so nothing dims.
            .mask {
                VStack(spacing: 0) {
                    Rectangle().fill(.black.opacity(shown)).frame(height: Self.glowRoom)
                    LinearGradient(colors: [.black.opacity(shown), .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: 28)
                    Rectangle().fill(.black)
                }
            }
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [Palette.base.opacity(0), Palette.base], startPoint: .top, endPoint: .bottom)
                    .frame(height: 44)
                    .opacity(more ? 1 : 0)
                    .animation(.easeOut(duration: 0.15), value: more)
                    .allowsHitTesting(false)
            }
    }
}
