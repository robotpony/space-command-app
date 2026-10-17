import AppKit
import SwiftUI

/// What the panel is showing: the tab, each tab's scope, and search. UI state,
/// so it lives app-side (docs/architecture.md, hybrid state). The tab and the
/// scopes are kept across launches.
@MainActor @Observable
final class PanelState {
    enum Tab: String, CaseIterable {
        case tasks, ideas, posts, projects, clipboard

        var title: String {
            switch self {
            case .tasks: "Tasks"
            case .ideas: "Ideas"
            case .posts: "Posts"
            case .projects: "Projects"
            case .clipboard: "Clipboard"
            }
        }

        var symbol: String {
            switch self {
            case .tasks: "checkmark.square"
            case .ideas: "lightbulb"
            case .posts: "doc.text"
            case .projects: "folder"
            case .clipboard: "clipboard"
            }
        }

        /// The scope menu's fixed options; the first two get ⌘1 and ⌘2. Each
        /// project, group, site or folder follows them once the tab has its
        /// content. Clipboard has no scope menu.
        var scopes: [String] {
            switch self {
            case .tasks: ["Today", "All tasks"]
            case .ideas: ["All ideas"]
            case .posts: ["All sites"]
            case .projects: ["All projects"]
            case .clipboard: []
            }
        }

        /// Clipboard holds a handful of rows, so it has no search.
        var searchPrompt: String? {
            switch self {
            case .tasks: "Search tasks, tags, files"
            case .ideas: "Search ideas"
            case .posts: "Search posts"
            case .projects: "Search projects"
            case .clipboard: nil
            }
        }
    }

    var tab: Tab {
        didSet {
            guard tab != oldValue else { return }
            UserDefaults.standard.set(tab.rawValue, forKey: Self.tabKey)
            endSearch()
            leaveView()
        }
    }
    /// Options after the fixed ones, per tab: each project, site or folder.
    /// Read when the menu opens.
    @ObservationIgnored var moreScopes: (Tab) -> [String] = { _ in [] }
    /// Each tab's scope by name, as picked.
    private var scopes: [Tab: String] {
        didSet {
            let saved = Dictionary(uniqueKeysWithValues: scopes.map { ($0.key.rawValue, $0.value) })
            UserDefaults.standard.set(saved, forKey: Self.scopesKey)
        }
    }
    private(set) var searching = false
    var query = ""
    /// The app's menu, for the ⋮ button.
    @ObservationIgnored var appMenu: () -> NSMenu = { NSMenu() }
    /// Opens About, for the mark.
    @ObservationIgnored var showAbout: () -> Void = {}
    /// Opens Settings, for empty views that need a folder.
    @ObservationIgnored var showSettings: () -> Void = {}
    /// ⌘Z, while the panel is key.
    @ObservationIgnored var undo: () -> Void = {}
    /// Leaving the view: a tab, a scope, or the panel going away.
    @ObservationIgnored var leaveView: () -> Void = {}
    /// Puts the panel away: the ›, a double-click on the header, ⌘M and ⌘W.
    /// None of them quits.
    @ObservationIgnored var hide: () -> Void = {}
    /// Docked to the screen's left edge, so the › sits at the header's left.
    var dockedLeft = false

    private static let tabKey = "panel.tab"
    private static let scopesKey = "panel.scopes"
    /// What's kept across launches, for the panel's reset.
    static let keys = [tabKey, scopesKey]

    init() {
        let defaults = UserDefaults.standard
        tab = defaults.string(forKey: Self.tabKey).flatMap(Tab.init(rawValue:)) ?? .tasks
        let saved = defaults.dictionary(forKey: Self.scopesKey) as? [String: String] ?? [:]
        scopes = Dictionary(uniqueKeysWithValues: saved.compactMap { key, value in Tab(rawValue: key).map { ($0, value) } })
    }

    /// Reset Panel State…: the first tab, each at its first scope.
    func reset() {
        tab = .tasks
        scopes = [:]
    }

    /// The scope menu: the fixed options, then the tab's own.
    func scopeOptions(for tab: Tab) -> [String] {
        tab.scopes + moreScopes(tab)
    }

    var scope: String { scope(of: tab) }

    /// A saved scope that's gone (a project removed or renamed) falls back
    /// to the tab's first option, and comes back if it does.
    func scope(of tab: Tab) -> String {
        let options = scopeOptions(for: tab)
        if let saved = scopes[tab], options.contains(saved) { return saved }
        return options.first ?? tab.title
    }

    func setScope(_ scope: String) {
        guard scopes[tab] != scope else { return }
        scopes[tab] = scope
        leaveView()
    }

    /// ⌘1 and ⌘2. False when this tab has no such option.
    func pickScope(_ index: Int) -> Bool {
        guard tab.scopes.indices.contains(index) else { return false }
        setScope(tab.scopes[index])
        return true
    }

    /// ⌘F. False on a tab without search.
    func startSearch() -> Bool {
        guard tab.searchPrompt != nil else { return false }
        searching = true
        return true
    }

