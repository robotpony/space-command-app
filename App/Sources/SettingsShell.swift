import AppKit
import SpaceCommandIndex
import SwiftUI

// The Settings window's frame: a sidebar of panes with search, beside the
// open pane's form (docs/design/settings.md, Settings sidebar, and
// mocks/settings-sidebar.html).

/// Settings' type, at 14 pt where macOS's body text is 13 (docs/design/
/// settings.md, Settings text at 14 pt). Every size is scaled from the
/// system's body size, so a larger system text size scales Settings too:
/// SwiftUI's text styles don't follow it on the Mac, so none is used here.
enum SettingsType {
    /// The system's body size: 13 pt, unless the system's text is larger.
    /// Debug builds take `--text-size <pt>` to stand in for a larger one.
    static let base: CGFloat = {
        #if DEBUG
        let args = CommandLine.arguments
        if let flag = args.firstIndex(of: "--text-size"), flag + 1 < args.count, let size = Double(args[flag + 1]) {
            return CGFloat(size)
        }
        #endif
        return NSFont.preferredFont(forTextStyle: .body).pointSize
    }()

    /// A size from the 13 pt design, at the system's body size.
    static func scaled(_ points: CGFloat) -> CGFloat {
        (points * base / 13).rounded()
    }

    static var body: Font { .system(size: scaled(14)) }
    static var header: Font { .system(size: scaled(14), weight: .semibold) }
    /// Sublabels and footers.
    static var note: Font { .system(size: scaled(12)) }
    static var caption: Font { .system(size: scaled(11)) }
    static var mono: Font { .system(size: scaled(13), design: .monospaced) }
    static var captionMono: Font { .system(size: scaled(11), design: .monospaced) }
    static var paneTitle: Font { .system(size: scaled(16), weight: .semibold) }

    /// Today's 520 pt form and a 200 pt sidebar, at 14 pt.
    static var formWidth: CGFloat { scaled(560) }
    static var sidebarWidth: CGFloat { scaled(216) }
}

extension Section where Parent == GroupHeading, Footer == EmptyView {
    /// A Settings section with a heading, and a line of explanation under
    /// it when it needs one, in Settings' type, its rows on Surface.
    init<Rows: View>(settings title: String, explain: String? = nil, @ViewBuilder content: () -> Rows)
    where Content == ModifiedContent<Group<Rows>, SurfaceRows> {
        let rows = content()
        self.init(content: { Group { rows }.modifier(SurfaceRows()) },
                  header: { GroupHeading(title: title, explain: explain) })
    }
}

/// A grouped Form's rows on the palette's Surface, as the panel's cards
/// are (docs/design/settings.md › Window colours, A). The Form draws its
/// sections' fill itself, a grey you can't set, so each row lays Surface
/// under itself, out past its cell's insets: the section clips it to its
/// rounded shape. On a Group of a section's rows, never on the Section,
/// whose header and footer would take it too. The Form draws each row,
/// then the separator under it, then the next row: so a row's fill goes
/// up only by the 10 pt inset, to its cell's top, short of the separator
/// above it, and down past its cell, under the separator below it and
/// the next row's fill.
struct SurfaceRows: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background {
                Palette.surface
                    .padding(.horizontal, -1000)
                    .padding(.top, -10)
                    .padding(.bottom, -16)
                    .allowsHitTesting(false)
            }
            // In a background of its own: state on the row itself makes
            // a grouped form read the section's rows as one.
            .background { GroupRowProbe() }
    }
}

/// Where each Surface row sits in its pane, so GroupOutlines can draw the
/// Edge hairline round each group (docs/design/settings.md › Window
/// colours, A). A grouped form draws its sections' shape itself and won't
/// outline them, so the outline is drawn over the form, from its rows.
@MainActor @Observable final class GroupRows {
    var frames: [UUID: CGRect] = [:]
}

private struct GroupRowsKey: EnvironmentKey {
    static let defaultValue: GroupRows? = nil
}

