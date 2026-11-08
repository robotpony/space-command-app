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

extension Section where Parent == Text, Content: View, Footer == EmptyView {
    /// A Settings section with a titled header, in Settings' type.
    init(settings title: String, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { Text(title).font(SettingsType.header) })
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

    init(_ name: String, group: String = "", also: String = "", site: RootPath? = nil) {
        self.name = name
        self.group = group
        self.also = also
        self.site = site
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

/// Which pane is open, and what's typed in search.
@MainActor @Observable
final class SettingsNav {
    var pane: SettingsTab
    var query = ""
    /// The site whose own page Settings › Sites shows, or nil for its
    /// list (docs/design/settings.md › Settings › Sites as a list of sites).
    var site: RootPath?

    init(pane: SettingsTab = .general) {
        self.pane = pane
    }

    var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    func open(_ tab: SettingsTab, site: RootPath? = nil) {
        pane = tab
        query = ""
        self.site = site
    }
}

/// Settings' type, controls and tint, for the sidebar and every pane.
private struct SettingsStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(SettingsType.body)
            .controlSize(.large)
            .toggleStyle(SettingsSwitch())
            .tint(Palette.sage)
    }
}

/// A pane: its name heading its form.
struct SettingsPane: View {
    let title: String
    /// A page inside the pane (a site's, in Sites): its title, read in the
    /// body so it follows, with "‹ <pane>" above it to go back.
    var page: () -> String? = { nil }
    var back: () -> Void = {}
    let content: AnyView

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let page = page() {
                Button { back() } label: {
                    Text("‹ \(title)").foregroundStyle(Palette.sage)
                }
                .buttonStyle(.plain)
                .help("Back to \(title)")
                .padding(.horizontal, SettingsType.scaled(20))
                .padding(.top, SettingsType.scaled(10))
                Text(page)
                    .font(SettingsType.paneTitle)
                    .padding(.horizontal, SettingsType.scaled(20))
                    .padding(.top, SettingsType.scaled(2))
                    .accessibilityAddTraits(.isHeader)
            } else {
                Text(title)
                    .font(SettingsType.paneTitle)
                    .padding(.horizontal, SettingsType.scaled(20))
                    .padding(.top, SettingsType.scaled(14))
                    .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .frame(minWidth: SettingsType.formWidth, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Its own, so a snapshot (which leaves out the window's) matches.
        .background(Color(nsColor: .windowBackgroundColor))
        .modifier(SettingsStyle())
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
            .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: SettingsType.scaled(8)))
            .padding(.bottom, SettingsType.scaled(10))
            ForEach(SettingsTab.shown.filter { !SettingsTab.pinned.contains($0) }, id: \.self) { tab in
                PaneRow(tab: tab, nav: nav)
            }
            // Set once but they matter: pinned to the bottom under a rule, so
            // the list above keeps to everyday panes (docs/design/settings.md,
            // Advanced and Licence pinned).
            Spacer(minLength: SettingsType.scaled(16))
            Rectangle().fill(.separator).frame(height: 1)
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
        .background(.background.secondary)
        .overlay(alignment: .trailing) {
            Rectangle().fill(.separator).frame(width: 1)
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
                    .foregroundStyle(selected ? .white : .primary)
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
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No settings match “\(query)”.")
                        Text("Try a word from a setting's name, like shortcut, dock or ignore.")
                            .font(SettingsType.note)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Section {
                    ForEach(hits, id: \.entry) { hit in
                        Button { nav.open(hit.tab, site: hit.entry.site) } label: {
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
            add(SettingsPane(title: tab.title, page: { page(tab) }, back: { [nav] in nav.site = nil }, content: pane(tab)),
                id: tab.rawValue)
        }
        add(SettingsPane(title: "Search", content: AnyView(SettingsSearchResults(nav: nav, extra: extra))), id: Self.searchID)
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