    /// Esc. False when there was no search to put away.
    @discardableResult
    func endSearch() -> Bool {
        guard searching else { return false }
        searching = false
        query = ""
        return true
    }

    /// The panel's own keys, which work whenever it's key. They're answered
    /// here, ahead of the main menu, which holds only the app-wide keys.
    func handleKey(_ event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command else { return false }
        switch event.charactersIgnoringModifiers {
        // A second ⌘F puts search away, as Esc does.
        case "f": return searching ? endSearch() : startSearch()
        case "1": return pickScope(0)
        case "2": return pickScope(1)
        case "z" where !searching:
            undo()
            return true
        // Minimize and Close, in Mac terms: both just hide the panel.
        case "m", "w":
            hide()
            return true
        default: return false
        }
    }
}

struct PanelView: View {
    let state: PanelState
    let tasks: TasksController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PanelHeader(state: state)
                .zIndex(1)
            if state.searching, let prompt = state.tab.searchPrompt {
                SearchField(state: state, prompt: prompt)
                    // Slides in from under the header (Reduce Motion: fades).
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
            if state.tab == .tasks {
                TasksView(state: state, tasks: tasks)
            } else {
                // Every tab leads with the focus. Until a tab's scopes name
                // projects, its card is Today's.
                TodaysFocus(tasks: tasks)
            }
            Spacer(minLength: 0)
        }
        .animation(.snappy(duration: 0.2), value: state.searching)
        .padding(EdgeInsets(top: 14, leading: 12, bottom: 12, trailing: 12))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Solid charcoal, not Liquid Glass: an anchor, not a toy.
        .background(Palette.base, in: .rect(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Palette.edge))
    }
}

/// The mark, the title as the scope menu, and the tabs. A double-click on
/// the empty space hides the panel; a drag there still moves it.
private struct PanelHeader: View {
    let state: PanelState

    var body: some View {
        HStack(spacing: 8) {
            MarkButton(action: { state.showAbout() })
            // The title takes the room it needs before the empty space does.
            ScopeTitle(state: state)
                .layoutPriority(1)
            Color.clear
                .frame(minWidth: 8, maxWidth: .infinity, maxHeight: 28)
                .overlay(HeaderSpace { state.hide() })
            TabBar(state: state)
        }
        // The ⋮'s box overhangs the content edge, so its dots line up with
        // the cards' right edge below.
        .padding(.leading, 4)
        .padding(.trailing, -10)
        .background(Palette.base)
    }
}

/// The title names the scope. Clicking it opens the scope menu, except on
/// Clipboard, which has none.
private struct ScopeTitle: View {
    let state: PanelState
    @State private var hovering = false

    var body: some View {
        let options = state.scopeOptions(for: state.tab)
        let label = HStack(spacing: 4) {
            Text(state.scope)
                .font(Typeface.ui(16, weight: .semibold))
                .foregroundStyle(Palette.text)
                .lineLimit(1)
            if !options.isEmpty {
                Chevron()
                    .stroke(Palette.dim, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    .frame(width: 12, height: 12)
            }
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 24)

        if options.isEmpty {
            label
        } else {
            label
                .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 6))
                .padding(.horizontal, -4)
                .overlay(ClickTarget(opensMenu: true, onHover: { hovering = $0 }) { showMenu(options, from: $0) })
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Scope: \(state.scope)")
                .accessibilityAddTraits(.isButton)
        }
    }

    /// A native menu under the title, with a check by the current scope and
    /// ⌘1 and ⌘2 shown against the first two options.
    private func showMenu(_ options: [String], from view: NSView) {
        let menu = NSMenu()
        for (index, option) in options.enumerated() {
            let item = ClosureMenuItem(title: option, keyEquivalent: index < 2 ? "\(index + 1)" : "") { [state] in
                state.setScope(option)
            }
            item.state = option == state.scope ? .on : .off
            menu.addItem(item)
        }
        menu.popUp(below: view)
    }
}

/// The four file views, Clipboard, then the ⋮, evenly spaced: the header's
/// width goes to the title.
private struct TabBar: View {
    let state: PanelState

    var body: some View {
        HStack(spacing: 2) {
            ForEach([PanelState.Tab.tasks, .ideas, .posts, .projects], id: \.self) { tab in
                TabButton(tab: tab, state: state)
            }
            TabButton(tab: .clipboard, state: state)
            // Its dots are thinner than a tab's glyph, so it sits 4pt closer
            // than a tab would, to look evenly spaced.
            // Read when clicked: the app sets these after the panel is built,
            // and they aren't observed.
            MoreButton(menu: { state.appMenu() })
                .padding(.leading, -4)
        }
    }
}

/// The ␣⌘ mark at the start of a header. Clicking it opens About.
struct MarkButton: View {
    let action: () -> Void