extension EnvironmentValues {
    var groupRows: GroupRows? {
        get { self[GroupRowsKey.self] }
        set { self[GroupRowsKey.self] = newValue }
    }
}

private struct GroupRowProbe: View {
    @State private var id = UUID()
    @Environment(\.groupRows) private var rows

    var body: some View {
        Color.clear
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(GroupOutlines.space)) } action: {
                rows?.frames[id] = $0
            }
            .onDisappear { rows?.frames[id] = nil }
    }
}

/// The Edge hairline round each group of a pane's form. A grouped form
/// keeps every row, scrolled out of view or not, so a group's rows give its
/// whole shape. Rows of one group are 21 pt apart (the form's 10 pt inset
/// above and below, and the separator); groups at least 30 pt, so a gap
/// under 25 pt joins two rows. The outline sits on the form's own edge,
/// 10 pt outside its rows' leading edge and as far in from the trailing
/// edge, with its corner.
struct GroupOutlines: ViewModifier {
    nonisolated static let space = "settings-form"
    @State private var rows = GroupRows()

    func body(content: Content) -> some View {
        content
            .environment(\.groupRows, rows)
            .coordinateSpace(.named(Self.space))
            .overlay { Outlines(rows: rows).clipped().allowsHitTesting(false) }
    }

    private struct Outlines: View {
        let rows: GroupRows

        var body: some View {
            GeometryReader { pane in
                // A row can be narrower than its group (a line of text), so
                // the width is the pane's: the form's margins match.
                let width = pane.size.width
                ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                    let inset = group.minX - 10
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Palette.edge, lineWidth: 1)
                        .frame(width: max(0, width - 2 * inset), height: group.height + 20)
                        .offset(x: inset, y: group.minY - 10)
                }
            }
        }

        private var groups: [CGRect] {
            var groups: [CGRect] = []
            for frame in rows.frames.values.sorted(by: { $0.minY < $1.minY }) where frame.height > 0 {
                if let last = groups.last, frame.minY - last.maxY < 25 {
                    groups[groups.count - 1] = last.union(frame)
                } else {
                    groups.append(frame)
                }
            }
            return groups
        }
    }
}

/// Switches at their own size among Settings' large controls, which would
/// make them twice as heavy as the text beside them.
struct SettingsSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration)
            .toggleStyle(.switch)
            .controlSize(.regular)
    }
}

/// One setting, for search: its name, the group it's under, and other
/// words it goes by. Each pane lists its own beside its form
/// (`SettingsTab.entries`), so a new setting is added to search with it.
struct SettingsEntry: Hashable {
    let name: String
    var group = ""
    var also = ""
    /// A site's own entry (question 91): choosing it opens its page in Sites.
    var site: RootPath?
    /// The fold choosing it opens, by key (`SettingsNav.unfold`).
    var unfolds: String?

    init(_ name: String, group: String = "", also: String = "", site: RootPath? = nil, unfolds: String? = nil) {
        self.name = name
        self.group = group
        self.also = also
        self.site = site
        self.unfolds = unfolds
    }

    func matches(_ query: String, in tab: SettingsTab) -> Bool {
        "\(tab.title) \(group) \(name) \(also)".localizedCaseInsensitiveContains(query)
    }
}

extension SettingsTab {
    /// The panes pinned to the sidebar's bottom, in order.
    static let pinned: [SettingsTab] = [.advanced, .licence]

    /// Each pane's colour, as the teaser's feature cards have them; Dim
    /// for the app-wide panes. Terracotta is kept for #p0.
    var colour: Color {
        switch self {
        case .general, .advanced: Palette.dim
        case .appearance: Palette.clay
        case .folders, .licence: Palette.sage
        case .openIn: Palette.leaf
        case .integrations: Palette.sage
        case .tasks: Palette.moss
        case .hugoSites: Palette.oak
        case .clipboard: Palette.amber
        }
    }
}

