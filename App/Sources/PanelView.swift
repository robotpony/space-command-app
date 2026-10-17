import AppKit
import SwiftUI

/// What the panel is showing: the tab, each tab's scope, and search. UI state,
/// so it lives app-side (ARCHITECTURE.md, hybrid state).
@MainActor @Observable
final class PanelState {
    enum Tab: CaseIterable {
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

    var tab: Tab = .tasks {
        didSet { if tab != oldValue { endSearch() } }
    }
    private var scopes: [Tab: String] = [:]
    private(set) var searching = false
    /// Bumped by ⌘F, so a second ⌘F puts the cursor back in the field.
    private(set) var searchRequests = 0
    var query = ""
    /// The app's menu, for the ⋮ button.
    @ObservationIgnored var appMenu: () -> NSMenu = { NSMenu() }
    /// Opens About, for the mark.
    @ObservationIgnored var showAbout: () -> Void = {}

    var scope: String { scope(of: tab) }

    func scope(of tab: Tab) -> String {
        scopes[tab] ?? tab.scopes.first ?? tab.title
    }

    func setScope(_ scope: String) {
        scopes[tab] = scope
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
        searchRequests += 1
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
    /// here rather than by a main menu, since a menu bar app has none.
    func handleKey(_ event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command else { return false }
        switch event.charactersIgnoringModifiers {
        case "f": return startSearch()
        case "1": return pickScope(0)
        case "2": return pickScope(1)
        default: return false
        }
    }
}

struct PanelView: View {
    let state: PanelState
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
            #if DEBUG
            if SampleContent.enabled && state.tab == .tasks {
                ScrollView { SampleContent() }
                    .scrollIndicators(.never)
            }
            #endif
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

/// The mark, the title as the scope menu, and the tabs.
private struct PanelHeader: View {
    let state: PanelState

    var body: some View {
        HStack(spacing: 8) {
            MarkButton(action: state.showAbout)
            ScopeTitle(state: state)
            Spacer(minLength: 8)
            TabBar(state: state)
        }
        .padding(.horizontal, 4)
        .background(Palette.base)
    }
}

/// The title names the scope. Clicking it opens the scope menu, except on
/// Clipboard, which has none.
private struct ScopeTitle: View {
    let state: PanelState
    @State private var hovering = false
    @State private var frame = CGRect.zero

    var body: some View {
        let options = state.tab.scopes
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
            Button {
                showMenu(options)
            } label: {
                label
                    .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 6))
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, -4)
            .onHover { hovering = $0 }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
            .accessibilityLabel("Scope: \(state.scope)")
        }
    }

    /// A native menu under the title, with a check by the current scope and
    /// ⌘1 and ⌘2 shown against the first two options.
    private func showMenu(_ options: [String]) {
        guard let host = NSApp.keyWindow?.contentView else { return }
        let menu = NSMenu()
        for (index, option) in options.enumerated() {
            let item = ClosureMenuItem(title: option, keyEquivalent: index < 2 ? "\(index + 1)" : "") { [state] in
                state.setScope(option)
            }
            item.state = option == state.scope ? .on : .off
            menu.addItem(item)
        }
        menu.popUp(below: frame, in: host)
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
            // Its dots are thin in a narrower box, so it sits 4pt closer
            // than a tab would, to look evenly spaced.
            MoreButton(menu: state.appMenu)
                .padding(.leading, -4)
        }
    }
}

/// The ␣⌘ mark at the start of a header. Clicking it opens About.
struct MarkButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(nsImage: AppMark.image)
                .resizable()
                .frame(width: 24, height: 24)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("About Space Command")
        .accessibilityLabel("About Space Command")
    }
}

/// Opens the app's menu, the same one as right-clicking the mark: a
/// vertical ⋮, narrower than the tabs and never pressed, so it reads as
/// secondary rather than as another tab.
struct MoreButton: View {
    let menu: () -> NSMenu
    @State private var hovering = false
    @State private var frame = CGRect.zero

    var body: some View {
        Button {
            guard let host = NSApp.keyWindow?.contentView else { return }
            menu().popUp(below: frame, in: host)
        } label: {
            VStack(spacing: 2.5) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle().frame(width: 3, height: 3)
                }
            }
            .foregroundStyle(hovering ? Palette.text : Palette.dim)
            // The affordance floor: a 24pt-wide hit area, the tabs' height.
            .frame(width: 24, height: 28)
            .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
        .help("About, Settings…, Show Panel, Quit")
        .accessibilityLabel("Space Command menu")
    }
}

extension NSMenu {
    /// Opens under a SwiftUI frame. The hosting view is flipped, so the
    /// frame's global coordinates are already in its space.
    func popUp(below frame: CGRect, in host: NSView) {
        popUp(positioning: nil, at: NSPoint(x: frame.minX, y: frame.maxY + 4), in: host)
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
                .frame(width: 28, height: 28)
                .background(selected ? Palette.overlay : .clear, in: .rect(cornerRadius: 7))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(tab.title)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Search, scoped to the tab. Hidden until ⌘F; Esc puts it away.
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
        .onChange(of: state.searchRequests) { focused = true }
    }
}

/// The ▾ on a menu: one drawn chevron, the same everywhere (design/README.md,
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