    var body: some View {
        Image(nsImage: AppMark.image)
            .resizable()
            .frame(width: 24, height: 24)
            .overlay(ClickTarget(toolTip: "About Space Command") { _ in action() })
            .accessibilityElement()
            .accessibilityLabel("About Space Command")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

/// Opens the app's menu, the same one as right-clicking the mark: a
/// vertical ⋮, narrower than the tabs and never pressed, so it reads as
/// secondary rather than as another tab. Like the tabs, it has no hover state.
struct MoreButton: View {
    let menu: () -> NSMenu

    var body: some View {
        VStack(spacing: 2.5) {
            ForEach(0..<3, id: \.self) { _ in
                Circle().frame(width: 3, height: 3)
            }
        }
        .foregroundStyle(Palette.dim)
        // The affordance floor: a 24pt-wide hit area, the tabs' height.
        .frame(width: 24, height: 28)
        .overlay(ClickTarget(toolTip: "Hide Panel, About, Settings…, Quit", opensMenu: true) { menu().popUp(below: $0, trailing: true) })
        .accessibilityElement()
        .accessibilityLabel("Space Command menu")
        .accessibilityAddTraits(.isButton)
    }
}

/// The header's empty space: a double-click hides the panel, and a drag
/// moves it, as the window background does elsewhere.
private struct HeaderSpace: NSViewRepresentable {
    let action: () -> Void

    final class Space: NSView {
        var action: () -> Void = {}

        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 { return action() }
            window?.performDrag(with: event)
        }
    }

    func makeNSView(context: Context) -> Space { Space() }

    func updateNSView(_ view: Space, context: Context) {
        view.action = action
    }
}

/// The click target for a header control, in AppKit. In the panel, which
/// never activates the app, SwiftUI's buttons fired twice with a tooltip.
/// This takes the first click without the panel being key, opens a menu on
/// mouse-down as a pop-up button does, and acts on mouse-up otherwise.
struct ClickTarget: NSViewRepresentable {
    var toolTip: String?
    var opensMenu = false
    var onHover: ((Bool) -> Void)?
    let action: (NSView) -> Void

    final class Target: NSView {
        var opensMenu = false
        var onHover: ((Bool) -> Void)?
        var action: (NSView) -> Void = { _ in }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            guard opensMenu else { return }
            // Never activate the app here: activating cancels a menu that's
            // opening, so the first click would only flicker.
            action(self)
            onHover?(false)
        }

        override func mouseUp(with event: NSEvent) {
            guard !opensMenu, bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
            action(self)
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            guard onHover != nil else { return }
            addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                           owner: self))
        }

        override func mouseEntered(with event: NSEvent) { onHover?(true) }
        override func mouseExited(with event: NSEvent) { onHover?(false) }
    }

    func makeNSView(context: Context) -> Target { Target() }

    func updateNSView(_ view: Target, context: Context) {
        view.toolTip = toolTip
        view.opensMenu = opensMenu
        view.onHover = onHover
        view.action = action
    }
}

@MainActor
extension NSMenu {
    /// Opens just under `view`, left edges aligned, or right edges for a
    /// control at the trailing end, so the menu stays clear of the pointer.
    func popUp(below view: NSView, trailing: Bool = false) {
        let below = view.isFlipped ? view.bounds.maxY + 4 : view.bounds.minY - 4
        let x = trailing ? view.bounds.maxX - size.width : view.bounds.minX
        popUp(positioning: nil, at: NSPoint(x: x, y: below), in: view)
    }
}

private struct TabButton: View {
    let tab: PanelState.Tab
    let state: PanelState

    var body: some View {
        let selected = state.tab == tab
        Button {
            state.tab = tab
        } label: {
            Image(systemName: tab.symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(selected ? Palette.text : Palette.dim)
                .frame(width: 24, height: 28)
                .background(selected ? Palette.overlay : .clear, in: .rect(cornerRadius: 7))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(tab.title)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Search, scoped to the tab. Hidden until ⌘F; Esc or a second ⌘F puts it away.
private struct SearchField: View {
    let state: PanelState
    let prompt: String
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var state = state
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Palette.faint)
            TextField(prompt, text: $state.query, prompt: Text(prompt).foregroundStyle(Palette.faint))
                .textFieldStyle(.plain)
                .font(Typeface.ui(12.5))
                .foregroundStyle(Palette.text)
                .focused($focused)
                .onExitCommand { state.endSearch() }
            Text("esc")
                .font(Typeface.mono(10))
                .foregroundStyle(Palette.faint)
                .padding(.horizontal, 4)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Palette.faint))
                .opacity(0.8)
                .onTapGesture { state.endSearch() }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Close search")
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Palette.overlay, in: .rect(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Palette.sage.opacity(focused ? 0.6 : 0), lineWidth: 2)
        }
        .onAppear { focused = true }
    }
}

/// The ▾ on a menu: one drawn chevron, the same everywhere (docs/design/README.md,
/// affordances).
struct Chevron: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = min(rect.width, rect.height) / 12
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 2.5 * unit, y: rect.minY + 4.5 * unit))
        path.addLine(to: CGPoint(x: rect.minX + 6 * unit, y: rect.minY + 8 * unit))
        path.addLine(to: CGPoint(x: rect.minX + 9.5 * unit, y: rect.minY + 4.5 * unit))
        return path
    }
}

/// A menu item that runs a closure, for menus built in SwiftUI views.
final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, keyEquivalent: String = "", handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: keyEquivalent)
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func run() { handler() }
}