/// Which pane is open, and what's typed in search, with the places seen
/// before it as history for ‹ › and ⌘[ ⌘] (docs/design/settings.md ›
/// Settings in System Settings' style, decided, 119).
@MainActor @Observable
final class SettingsNav {
    /// A pane, or a page inside one (a site's in Sites, a folder's in Folders).
    struct Place: Equatable {
        var pane: SettingsTab
        var site: RootPath?
        var folder: RootID?
    }

    private(set) var history: [Place]
    private(set) var at = 0
    var query = ""
    /// A fold that search's match asks to open, by its key (Sites' Never
    /// treat as sites); the fold opens itself and clears it.
    var unfold: String?

    init(pane: SettingsTab = .general) {
        history = [Place(pane: pane)]
    }

    var pane: SettingsTab { history[at].pane }
    /// The site whose own page Settings › Sites shows, or nil for its
    /// list (docs/design/settings.md › Settings › Sites as a list of sites).
    var site: RootPath? { history[at].site }
    /// The watched folder whose own page Settings › Folders shows, or nil
    /// for its list (docs/design/settings.md › Watched folders open their
    /// own pages, as sites do).
    var folder: RootID? { history[at].folder }

    var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Goes there, after the place in view, dropping what was forward of
    /// it, as a browser does. `replacing` swaps the place in view instead,
    /// for the window's first open.
    func open(_ tab: SettingsTab, site: RootPath? = nil, folder: RootID? = nil, replacing: Bool = false) {
        query = ""
        let place = Place(pane: tab, site: site, folder: folder)
        if replacing {
            history = [place]
            at = 0
        } else if place != history[at] {
            history.removeSubrange((at + 1)...)
            history.append(place)
            at = history.count - 1
        }
    }

    /// While searching, back puts the pane you were on back.
    var canGoBack: Bool { searching || at > 0 }
    var canGoForward: Bool { !searching && at < history.count - 1 }

    func back() {
        if searching { query = ""; return }
        if at > 0 { at -= 1 }
    }

    func forward() {
        if canGoForward { at += 1 }
    }

    /// Puts another place where the one in view is, without adding to the
    /// history: a search match's pane turning into the one folder's page.
    func swap(to place: Place) {
        history[at] = place
    }

    /// Off a page that's gone (a folder no longer watched) to its pane's
    /// list: back, when that's where you came from, or in its place.
    func leavePage() {
        let list = Place(pane: pane)
        if at > 0, history[at - 1] == list { at -= 1 } else { swap(to: list) }
    }
}

/// Settings' type, controls, tint and colours, for the sidebar, every
/// pane and its sheets: the palette's words (Text, then Dim for
/// `.secondary`), and no grey behind a form, so the pane's Base shows
/// (docs/design/settings.md › Window colours, A). The third level is
/// Edge, not Faint: a grouped form draws its row separators in it, and
/// ignores `.listRowSeparatorTint` (0.168.4). `.tertiary` text inside a
/// row keeps the form's own grey either way.
struct SettingsStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(SettingsType.body)
            .controlSize(.large)
            .toggleStyle(SettingsSwitch())
            .tint(Palette.sage)
            .foregroundStyle(Palette.text, Palette.dim, Palette.edge)
            .scrollContentBackground(.hidden)
    }
}

/// A pane: ‹ › and its name heading its form, as in System Settings. A
/// page inside the pane (a site's, in Sites) puts its own title there.
struct SettingsPane: View {
    let title: String
    let nav: SettingsNav
    /// The page's title, read in the body so it follows.
    var page: () -> String? = { nil }
    let content: AnyView

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: SettingsType.scaled(10)) {
                BackForward(nav: nav)
                Text(page() ?? title)
                    .font(SettingsType.paneTitle)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, SettingsType.scaled(20))
            .padding(.top, SettingsType.scaled(12))
            content
                .modifier(GroupOutlines())
        }
        .frame(minWidth: SettingsType.formWidth, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Its own, so a snapshot (which leaves out the window's) matches.
        .background(Palette.base)
        .modifier(SettingsStyle())
    }
}

