import AppKit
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

extension EnvironmentValues {
    /// Fits the Settings window to the open pane, for a pane whose height
    /// changes as it measures itself (`FitsContent`).
    @Entry var settingsRefit: @MainActor () -> Void = {}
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

    init(_ name: String, group: String = "", also: String = "") {
        self.name = name
        self.group = group
        self.also = also
    }

    func matches(_ query: String, in tab: SettingsTab) -> Bool {
        "\(tab.title) \(group) \(name) \(also)".localizedCaseInsensitiveContains(query)
    }
}

extension SettingsTab {
    /// Each pane's colour, as the teaser's feature cards have them; Dim
    /// for the app-wide panes. Terracotta is kept for #p0.
    var colour: Color {
        switch self {
        case .general, .advanced: Palette.dim
        case .appearance: Palette.clay
        case .folders, .licence: Palette.sage
        case .openIn: Palette.leaf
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

    init(pane: SettingsTab = .general) {
        self.pane = pane
    }

    var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    func open(_ tab: SettingsTab) {
        pane = tab
        query = ""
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
    let content: AnyView
    var refit: @MainActor () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(SettingsType.paneTitle)
                .padding(.horizontal, SettingsType.scaled(20))
                .padding(.top, SettingsType.scaled(14))
                .accessibilityAddTraits(.isHeader)
            content
        }
        // At the top when the sidebar is the taller.
        .frame(width: SettingsType.formWidth, alignment: .topLeading)
        .frame(maxHeight: .infinity, alignment: .top)
        // Its own, so a snapshot (which leaves out the window's) matches.
        .background(Color(nsColor: .windowBackgroundColor))
        .modifier(SettingsStyle())
        .environment(\.settingsRefit, refit)
    }
}

/// Search at the top, then the panes, Licence apart at the bottom.
struct SettingsSidebar: View {
    @Bindable var nav: SettingsNav
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsType.scaled(1)) {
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
            ForEach(SettingsTab.shown.filter { $0 != .licence }, id: \.self) { tab in
                PaneRow(tab: tab, nav: nav)
            }
            if SettingsTab.shown.contains(.licence) {
                // Apart, at the bottom, as System Settings has its account panes.
                Spacer(minLength: SettingsType.scaled(16))
                PaneRow(tab: .licence, nav: nav)
            }
        }
        .padding(SettingsType.scaled(10))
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
            .font(.system(size: side * 0.52, weight: .medium))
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

    var body: some View {
        let query = nav.query.trimmingCharacters(in: .whitespaces)
        let hits = SettingsTab.shown.flatMap { tab in
            tab.entries.filter { $0.matches(query, in: tab) }.map { (tab: tab, entry: $0) }
        }
        Form {
            if hits.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No settings match “\(query)”.")
                        Text("Try a word from a setting's name, like hotkey, dock or ignore.")
                            .font(SettingsType.note)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Section {
                    ForEach(hits, id: \.entry) { hit in
                        Button { nav.open(hit.tab) } label: {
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
        .fitsContent()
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
/// its own in a tab view without tabs, as Settings' tabs were, so the window
/// fits each pane as it's picked and as it grows or shrinks, keeping its top
/// edge where it is. Search's matches are one more pane.
final class SettingsContainer: NSViewController {
    private let nav: SettingsNav
    private let sidebar: NSHostingView<SettingsSidebar>
    private let tabs = PaneTabs()
    private static let searchID = "search"

    init(nav: SettingsNav, pane: (SettingsTab) -> AnyView) {
        self.nav = nav
        sidebar = NSHostingView(rootView: SettingsSidebar(nav: nav))
        super.init(nibName: nil, bundle: nil)
        tabs.tabStyle = .unspecified
        tabs.transitionOptions = []
        let refit: @MainActor () -> Void = { [weak self] in self?.refit() }
        for tab in SettingsTab.shown {
            add(SettingsPane(title: tab.title, content: pane(tab), refit: refit), id: tab.rawValue)
        }
        add(SettingsPane(title: "Search", content: AnyView(SettingsSearchResults(nav: nav)), refit: refit), id: Self.searchID)
        tabs.fit = { [weak self] _ in self?.refit() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func add(_ pane: SettingsPane, id: String) {
        let host = NSHostingController(rootView: pane)
        host.sizingOptions = [.preferredContentSize]
        let item = NSTabViewItem(viewController: host)
        item.identifier = id
        tabs.addTabViewItem(item)
    }

    override func loadView() {
        view = NSView()
        addChild(tabs)
        tabs.tabView.tabViewType = .noTabsNoBorder
        tabs.tabView.drawsBackground = false
        // Laid out with constraints, so a pane's own size holds the window
        // open as it grows, as Settings' tabs did.
        for child in [sidebar, tabs.view] {
            child.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(child)
        }
        NSLayoutConstraint.activate([
            sidebar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sidebar.topAnchor.constraint(equalTo: view.topAnchor),
            sidebar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            sidebar.widthAnchor.constraint(equalToConstant: SettingsType.sidebarWidth),
            tabs.view.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            tabs.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabs.view.topAnchor.constraint(equalTo: view.topAnchor),
            tabs.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        select()
        follow()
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

    /// The window's content for the open pane: the sidebar beside it, at
    /// least as tall as the sidebar's own rows.
    func contentSize(for pane: NSSize) -> NSSize {
        NSSize(width: SettingsType.sidebarWidth + pane.width, height: max(pane.height, sidebar.fittingSize.height))
    }

    /// The window at the open pane's size, before it's first shown.
    func sizeWindow() {
        guard let pane = selectedPane else { return }
        view.window?.setContentSize(contentSize(for: pane.fittingSize))
    }

    private var selectedPane: NSView? {
        tabs.tabViewItems.indices.contains(tabs.selectedTabViewItemIndex)
            ? tabs.tabViewItems[tabs.selectedTabViewItemIndex].viewController?.view : nil
    }

    /// Fits the window to the open pane as it lays out now.
    func refit() {
        guard let pane = selectedPane else { return }
        fit(pane.fittingSize)
    }

    private func fit(_ pane: NSSize) {
        guard pane != .zero, let window = view.window else { return }
        let content = window.frameRect(forContentRect: NSRect(origin: .zero, size: contentSize(for: pane)))
        guard content.size != window.frame.size else { return }
        var frame = window.frame
        frame.origin.y += frame.height - content.height
        frame.size = content.size
        window.setFrame(frame, display: true, animate: window.isVisible)
    }
}

/// The panes, without tabs: each one fits the window as it's picked and as
/// it grows or shrinks (a switch shows a section, an update arrives).
private final class PaneTabs: NSTabViewController {
    var fit: (NSSize) -> Void = { _ in }

    override func tabView(_ tabView: NSTabView, didSelect item: NSTabViewItem?) {
        super.tabView(tabView, didSelect: item)
        if let size = item?.viewController?.preferredContentSize { fit(size) }
    }

    override func preferredContentSizeDidChange(for viewController: NSViewController) {
        super.preferredContentSizeDidChange(for: viewController)
        guard tabViewItems.indices.contains(selectedTabViewItemIndex),
              viewController === tabViewItems[selectedTabViewItemIndex].viewController else { return }
        fit(viewController.preferredContentSize)
    }
}