/// ‹ › in a capsule before the pane's title: back to the last pane or page
/// you saw, and forward again; grey with nowhere to go.
private struct BackForward: View {
    let nav: SettingsNav

    var body: some View {
        let side = SettingsType.scaled(26)
        HStack(spacing: 0) {
            arrow("chevron.left", help: "Back (⌘[)", enabled: nav.canGoBack, action: nav.back)
            Rectangle().fill(Palette.edge).frame(width: 1, height: side * 0.6)
            arrow("chevron.right", help: "Forward (⌘])", enabled: nav.canGoForward, action: nav.forward)
        }
        // Just under a capsule's radius: a Capsule's stroke drew spurs at
        // its ends in Settings' snapshots.
        .background {
            let shape = RoundedRectangle(cornerRadius: side / 2 - 1)
            shape.fill(Palette.surface)
            shape.strokeBorder(Palette.edge)
        }
        .fixedSize()
    }

    private func arrow(_ symbol: String, help: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: SettingsType.scaled(12), weight: .semibold))
                .frame(width: SettingsType.scaled(30), height: SettingsType.scaled(26))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? Palette.text : Palette.faint)
        .disabled(!enabled)
        .help(help)
        .accessibilityLabel(symbol == "chevron.left" ? "Back" : "Forward")
    }
}

extension SettingsTab {
    /// The header card's sentence or two (mocks/settings-system-style.html,
    /// section 4, as drafted, question 123).
    var blurb: String {
        switch self {
        case .general: "Choose how the panel opens, where it sits, and what Today shows."
        case .appearance: "Set the theme, the menu bar icon, and how dates read."
        case .folders: "Choose the folders Space Command reads, and what it skips in each."
        case .openIn: "Choose the editor a click opens, for all your files or one project."
        case .integrations: "Use Space Command inside Obsidian, VS Code, and Claude Code."
        case .tasks: "Choose which files hold tasks, and where new ones go."
        case .hugoSites: "Show your sites' posts on the Posts tab, and preview them as they'll look."
        case .clipboard: "Choose what the Clipboard tab keeps, and the clean-ups it offers."
        case .advanced: "Skip folders everywhere, bring back what you've hidden, or start over."
        case .licence: "Manage your licence and updates."
        }
    }

    /// The help page Learn more… opens. Integrations has three, so it
    /// opens the help's index, which lists them.
    var help: URL {
        let topic = switch self {
        case .folders: "projects/"
        case .integrations: ""
        case .tasks: "tasks/"
        case .hugoSites: "posts/"
        case .clipboard: "clipboard/"
        case .general, .appearance, .openIn, .advanced, .licence: "setup/"
        }
        return URL(string: "https://space-command.ca/help/\(topic)")!
    }
}

/// The card heading a pane's form: its sidebar icon on its tile, its name,
/// what it's for, and Learn more…, which opens its help page (question 120).
/// A Section, so it scrolls with the form.
struct PaneCard: View {
    let tab: SettingsTab
    /// A page's own card (a site's): its name and a line of its own, no link.
    var title: String?
    var detail: String?

    var body: some View {
        Section {
            Group {
                HStack(alignment: .top, spacing: SettingsType.scaled(12)) {
                    PaneIcon(tab: tab, size: 32)
                    VStack(alignment: .leading, spacing: SettingsType.scaled(2)) {
                        Text(title ?? tab.title).font(SettingsType.header)
                        if detail != nil {
                            // A site's kind and folder, on one line.
                            Text(text)
                                .font(SettingsType.note)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        } else {
                            Text(text)
                                .font(SettingsType.note)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, SettingsType.scaled(2))
            }
            .modifier(SurfaceRows())
        }
    }

    private var text: AttributedString {
        if let detail { return AttributedString(detail) }
        var text = AttributedString(tab.blurb + " ")
        var link = AttributedString("Learn more…")
        link.link = tab.help
        link.foregroundColor = Palette.sage
        text.append(link)
        return text
    }
}

/// A group's heading, with a line of explanation under it when the group
/// needs one (question 121): the notes that sat under groups moved up here.
struct GroupHeading: View {
    let title: String
    var explain: String?

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsType.scaled(3)) {
            Text(title).font(SettingsType.header)
            if let explain {
                GroupExplanation(explain)
            }
        }
    }
}

/// The line under a group's heading, for a header laid out by hand.
struct GroupExplanation: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(SettingsType.note)
            .fontWeight(.regular)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .textCase(nil)
    }
}

/// Search at the top, then the panes, Licence apart at the bottom.
struct SettingsSidebar: View {
    @Bindable var nav: SettingsNav
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsType.scaled(1)) {
            // The window's one button, under the stripe, as About's is.
            CloseLight(hint: "Close (⌘W)")
                .padding(.leading, -SettingsType.scaled(2))
                .padding(.bottom, SettingsType.scaled(4))
            HStack(spacing: SettingsType.scaled(6)) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("Search", text: $nav.query)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
                    .onExitCommand { nav.query = "" }
                    .accessibilityLabel("Search settings")
            }
            .padding(.horizontal, SettingsType.scaled(8))
            .padding(.vertical, SettingsType.scaled(6))
            .background(Palette.overlay, in: RoundedRectangle(cornerRadius: SettingsType.scaled(8)))
            .padding(.bottom, SettingsType.scaled(10))
            ForEach(SettingsTab.shown.filter { !SettingsTab.pinned.contains($0) }, id: \.self) { tab in
                PaneRow(tab: tab, nav: nav)
            }
            // Set once but they matter: pinned to the bottom under a rule, so
            // the list above keeps to everyday panes (docs/design/settings.md,
            // Advanced and Licence pinned).
            Spacer(minLength: SettingsType.scaled(16))
            Rectangle().fill(Palette.edge).frame(height: 1)
                .padding(.horizontal, SettingsType.scaled(6))
                .padding(.bottom, SettingsType.scaled(6))
            ForEach(SettingsTab.shown.filter(SettingsTab.pinned.contains), id: \.self) { tab in
                PaneRow(tab: tab, nav: nav)
            }
        }
        .padding(SettingsType.scaled(10))
        .padding(.top, -SettingsType.scaled(6))
        .frame(width: SettingsType.sidebarWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Palette.base)
        .overlay(alignment: .trailing) {
            Rectangle().fill(Palette.edge).frame(width: 1)
        }
        .modifier(SettingsStyle())
        .background {
            // ⌘F goes to search, as in System Settings.
            Button("Search") { searchFocused = true }
                .keyboardShortcut("f")
                .hidden()
        }
    }
}

/// A pane in the sidebar: its icon on a tile of its colour, and its name.
private struct PaneRow: View {
    let tab: SettingsTab
    let nav: SettingsNav

    var body: some View {
        let selected = tab == nav.pane && !nav.searching
        // While searching, a pane with nothing that matches dims.
        let missed = nav.searching && !tab.entries.contains { $0.matches(nav.query, in: tab) }
        Button { nav.open(tab) } label: {
            HStack(spacing: SettingsType.scaled(10)) {
                PaneIcon(tab: tab, selected: selected)
                Text(tab.title)
                    .foregroundStyle(selected ? .white : Palette.text)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, SettingsType.scaled(6))
            .frame(height: SettingsType.scaled(38))
            .background(selected ? Palette.sage : .clear, in: RoundedRectangle(cornerRadius: SettingsType.scaled(8)))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(missed ? 0.38 : 1)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A pane's glyph in its colour on a pale tile of it, as the teaser's
/// feature cards are; white on the selected (Sage) row.
struct PaneIcon: View {
    let tab: SettingsTab
    var selected = false
    var size: CGFloat = 26

    var body: some View {
        let side = SettingsType.scaled(size)
        Image(systemName: tab.symbol)
            // Bold enough that a thin glyph reads as its colour.
            .font(.system(size: side * 0.54, weight: .semibold))
            .foregroundStyle(selected ? .white : tab.colour)
            .frame(width: side, height: side)
            .background(selected ? Color.white.opacity(0.24) : tab.colour.opacity(0.16),
                        in: RoundedRectangle(cornerRadius: side * 0.26))
            .accessibilityHidden(true)
    }
}

/// Search's matches, in the form's place: each with its pane's icon and
/// "Pane › Group". A click opens the pane and clears the search.
struct SettingsSearchResults: View {
    let nav: SettingsNav
    /// Entries made as search runs: one per site, from the list Sites draws.
    var extra: (SettingsTab) -> [SettingsEntry] = { _ in [] }

    var body: some View {
        let query = nav.query.trimmingCharacters(in: .whitespaces)
        let hits = SettingsTab.shown.flatMap { tab in
            (tab.entries + extra(tab)).filter { $0.matches(query, in: tab) }.map { (tab: tab, entry: $0) }
        }
        Form {
            if hits.isEmpty {
                Section {
                    Group {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("No settings match “\(query)”.")
                            Text("Try a word from a setting's name, like shortcut, dock or ignore.")
                                .font(SettingsType.note)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .modifier(SurfaceRows())
                }
            } else {
                Section {
                    Group {
                        ForEach(hits, id: \.entry) { hit in
                            Button {
                                nav.open(hit.tab, site: hit.entry.site)
                                nav.unfold = hit.entry.unfolds
                            } label: {
                                HStack(spacing: SettingsType.scaled(10)) {
                                    PaneIcon(tab: hit.tab, size: 22)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(Self.marked(hit.entry.name, query))
                                        Text(hit.entry.group.isEmpty ? hit.tab.title : "\(hit.tab.title) › \(hit.entry.group)")
                                            .font(SettingsType.note)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .modifier(SurfaceRows())
                } header: {
                    Text(hits.count == 1 ? "1 setting" : "\(hits.count) settings").font(SettingsType.header)
                }
            }
        }
        .formStyle(.grouped)
        .fillsPane()
    }

    /// The name with what was typed marked in it.
    private static func marked(_ name: String, _ query: String) -> AttributedString {
        var text = AttributedString(name)
        if let range = text.range(of: query, options: .caseInsensitive) {
            text[range].backgroundColor = Palette.sage.opacity(0.22)
        }
        return text
    }
}

/// The sidebar beside the open pane. Each pane is a hosting controller of
/// its own in a tab view without tabs; the window keeps one size for every
/// pane, and a pane's form scrolls inside it. Search's matches are one more
/// pane.
final class SettingsContainer: NSViewController {
    private let nav: SettingsNav
    private let stripe = StripeView(rootView: AboutStripe())
    private let sidebar: NSHostingView<SettingsSidebar>
    private let tabs = NSTabViewController()
    private static let searchID = "search"

    init(nav: SettingsNav, page: @escaping (SettingsTab) -> String? = { _ in nil },
         extra: @escaping (SettingsTab) -> [SettingsEntry] = { _ in [] }, pane: (SettingsTab) -> AnyView) {
        self.nav = nav
        sidebar = NSHostingView(rootView: SettingsSidebar(nav: nav))
        // The window has no title bar to keep clear of: the stripe is its top.
        sidebar.safeAreaRegions = []
        stripe.safeAreaRegions = []
        super.init(nibName: nil, bundle: nil)
        tabs.tabStyle = .unspecified
        tabs.transitionOptions = []
        for tab in SettingsTab.shown {
            add(SettingsPane(title: tab.title, nav: nav, page: { page(tab) }, content: pane(tab)), id: tab.rawValue)
        }
        add(SettingsPane(title: "Search", nav: nav, content: AnyView(SettingsSearchResults(nav: nav, extra: extra))), id: Self.searchID)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func add(_ pane: SettingsPane, id: String) {
        let host = NSHostingController(rootView: pane)
        // The window's size is the user's: no pane resizes it.
        host.sizingOptions = []
        host.safeAreaRegions = []
        let item = NSTabViewItem(viewController: host)
        item.identifier = id
        tabs.addTabViewItem(item)
    }

    override func loadView() {
        view = NSView()
        addChild(tabs)
        tabs.tabView.tabViewType = .noTabsNoBorder
        tabs.tabView.drawsBackground = false
        for child in [stripe, sidebar, tabs.view] {
            child.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(child)
        }
        NSLayoutConstraint.activate([
            stripe.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stripe.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stripe.topAnchor.constraint(equalTo: view.topAnchor),
            stripe.heightAnchor.constraint(equalToConstant: 16),
            sidebar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sidebar.topAnchor.constraint(equalTo: stripe.bottomAnchor),
            sidebar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            sidebar.widthAnchor.constraint(equalToConstant: SettingsType.sidebarWidth),
            tabs.view.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            tabs.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabs.view.topAnchor.constraint(equalTo: stripe.bottomAnchor),
            tabs.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        select()
        follow()
    }

    /// The sidebar's rows, and a form at its own width.
    var minimumSize: NSSize {
        NSSize(width: SettingsType.sidebarWidth + SettingsType.formWidth, height: 16 + sidebar.fittingSize.height)
    }

    /// Before it's been resized: room for most panes without scrolling.
    var defaultSize: NSSize {
        let screen = NSScreen.main?.visibleFrame.height ?? 900
        return NSSize(width: minimumSize.width, height: max(minimumSize.height, min(SettingsType.scaled(660), screen - 80)))
    }

    /// Shows the pane `nav` names, or search's matches while searching.
    private func select() {
        let id = nav.searching ? Self.searchID : nav.pane.rawValue
        if let index = tabs.tabViewItems.firstIndex(where: { $0.identifier as? String == id }),
           tabs.selectedTabViewItemIndex != index {
            tabs.selectedTabViewItemIndex = index
        }
    }

    private func follow() {
        withObservationTracking {
            _ = nav.pane
            _ = nav.searching
        } onChange: { [weak self] in
            DispatchQueue.main.async {
                self?.select()
                self?.follow()
            }
        }
    }
}

/// The stripe across Settings' top, where you drag the window, as its
/// title bar was.
private final class StripeView: NSHostingView<AboutStripe> {
    override var mouseDownCanMoveWindow: Bool { true }
}

/// ⓘ after a row's label: a popover with what its short note leaves out,
/// as System Settings does (docs/design/settings.md › Settings said in
/// fewer words).
struct InfoButton: View {
    let text: String
    @State private var showing = false

    init(_ text: String) { self.text = text }

    var body: some View {
        Button { showing.toggle() } label: {
            Image(systemName: "info.circle")
                .font(.system(size: SettingsType.scaled(12)))
                .foregroundStyle(.secondary)
                .frame(width: SettingsType.scaled(20), height: SettingsType.scaled(20))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("More about this")
        .accessibilityLabel("More about this")
        .popover(isPresented: $showing, arrowEdge: .bottom) {
            Text(text)
                .font(SettingsType.note)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: SettingsType.scaled(300), alignment: .leading)
                .padding(SettingsType.scaled(12))
        }
    }
}

/// Status as a dot and a word (docs/design/settings.md › Settings said in
/// fewer words): Sage ● on, Amber ● needs a look, hollow grey ○ off, with
/// the details in its tooltip.
struct StatusDot: View {
    enum Kind { case on, warn, off }
    let kind: Kind
    let word: String
    var detail: String?

    init(_ kind: Kind, _ word: String, detail: String? = nil) {
        self.kind = kind
        self.word = word
        self.detail = detail
    }

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: kind == .off ? "circle" : "circle.fill")
                .font(.system(size: SettingsType.scaled(7)))
                .foregroundStyle(kind == .on ? Palette.sage : kind == .warn ? Palette.amber : Palette.dim)
                .accessibilityHidden(true)
            Text(word).foregroundStyle(kind == .warn ? Palette.amber : .secondary)
        }
        .help(detail ?? word)
        .accessibilityElement(children: .combine)
        .accessibilityHint(detail ?? "")
    }
}
