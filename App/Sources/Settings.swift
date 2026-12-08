import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// Settings is the native window: toolbar tabs, plain grouped rows, system
/// greys, and Sage as the accent (docs/design/settings.md, Settings). Posts
/// and Shortcuts join as the features they set arrive.
enum SettingsTab: String, CaseIterable {
    case general, appearance, folders, openIn = "open-in", integrations, tasks, hugoSites = "hugo-sites", clipboard, advanced, licence

    /// The tabs this build has: the store build has no licence keys.
    static var shown: [SettingsTab] {
        #if LICENSING
        Licensing.on ? allCases : allCases.filter { $0 != .licence }
        #else
        allCases.filter { $0 != .licence }
        #endif
    }

    var title: String {
        switch self {
        case .general: "General"
        case .appearance: "Appearance"
        case .folders: "Folders"
        case .openIn: "Open In"
        case .integrations: "Integrations"
        case .tasks: "Tasks"
        case .hugoSites: "Sites"
        case .clipboard: "Clipboard"
        case .advanced: "Advanced"
        case .licence: "Licence and Updates"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "circle.lefthalf.filled"
        case .folders: "folder"
        case .openIn: "arrow.up.forward.app"
        case .integrations: "puzzlepiece.extension"
        case .tasks: "checklist"
        case .hugoSites: "globe"
        case .clipboard: "clipboard"
        case .advanced: "slider.horizontal.3"
        case .licence: "key"
        }
    }
}

/// One Settings window, brought back to the front when asked again.
@MainActor
final class SettingsWindow {
    private let library: Library
    private let updates: Updates
    private let sites: () -> [HugoSite]
    private let resetPanel: () -> Void
    private let folderInView: () -> RootID?
    private let openAt: (URL, Int) -> Void
    private var window: NSWindow?
    private var container: SettingsContainer?
    private static let frameName = "Settings"
    private let nav = SettingsNav()

    init(library: Library, updates: Updates, sites: @escaping () -> [HugoSite] = { [] }, resetPanel: @escaping () -> Void,
         folderInView: @escaping () -> RootID? = { nil }, openAt: @escaping (URL, Int) -> Void = { _, _ in }) {
        self.library = library
        self.updates = updates
        self.sites = sites
        self.resetPanel = resetPanel
        self.folderInView = folderInView
        self.openAt = openAt
    }

    var isVisible: Bool { window?.isVisible == true }

    /// Site settings…: Sites, on that site's own page.
    func show(site: RootPath) {
        show(.hugoSites)
        nav.open(.hugoSites, site: site)
    }

    /// Search's entry for each site, "Sites › <name>", opening its page
    /// (question 91). Made from the list the pane draws, so it follows it.
    private func siteEntries(_ tab: SettingsTab) -> [SettingsEntry] {
        guard tab == .hugoSites else { return [] }
        return sites().map { site in
            SettingsEntry(site.name, group: "Site settings", site: site.ref)
        }
    }

    /// The title of the page open inside a pane: the open site's name, in Sites.
    private func page(_ tab: SettingsTab) -> String? {
        if tab == .folders, let id = nav.folder {
            return library.roots.contains { $0.id == id } ? "Folder" : nil
        }
        guard tab == .hugoSites, let ref = nav.site else { return nil }
        return sites().first { $0.ref == ref }?.name
    }

    func show(_ tab: SettingsTab? = nil) {
        makeWindow(tab)
        // A menu bar app isn't active on its own, and macOS may decline to
        // activate it, so the window is also put in front regardless, as
        // About is (BUGS.md, Settings opening behind other windows).
        NSApp.activate()
        hideWindowButtons()
        window?.makeKeyAndOrderFront(nil)
        // Nothing takes the keyboard as it opens: search would draw focused
        // for a frame and blink (BUGS.md, Settings blinks at its top-left).
        // A click or ⌘F gives it the keyboard.
        window?.makeFirstResponder(nil)
        window?.orderFrontRegardless()
    }

    /// Only the sidebar's own close button shows. Hidden again on every
    /// show, in case AppKit put them back.
    private func hideWindowButtons() {
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window?.standardWindowButton(button)?.isHidden = true
        }
    }

    /// The window, made once, on `tab` if one's given, but not shown.
    private func makeWindow(_ tab: SettingsTab?) {
        // The first open starts the history on that pane, with nothing behind it.
        if let tab, SettingsTab.shown.contains(tab) { nav.open(tab, replacing: window == nil) }
        if window == nil {
            #if DEBUG
            // --settings-search <text>: search's matches, for --snapshot.
            let args = CommandLine.arguments
            if let flag = args.firstIndex(of: "--settings-search"), flag + 1 < args.count { nav.query = args[flag + 1] }
            #endif
            let container = SettingsContainer(nav: nav, page: { [unowned self] in page($0) },
                                              extra: { [unowned self] in siteEntries($0) }) { [unowned self] in view(for: $0) }
            let window = SettingsPanelWindow(contentViewController: container)
            window.undo = { [library] in Task { _ = await library.undoLast() } }
            window.back = { [nav] in nav.back() }
            window.forward = { [nav] in nav.forward() }
            // Dressed as About is: the stripe in place of the title bar, and
            // only a small close button, in the sidebar's corner
            // (docs/design/settings.md, Settings like About). The title
            // stays for the Window menu and Mission Control.
            // Resizable from the start: one size for every pane, kept between
            // them and between opens, that you can change (docs/design/settings.md,
            // Settings sidebar). Changing the style mask later rebuilds the
            // title bar, and its buttons came back after being hidden.
            window.styleMask = [.titled, .closable, .fullSizeContentView, .resizable]
            window.title = "Settings"
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                window.standardWindowButton(button)?.isHidden = true
            }
            window.isReleasedWhenClosed = false
            // Opens on the desktop you're on, not the one it was first shown on.
            window.collectionBehavior.insert(.moveToActiveSpace)
            window.contentMinSize = container.minimumSize
            window.setContentSize(container.defaultSize)
            var remembers = true
            #if DEBUG
            // --settings-size <w>x<h>: a fixed size, for --snapshot, not saved.
            if let flag = args.firstIndex(of: "--settings-size"), flag + 1 < args.count {
                let parts = args[flag + 1].lowercased().split(separator: "x").compactMap { Double($0) }
                if parts.count == 2 { window.setContentSize(NSSize(width: parts[0], height: parts[1])) }
                remembers = false
            }
            #endif
            if !remembers || !window.setFrameUsingName(Self.frameName) { window.center() }
            if remembers { window.setFrameAutosaveName(Self.frameName) }
            self.window = window
            self.container = container
        }
        library.retryUnavailable()
    }

    private func view(for tab: SettingsTab) -> AnyView {
        let content: AnyView = switch tab {
        case .general: AnyView(GeneralSettings(updates: updates))
        case .appearance: AnyView(AppearanceSettings())
        case .folders: AnyView(FoldersSettings(library: library, nav: nav))
        case .openIn: AnyView(OpenInSettings(library: library))
        case .integrations: AnyView(IntegrationsSettings(library: library))
        case .tasks: AnyView(TasksSettings(library: library, folderInView: folderInView, openAt: openAt))
        case .hugoSites: AnyView(HugoSitesSettings(sites: sites, nav: nav, library: library))
        case .clipboard: AnyView(ClipboardSettings(library: library))
        case .advanced: AnyView(AdvancedSettings(library: library, resetPanel: resetPanel))
        case .licence: licenceView
        }
        return content
    }

    private var licenceView: AnyView {
        #if LICENSING
        AnyView(LicenceSettings(updates: updates))
        #else
        AnyView(EmptyView())
        #endif
    }

    #if DEBUG
    /// Draws a pane to a PNG, like the panel's `--snapshot`, then runs `done`.
    /// The window is all content view, stripe and close button included.
    /// Never shown: it's laid out and drawn off screen, so a test run
    /// doesn't take the screen or the keyboard.
    func snapshot(_ tab: SettingsTab, to path: String, done: @escaping () -> Void = {}) {
        makeWindow(tab)
        // --settings-site <name>: that site's page in Sites, ignoring case.
        let args = CommandLine.arguments
        // --settings-folder <name>: that watched folder's page in Folders,
        // by its path's last component, ignoring case.
        if tab == .folders, let flag = args.firstIndex(of: "--settings-folder"), flag + 1 < args.count {
            let name = args[flag + 1]
            if let root = library.roots.first(where: { $0.info.url.lastPathComponent.caseInsensitiveCompare(name) == .orderedSame }) {
                nav.open(.folders, folder: root.id)
            }
        }
        if tab == .hugoSites, let flag = args.firstIndex(of: "--settings-site"), flag + 1 < args.count {
            let name = args[flag + 1]
            if let ref = sites().first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })?.ref {
                nav.open(.hugoSites, site: ref)
            }
        }
        window?.contentView?.layoutSubtreeIfNeeded()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [window] in
            defer { done() }
            guard let view = window?.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        }
    }

    /// `--add-format [--format-glob <glob>]` with `--settings tasks`: Your
    /// formats' + sheet, for the first folder, drawn on its own, since a
    /// sheet on a window that's never shown isn't drawn.
    func snapshotAddFormat(to path: String, done: @escaping () -> Void) {
        Task {
            // The first scan, before the counts are read.
            for _ in 0..<100 where library.full == nil { try? await Task.sleep(for: .milliseconds(100)) }
            guard let root = library.roots.first else { return done() }
            let paths = await library.paths(in: root.id)
            let args = CommandLine.arguments
            let glob = args.firstIndex(of: "--format-glob").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } ?? ""
            let creates = !FileManager.default.fileExists(atPath: Library.configURL(of: root.info.url).path)
            let host = NSHostingView(rootView: AddFormatSheet(root: root, paths: paths, creates: creates, glob: glob,
                                                              add: { _, _, _ in }, cancel: {})
                .background(Palette.base).modifier(SettingsStyle()))
            host.frame.size = host.fittingSize
            host.layoutSubtreeIfNeeded()
            try? await Task.sleep(for: .milliseconds(300))
            if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                host.cacheDisplay(in: host.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            }
            done()
        }
    }
    #endif
}

/// ⌘Z here takes back the last write Settings made (a format added,
/// removed or fixed, an ignore), unless a text field is being edited,
/// where it undoes the typing. ⌘W closes it here, since its own close
/// button is hidden. ⌘[ and ⌘] go back and forward, as ‹ › do.
private final class SettingsPanelWindow: KeyWindow {
    var undo: () -> Void = {}
    var back: () -> Void = {}
    var forward: () -> Void = {}

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command else {
            return super.performKeyEquivalent(with: event)
        }
        if event.charactersIgnoringModifiers == "z", !(firstResponder is NSText) {
            undo()
            return true
        }
        if event.charactersIgnoringModifiers == "w" {
            close()
            return true
        }
        if event.charactersIgnoringModifiers == "[" {
            back()
            return true
        }
        if event.charactersIgnoringModifiers == "]" {
            forward()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
extension SettingsTab {
    /// What search finds on each pane, listed beside its form.
    var entries: [SettingsEntry] {
        switch self {
        case .general: GeneralSettings.search + GeneralSettings.updatesSearch
        case .appearance: AppearanceSettings.search
        case .folders: FoldersSettings.search
        case .openIn: OpenInSettings.search
        case .integrations: IntegrationsSettings.search
        case .tasks: TasksSettings.search
        case .hugoSites: HugoSitesSettings.search
        case .clipboard: ClipboardSettings.search
        case .advanced: AdvancedSettings.search
        case .licence: licenceEntries
        }
    }

    private var licenceEntries: [SettingsEntry] {
        #if LICENSING
        Licensing.on ? LicenceSettings.search : []
        #else
        []
        #endif
    }
}

// MARK: General

private struct GeneralSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Launch at login", group: "Startup", also: "startup open at login"),
        SettingsEntry("Show or hide the panel", group: "Panel", also: "hotkey shortcut keyboard"),
        SettingsEntry("Dock to screen edges", group: "Panel", also: "dock docking snap edge sidebar"),
        SettingsEntry("Keep panel in front", group: "Panel", also: "floating float docked cover covered never always"),
        SettingsEntry("Reopen where you left it", group: "Panel", also: "restore launch relaunch position frame remember"),
        SettingsEntry("Quiet", group: "Projects", also: "quiet mode hotkey shortcut stale fold dot"),
        SettingsEntry("Draft in progress", group: "Projects", also: "today post blog writing"),
        SettingsEntry("Latest copy", group: "Projects", also: "today clipboard"),
        SettingsEntry("Suggest folders that look like projects", group: "Projects", also: "suggestions plan chapters"),
        SettingsEntry("Stale after", group: "Projects", also: "inactive activity days"),
    ]
    /// Updates' entries, while it's here: with licensing off (version 1),
    /// so never in the store build, which has no Sparkle.
    static var updatesSearch: [SettingsEntry] {
        #if LICENSING
        Licensing.on ? [] : UpdatesSection.search
        #else
        []
        #endif
    }
    let updates: Updates
    @Bindable private var prefs = Preferences.shared

    /// How the app runs (docs/design/settings.md, Settings regroup, B): the
    /// panel with its hotkey, Quiet with its own beside its switch, and
    /// Stale after. Squash went to Tasks and Clipboard, the docs threshold
    /// to Advanced, and Updates to Licence and Updates (0.136.3), and back
    /// here at the end while licensing is off (0.172.1). How things look
    /// is on Appearance.
    var body: some View {
        Form {
            PaneCard(tab: .general)
            Section(settings: "Startup", explain: "What happens when you log in.") {
                Toggle("Launch at login", isOn: Binding(get: { prefs.launchAtLogin }, set: { prefs.setLaunchAtLogin($0) }))
            }
            Section(settings: "Panel", explain: "How you open the panel, where it sits, and what it stays in front of.") {
                LabeledContent {
                    ShortcutRecorder(action: .panel)
                } label: {
                    Text("Show or hide the panel")
                }
                Toggle(isOn: $prefs.dockToEdges) {
                    Text("Dock to screen edges")
                    Text("Drop the panel near an edge to dock it at full height.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Picker(selection: $prefs.keepInFront) {
                    ForEach(KeepInFront.allCases, id: \.self) { Text($0.title) }
                } label: {
                    Text("Keep panel in front")
                    Text("Over other apps' windows.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Toggle(isOn: $prefs.reopenWhereLeft) {
                    Text("Reopen where you left it")
                }
            }
            Section(settings: "Projects", explain: "What Today's Projects board shows, and when a project goes quiet.") {
                LabeledContent {
                    HStack(spacing: 10) {
                        ShortcutRecorder(action: .quietMode)
                        Toggle("Quiet", isOn: $prefs.quietMode)
                            .labelsHidden()
                            .toggleStyle(SettingsSwitch())
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("Quiet")
                        InfoButton("Folds projects with no activity past Stale after into Quiet on Today's Projects, and hides the #p0 dot, Today's draft and copy lines, and the Clipboard's question dots. A project with a focus or a #p0 stays out.")
                    }
                    Text("Folds inactive projects, and hides the extras.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                // Today's two lines under the focus card, which Quiet hides
                // (question 145; on Tasks › Today before).
                Toggle(isOn: $prefs.draftInToday) {
                    Text("Draft in progress")
                    Text("Your last-changed draft, on Today.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Toggle(isOn: $prefs.latestCopyInToday) {
                    Text("Latest copy")
                    Text("Your newest copy, on Today.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Toggle(isOn: $prefs.suggestProjects) {
                    Text("Suggest folders that look like projects")
                    Text("Offered on Today. Nothing is added without your say.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Picker("Stale after", selection: $prefs.staleDays) {
                    ForEach(Self.dayChoices(prefs.staleDays), id: \.self) { Text("\($0) days without activity") }
                }
            }
            // Version 1 has no Licence tab, so Updates comes home (0.172.1).
            if !Licensing.on { UpdatesSection(updates: updates) }
        }
        .formStyle(.grouped)
        .fillsPane()
    }

    /// The presets, plus the current value if it was set some other way.
    static func dayChoices(_ current: Int) -> [Int] {
        Array(Set([14, 30, 60, 90, current])).sorted()
    }

}

/// Updates: automatic checks, the version and Check Now. On Licence and
/// Updates since 0.136.3 (the user, 2026-10-28; PLAN › Phase 22).
struct UpdatesSection: View {
    static let search: [SettingsEntry] = [
        SettingsEntry("Check for updates automatically", group: "Updates", also: "sparkle version check now"),
    ]
    let updates: Updates

    var body: some View {
        if updates.isAvailable {
            Section(settings: "Updates", explain: "New versions of Space Command, from space-command.ca.") {
                Toggle("Check for updates automatically", isOn: Binding(get: { updates.automaticallyChecks },
                                                                       set: { updates.automaticallyChecks = $0 }))
                LabeledContent {
                    Button("Check Now") { updates.checkNow() }
                } label: {
                    Text(Self.version)
                }
            }
        }
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        return "Version \(info?["CFBundleShortVersionString"] as? String ?? "?")\(AboutView.debugTag) (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }
}

// MARK: Integrations

/// What Space Command works with beyond its own folders: built ones only,
/// and a way to ask for another (docs/design/settings.md, Integrations;
/// mock docs/design/mocks/settings-integrations.html). Hugo stays on Hugo
/// Sites.
private struct IntegrationsSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Space Command for Obsidian", also: "plugin obsidian extension integration"),
        SettingsEntry("Space Command for VS Code", also: "vscode cursor vscodium extension integration editor"),
        SettingsEntry("Space Command for Claude Code", also: "plugin claude code questions answers agent map integration download install"),
        SettingsEntry("Request an Integration", also: "plugin extension integration request support email"),
    ]
    let library: Library

    var body: some View {
        Form {
            PaneCard(tab: .integrations)
            Section {
                Group {
                    // Read-only, the opener's own check; it never installs or
                    // writes to a vault.
                    IntegrationRow(title: "Space Command for Obsidian", status: pluginStatus,
                                   get: "Get Plugin…", pageName: "the Space Command for Obsidian page", page: ObsidianLink.pluginPage)
                    IntegrationRow(title: "Space Command for VS Code", status: VSCodeExtension.status(),
                                   get: "Get Extension…", pageName: "the Space Command for VS Code page", page: VSCodeExtension.page)
                    ClaudeCodeRow()
                }
                .modifier(SurfaceRows())
            } header: {
                GroupHeading(title: "Plugins and extensions", explain: "Space Command in the other apps you use: Obsidian, VS Code, and Claude Code.")
            } footer: {
                HStack {
                    Spacer()
                    Button("Request an Integration…") { NSWorkspace.shared.open(Self.request) }
                        .help("Ask for an integration on space-command.ca")
                }
            }
        }
        .formStyle(.grouped)
        .fillsPane()
    }

    /// A mail to support, written in the user's mail app and sent only
    /// when they send it.
    static var request: URL {
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = "support@space-command.ca"
        parts.queryItems = [URLQueryItem(name: "subject", value: "Integration request"),
                            URLQueryItem(name: "body", value: "\n\n— \(UpdatesSection.version)")]
        return parts.url ?? URL(string: "mailto:support@space-command.ca")!
    }

    /// On, with "3 vaults" in the tooltip; Update available when one is too
    /// old to open notes at their line; or Not installed.
    private var pluginStatus: IntegrationStatus {
        let vaults = (library.full?.vaults ?? []).compactMap { vault in
            library.url(of: vault.root).map { vault.path.isEmpty ? $0 : $0.appending(path: vault.path) }
        }
        let plugins = vaults.map(Opener.plugin(in:)).filter { $0 != .missing }
        guard !plugins.isEmpty else { return .notInstalled }
        let on = count(plugins.count, "vault")
        let old = plugins.count { $0 == .outdated }
        return old == 0 ? IntegrationStatus(kind: .on, detail: on)
            : IntegrationStatus(kind: .warn, detail: "\(on); \(old) \(old == 1 ? "needs" : "need") the update")
    }
}

/// An integration's state, as a dot and a word (questions 171–172), the
/// details in its tooltip.
struct IntegrationStatus {
    var kind: StatusDot.Kind
    var detail: String?
    static let notInstalled = IntegrationStatus(kind: .off)

    var word: String {
        switch kind {
        case .on: "On"
        case .warn: "Update available"
        case .off: "Not installed"
        }
    }
}

/// An integration's row: its name, its status, and a button that follows
/// it: Get… when it's not installed, Update… when it's out of date, and
/// Learn More…, a link to its page, when it's current (question 176). With no status (the sandboxed
/// build can't look), just Get….
private struct IntegrationRow: View {
    let title: String
    let status: IntegrationStatus?
    let get: String
    let pageName: String
    let page: URL

    var body: some View {
        LabeledContent {
            switch status?.kind {
            case .on:
                Button("Learn More…") { NSWorkspace.shared.open(page) }
                    .buttonStyle(.link)
                    .help("Open \(pageName)")
            case .warn:
                Button("Update…") { NSWorkspace.shared.open(page) }
                    .help("Open \(pageName) for the update")
            case .off, nil:
                Button(get) { NSWorkspace.shared.open(page) }
                    .help("Open \(pageName)")
            }
        } label: {
            Text(title)
            if let status { StatusDot(status.kind, status.word, detail: status.detail).font(SettingsType.note) }
        }
    }
}

/// Space Command for Claude Code's row: the zip, then the commands to copy,
/// since only Claude Code can install it (docs/design/claude.md, The plugin
/// installs from a zip on the site). Nothing is run or written from here.
private struct ClaudeCodeRow: View {
    @State private var copied = false

    var body: some View {
        let state = ClaudeCodePlugin.state()
        let updating = state.installed && !state.upToDate
        LabeledContent {
            HStack {
                if state.status?.kind == .on {
                    Button("Learn More…") { NSWorkspace.shared.open(ClaudeCodePlugin.page) }
                        .buttonStyle(.link)
                        .help("Open the Space Command for Claude Code page")
                } else {
                    Button(copied ? "Copied" : updating ? "Copy Update Steps" : "Copy Install Steps") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(updating ? ClaudeCodePlugin.updateSteps : ClaudeCodePlugin.installSteps, forType: .string)
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                    }
                    .help("Copy the Terminal commands, starting with putting the download in your home folder")
                    Button(updating ? "Update…" : "Download…") { NSWorkspace.shared.open(ClaudeCodePlugin.download) }
                        .help("Download Space Command for Claude Code \(ClaudeCodePlugin.offered)")
                }
            }
        } label: {
            Text("Space Command for Claude Code")
            if let status = state.status { StatusDot(status.kind, status.word, detail: status.detail).font(SettingsType.note) }
        }
    }
}

/// Space Command for Claude Code (integrations/claude-code/): whether it's
/// installed, read from Claude Code's list and never written to.
enum ClaudeCodePlugin {
    /// The version space-command.ca offers: keep in step with
    /// integrations/claude-code/.claude-plugin/plugin.json.
    static let offered = "0.3.1"
    static var download: URL {
        URL(string: "https://space-command.ca/help/downloads/space-command-claude-code-\(offered).zip")!
    }
    static let page = URL(string: "https://space-command.ca/help/claude-code/")!
    /// The folder goes to the home folder first, where it has to stay
    /// (question 171): unzipped from the zip in Downloads, or moved there
    /// when Safari has unzipped it already, with one plain line when
    /// neither is there (question 177). Its logic runs in `sh -c`, so it
    /// pastes into fish and zsh alike.
    static var installSteps: String { """
        \(fetch(update: false))
        claude plugin marketplace add ~/space-command-claude-code
        claude plugin install space-command@space-command
        """ }
    static var updateSteps: String { """
        \(fetch(update: true))
        claude plugin marketplace update space-command
        claude plugin update space-command@space-command
        """ }

    /// The first step. An update replaces the folder that's there.
    static func fetch(update: Bool) -> String {
        let zip = "space-command-claude-code-\(offered).zip"
        let unzip = update ? "unzip -o -q \(zip) -d ~" : "unzip -q \(zip) -d ~"
        let move = update ? "rm -rf ~/space-command-claude-code && mv space-command-claude-code ~/" : "mv space-command-claude-code ~/"
        return "sh -c 'cd ~/Downloads && if [ -f \(zip) ]; then \(unzip); elif [ -d space-command-claude-code ]; then \(move); "
            + "else echo \"No Space Command for Claude Code download found in Downloads.\"; exit 1; fi'"
    }

    struct State {
        var installed = false
        var upToDate = false
        /// Nil in the sandboxed build, which can't read Claude Code's list.
        var status: IntegrationStatus?
    }

    static func state() -> State {
        guard ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] == nil else { return State() }
        let home = getpwuid(getuid()).flatMap { $0.pointee.pw_dir.map { String(cString: $0) } } ?? NSHomeDirectory()
        guard let data = FileManager.default.contents(atPath: "\(home)/.claude/plugins/installed_plugins.json"),
              let list = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let plugins = list["plugins"] as? [String: Any],
              let installs = plugins["space-command@space-command"] as? [[String: Any]] else {
            return State(status: .notInstalled)
        }
        let versions = installs.compactMap { $0["version"] as? String }.map(VSCodeExtension.version)
        guard let newest = versions.max(by: { $0.lexicographicallyPrecedes($1) }) else { return State(status: .notInstalled) }
        let old = newest.lexicographicallyPrecedes(VSCodeExtension.version(offered))
        let installed = "Version " + newest.map(String.init).joined(separator: ".")
        return State(installed: true, upToDate: !old,
                     status: IntegrationStatus(kind: old ? .warn : .on, detail: old ? "\(installed); \(offered) is available" : installed))
    }
}

/// Space Command for VS Code (integrations/vscode/): where it's installed,
/// read from each editor's extensions folder and never written to.
enum VSCodeExtension {
    /// The version space-command.ca offers: keep in step with
    /// integrations/vscode/package.json.
    static let offered = [0, 11, 1]
    static let page = URL(string: "https://space-command.ca/help/vscode/")!
    static let folderPrefix = "space-command.space-command-"
    static let editors = [("VS Code", ".vscode/extensions"), ("Cursor", ".cursor/extensions"),
                          ("VSCodium", ".vscode-oss/extensions")]

    /// On, with "VS Code and Cursor" in the tooltip; Update available, with
    /// which need it; or Not installed. Nil in the sandboxed build, which
    /// can't read those folders.
    static func status() -> IntegrationStatus? {
        guard ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] == nil else { return nil }
        let home = getpwuid(getuid()).flatMap { $0.pointee.pw_dir.map { String(cString: $0) } } ?? NSHomeDirectory()
        var found: [(editor: String, version: [Int])] = []
        for (editor, folder) in editors {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: "\(home)/\(folder)")) ?? []
            let versions = names.filter { $0.hasPrefix(folderPrefix) }.map { version(String($0.dropFirst(folderPrefix.count))) }
            if let newest = versions.max(by: { $0.lexicographicallyPrecedes($1) }) { found.append((editor, newest)) }
        }
        guard !found.isEmpty else { return .notInstalled }
        func list(_ names: [String]) -> String {
            names.count < 3 ? names.joined(separator: " and ") : names.dropLast().joined(separator: ", ") + ", and " + names.last!
        }
        let old = found.filter { $0.version.lexicographicallyPrecedes(offered) }.map(\.editor)
        guard !old.isEmpty else { return IntegrationStatus(kind: .on, detail: list(found.map(\.editor))) }
        return IntegrationStatus(kind: .warn, detail: list(found.map(\.editor)) + "; " + list(old) + (old.count == 1 ? " needs" : " need") + " the update")
    }

    /// "0.2.0" or "0.2.0-darwin-arm64" as [0, 2, 0].
    static func version(_ text: String) -> [Int] {
        let numbers = text.prefix { $0.isNumber || $0 == "." }
        return numbers.split(separator: ".").compactMap { Int($0) }
    }
}

// MARK: Appearance

/// How the app looks: the theme, the menu bar and Dock (the icon, the #p0
/// dot, and Show in Dock, which the icon's Hidden depends on), then dates
/// (docs/design/settings.md, Settings regroup, B, and The review).
private struct AppearanceSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Appearance", group: "Theme", also: "light dark system theme"),
        SettingsEntry("Menu bar icon", group: "Menu bar and Dock", also: "monochrome colour color hidden"),
        SettingsEntry("Show a dot in the menu bar for #p0 tasks", group: "Menu bar and Dock", also: "p0 badge"),
        SettingsEntry("Show in Dock and app switcher", group: "Menu bar and Dock", also: "dock cmd-tab"),
        SettingsEntry("Format", group: "Dates", also: "date format relative dates ago yesterday"),
    ]
    @Bindable private var prefs = Preferences.shared

    /// Sep 4th, 2026: the date the design log uses for its examples.
    private static let example = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 9, day: 4))!

    /// A Format choice: a date format, relative within 30 days or never.
    private struct DateChoice: Hashable {
        var style: FriendlyDate.Style
        var relative: Bool
    }

    /// "Sep 4th, 2026 · relative within 30 days", or "Sep 4, 2026 (System)".
    static func label(_ style: FriendlyDate.Style, relative: Bool) -> String {
        let date = FriendlyDate(style: style, relativeWithin: nil).string(for: example)
        return (style == .system ? "\(date) (System)" : date)
            + (relative ? " · relative within \(Preferences.relativeSpan) days" : "")
    }

    var body: some View {
        Form {
            PaneCard(tab: .appearance)
            Section(settings: "Theme", explain: "Light, dark, or as your Mac is set.") {
                Picker("Appearance", selection: $prefs.appearance) {
                    ForEach(Preferences.Appearance.allCases, id: \.self) { Text($0.title) }
                }
            }
            Section(settings: "Menu bar and Dock", explain: "Where Space Command shows outside the panel.") {
                // Hidden only with another way to the panel (the Dock, ⌘-Tab or a hotkey).
                Picker(selection: $prefs.menuBarIcon) {
                    ForEach(Preferences.MenuBarIcon.allCases, id: \.self) { icon in
                        if icon != .hidden || prefs.hasOtherWayIn || prefs.menuBarIcon == .hidden {
                            Text(icon.title)
                        }
                    }
                } label: {
                    Text("Menu bar icon")
                    Text(prefs.iconCameBack
                         ? "It's back in the menu bar: Hidden needs Show in Dock and app switcher, or a keyboard shortcut."
                         : prefs.hasOtherWayIn
                         ? "Colour draws the ␣ in Sage. Hidden leaves the Dock, ⌘-Tab or your keyboard shortcut to bring the panel."
                         : "Colour draws the ␣ in Sage. Hidden is offered with Show in Dock and app switcher, or a keyboard shortcut.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Toggle(isOn: $prefs.menuBarDot) {
                    Text("Show a dot in the menu bar for #p0 tasks")
                    Text("Also badges the Dock icon.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                Toggle(isOn: $prefs.showInDock) {
                    Text("Show in Dock and app switcher")
                    Text("Off, Space Command lives in the menu bar only.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            Section(settings: "Dates", explain: "How dates read in lists and cards.") {
                // Each format with the relative span or without, in one
                // choice (question 146): a group per format.
                Picker("Format", selection: Binding(
                    get: { DateChoice(style: prefs.dateStyle, relative: prefs.relativeWithin != nil) },
                    set: { prefs.dateStyle = $0.style; prefs.relativeWithin = $0.relative ? Preferences.relativeSpan : nil })) {
                    ForEach(Array(FriendlyDate.Style.allCases.enumerated()), id: \.element) { index, style in
                        if index > 0 { Divider() }
                        ForEach([true, false], id: \.self) { relative in
                            Text(Self.label(style, relative: relative)).tag(DateChoice(style: style, relative: relative))
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .fillsPane()
    }
}

// MARK: Tasks

/// Where new tasks go.
private struct TasksSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Squash done tasks", group: "Today", also: "items clear finished done ticked tasks roll off rolled off automatic auto delay clean up"),
        SettingsEntry("Snooze for", group: "Snooze", also: "snooze snoozed later date default length tomorrow week month s key"),
        SettingsEntry("Add new tasks to", group: "New tasks", also: "todo file plus"),
        SettingsEntry("Well-known files", group: "Task files", also: "plan bugs todo testing"),
        SettingsEntry("Your formats", group: "Task files", also: "custom glob pattern format"),
    ]
    let library: Library
    let folderInView: () -> RootID?
    let openAt: (URL, Int) -> Void
    @Bindable private var prefs = Preferences.shared

    var body: some View {
        Form {
            PaneCard(tab: .tasks)
            // Draft in progress and Latest copy went to General › Projects,
            // beside Quiet (question 145).
            Section(settings: "Today", explain: "What happens to tasks once they're done.") {
                Picker(selection: $prefs.clearFinished) {
                    ForEach(ClearFinished.allCases, id: \.self) { Text($0.title) }
                } label: {
                    Text("Squash done tasks")
                    Text("Search still finds them.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            Section(settings: "Snooze", explain: "How long S puts a task off.") {
                Picker(selection: $prefs.snoozeFor) {
                    ForEach(SnoozeLength.allCases, id: \.self) { Text($0.title) }
                } label: {
                    Text("Snooze for")
                    Text("It comes back that morning. The Snooze menu offers every length.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            Section(settings: "New tasks", explain: "Where a task you add from the panel is written.") {
                LabeledContent {
                    TextField("Add new tasks to", text: $prefs.newTasksFile, prompt: Text(Preferences.defaultNewTasksFile))
                        .labelsHidden()
                        .font(SettingsType.mono)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 180)
                } label: {
                    Text("Add new tasks to")
                    Text("In each project's top folder. You're asked before one is made.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            TaskFilesSections(library: library, folderInView: folderInView, openAt: openAt)
        }
        .formStyle(.grouped)
        .fillsPane()
    }
}

/// Settings › Tasks › Task files: switches for the well-known files, and
/// the chosen folder's own formats from its `.spacecommand.toml`, edited
/// there as Folders edits ignores (docs/design/settings.md, Task files).
private struct TaskFilesSections: View {
    let library: Library
    let folderInView: () -> RootID?
    let openAt: (URL, Int) -> Void
    @Bindable private var prefs = Preferences.shared
    @State private var folder: RootID?
    /// Each granted folder's file paths, for the + sheet's matches.
    @State private var paths: [RootID: [String]] = [:]
    @State private var entries: [RootConfig.TaskEntry] = []
    @State private var hasConfig = false
    @State private var selection: Int?
    @State private var adding = false
    @State private var refusal: String?

    private var root: Library.Root? { library.roots.first { $0.id == folder } ?? library.roots.first }

    var body: some View {
        Section {
            Group {
                ForEach(WellKnownFile.allCases, id: \.self) { file in
                    Toggle(isOn: Binding(get: { !prefs.wellKnownOff.contains(file) },
                                         set: { on in if on { prefs.wellKnownOff.remove(file) } else { prefs.wellKnownOff.insert(file) } })) {
                        Text(file.names[0]).font(SettingsType.mono)
                        Text(wellKnownNote(file)).font(SettingsType.note).foregroundStyle(.secondary)
                    }
                    .accessibilityLabel("Read \(file.names[0]) as \(file.shape)")
                }
            }
            .modifier(SurfaceRows())
        } header: {
            GroupHeading(title: "Well-known files", explain: "Read by name in any folder, ignoring case.")
        }
        Section {
            Group {
                if entries.isEmpty {
                    Text(hasConfig ? "No formats of its own." : "No .spacecommand.toml yet. + adds one.")
                        .foregroundStyle(.secondary)
                } else {
                    CappedList(maxHeight: 220) {
                        ForEach(entries.indices, id: \.self) { index in
                            formatRow(entries[index], selected: selection == index)
                                .contentShape(Rectangle())
                                .onTapGesture { selection = index }
                        }
                    }
                }
            }
            .modifier(SurfaceRows())
        } header: { Group {
            VStack(alignment: .leading, spacing: SettingsType.scaled(3)) {
            HStack {
                Text("Your formats")
                Spacer()
                if library.roots.count > 1 {
                    Picker("Folder", selection: Binding(get: { root?.id }, set: { folder = $0; selection = nil })) {
                        ForEach(library.roots) { Text(abbreviated($0.info.url)).tag(RootID?.some($0.id)) }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 260)
                } else if let root {
                    Text(abbreviated(root.info.url)).font(SettingsType.mono).fontWeight(.regular)
                        .lineLimit(1).truncationMode(.middle)
                }
            }
            GroupExplanation("Tried before the well-known files, in this order.")
            }
        }.font(SettingsType.header)
        } footer: { Group {
            VStack(alignment: .leading, spacing: 8) {
                PlusMinus(add: { adding = true }, remove: remove, canRemove: selection != nil)
                if let refusal { Text(refusal).foregroundStyle(Palette.terracotta) }
            }
        }.font(SettingsType.note)
        }
        .sheet(isPresented: $adding) {
            if let root {
                AddFormatSheet(root: root, paths: paths[root.id] ?? [], creates: !hasConfig) { glob, shape, kind in
                    adding = false
                    change(.add(glob: glob, shape: shape, kind: kind))
                } cancel: { adding = false }
            }
        }
        .task(id: "\(library.reads) \(root?.id ?? "")") { await load() }
        .onAppear {
            if folder == nil { folder = folderInView() }
        }
    }

    /// "Plan: phases and their items · also …", or how it reads off. No
    /// file counts (question 174).
    private func wellKnownNote(_ file: WellKnownFile) -> String {
        guard !prefs.wellKnownOff.contains(file) else { return "Read as a plain note." }
        let also = file.names.count > 1 ? " · also " + file.names.dropFirst().joined(separator: ", ") : ""
        return "\(file.shape)\(also)"
    }

    @ViewBuilder private func formatRow(_ entry: RootConfig.TaskEntry, selected: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.glob ?? "(no glob)").font(SettingsType.mono)
                if let problem = entry.problem {
                    Text("\(problem.prefix(1).uppercased() + problem.dropFirst()) · line \(entry.problemLine + 1)")
                        .font(SettingsType.note)
                        .foregroundStyle(Palette.terracotta)
                } else {
                    Text(note(entry)).font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if entry.needsShape {
                Menu("Read as…") {
                    ForEach(Self.shapes, id: \.shape) { choice in
                        Button(choice.title) { change(.readAs(choice.shape, entry)) }
                    }
                }
                .fixedSize()
            } else if entry.pattern != nil || entry.problem != nil {
                Button("Edit in File…") { openEntry(entry) }
                    .help("Open this entry in the folder's settings file")
            }
        }
        .selectableRow(selected)
    }

    /// "Checkbox list · Tasks", or "Custom pattern".
    private func note(_ entry: RootConfig.TaskEntry) -> String {
        guard let format = entry.format else { return "" }
        switch format.reader {
        case .pattern: return "Custom pattern"
        case .shape(let shape):
            let title = Self.shapes.first { $0.shape == shape }?.title ?? shape.rawValue
            return "\(title) · \(Self.kinds.first { $0.kind == format.kind }?.title ?? "Tasks")"
        }
    }

    static let shapes: [(shape: TaskShape, title: String)] =
        [(.checkboxList, "Checkbox list"), (.headerReport, "Header report"), (.taggedLines, "Tagged lines"), (.plan, "Plan")]
    static let kinds: [(kind: ItemKind, title: String)] =
        [(.todo, "Tasks"), (.idea, "Ideas"), (.principle, "Principles"), (.bug, "Bugs")]


    private func load() async {
        var found: [RootID: [String]] = [:]
        for root in library.roots { found[root.id] = await library.paths(in: root.id) }
        paths = found
        guard let root else { return entries = [] }
        let text = try? String(contentsOf: Library.configURL(of: root.info.url), encoding: .utf8)
        hasConfig = text != nil
        entries = text.map { RootConfig(toml: $0).taskEntries } ?? []
        if let selected = selection, !entries.indices.contains(selected) { selection = nil }
    }

    private func openEntry(_ entry: RootConfig.TaskEntry) {
        guard let root else { return }
        openAt(Library.configURL(of: root.info.url), entry.problemLine + 1)
    }

    private func remove() {
        guard let selection, entries.indices.contains(selection) else { return }
        change(.remove(entries[selection]))
        self.selection = nil
    }

    private func change(_ edit: Library.FormatEdit) {
        guard let root else { return }
        Task {
            let refused = await library.editFormats(root, edit)
            refusal = refused.flatMap { RefusalText($0, rootName: { _ in root.info.name })?.message }
        }
    }
}

/// + under Your formats: the files a format takes, how they're read, and
/// what their items are, with what it matches as you type.
private struct AddFormatSheet: View {
    let root: Library.Root
    let paths: [String]
    let creates: Bool
    let add: (String, TaskShape, ItemKind) -> Void
    let cancel: () -> Void
    @State private var glob: String
    @State private var shape = TaskShape.checkboxList
    @State private var kind = ItemKind.todo

    init(root: Library.Root, paths: [String], creates: Bool, glob: String = "",
         add: @escaping (String, TaskShape, ItemKind) -> Void, cancel: @escaping () -> Void) {
        self.root = root
        self.paths = paths
        self.creates = creates
        self.add = add
        self.cancel = cancel
        _glob = State(initialValue: glob)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // The folder on one line, as Folders shows it.
            HStack(spacing: 4) {
                Text("Add a task format to").fixedSize()
                Text(abbreviated(root.info.url)).font(SettingsType.note).lineLimit(1).truncationMode(.middle)
            }
            .font(SettingsType.header)
            Form {
                LabeledContent("Files") {
                    TextField("Files", text: $glob, prompt: Text("notes/*.txt"))
                        .labelsHidden()
                        .font(SettingsType.mono)
                }
                Text(matchNote).font(SettingsType.note).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Picker("Read as", selection: $shape) {
                    ForEach(TaskFilesSections.shapes, id: \.shape) { Text($0.title).tag($0.shape) }
                }
                Picker("Items are", selection: $kind) {
                    ForEach(TaskFilesSections.kinds, id: \.kind) { Text($0.title).tag($0.kind) }
                }
            }
            .formStyle(.columns)
            if creates {
                HStack(spacing: 4) {
                    Text("Creates").fixedSize()
                    Text(abbreviated(root.info.url) + "/.spacecommand.toml.").font(SettingsType.note).lineLimit(1).truncationMode(.middle)
                }
                .font(SettingsType.note)
                .foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: cancel).keyboardShortcut(.cancelAction)
                    .help("Don't add the format (Esc)")
                Button("Add Format") { add(glob.trimmingCharacters(in: .whitespaces), shape, kind) }
                    .help("Add this format (Return)")
                    .keyboardShortcut(.defaultAction)
                    .disabled(glob.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 440)
        .presentationBackground(Palette.base)
    }

    /// "Matches a.txt, b.txt, c.txt, …": the names, no count (question 174).
    private var matchNote: String {
        let pattern = glob.trimmingCharacters(in: .whitespaces)
        guard !pattern.isEmpty else { return "A pattern like notes/*.txt or todo.txt. One with no / matches that name in any folder." }
        let found = paths.filter(Glob(pattern).matches)
        guard !found.isEmpty else { return "Matches no files yet" }
        return "Matches " + found.prefix(3).joined(separator: ", ") + (found.count > 3 ? ", …" : "")
    }
}

// MARK: Folders

/// Which folders are watched, as a list like Sites' (docs/design/
/// settings.md › Watched folders open their own pages, as sites do,
/// questions 125–126): a row per folder opening its own page, with its
/// projects and ignores, and Stop Watching… at its foot. The followed links
/// not yet followed are offered under their folder's row.
private struct FoldersSettings: View {
    /// What search finds here: keep it in step with the form below. With
    /// one folder, Projects, Ignored paths and Folder name open its page.
    static let soleFolder = "soleFolder"
    static let search: [SettingsEntry] = [
        SettingsEntry("Watched folders", also: "add remove grant stop watching"),
        SettingsEntry("Projects", group: "Watched folders", also: "ignore leave out review archive rename name submodule", unfolds: soleFolder),
        SettingsEntry("Ignored paths", group: "Watched folders", also: "ignored in ignore ignores skip exclude pattern submodule", unfolds: soleFolder),
        SettingsEntry("Folder name", group: "Watched folders", also: "rename name folder", unfolds: soleFolder),
        SettingsEntry("Follow a symlinked folder", group: "Watched folders", also: "symlink link follow"),
        SettingsEntry("Stop Watching", group: "Watched folders", also: "remove unwatch forget folder", unfolds: soleFolder),
    ]
    let library: Library
    let nav: SettingsNav
    @Bindable private var prefs = Preferences.shared
    @State private var linkProblem: String?
    /// The folder Stop Watching… asks about.
    @State private var stopping: Library.Root?

    var body: some View {
        Group {
            if let id = nav.folder, let root = library.roots.first(where: { $0.id == id }) {
                page(root)
            } else {
                list
            }
        }
        .confirmationDialog(stopping.map(stopTitle) ?? "", isPresented: Binding(get: { stopping != nil }, set: { if !$0 { stopping = nil } }),
                            presenting: stopping) { root in
            Button(followedLink(root) == nil ? "Stop Watching" : "Stop Following") { stopWatching(root) }
            Button("Cancel", role: .cancel) {}
        } message: { root in
            if let (holder, _) = followedLink(root) {
                Text("Its link in \(abbreviated(holder.info.url)) is no longer followed. Nothing in either folder changes.")
            } else {
                Text("Space Command forgets this folder and its projects. Nothing in the folder changes.")
            }
        }
        // Search's match for Projects, Ignored paths or Folder name: with one folder, its page.
        .onChange(of: nav.unfold, initial: true) { _, key in
            guard key == Self.soleFolder else { return }
            nav.unfold = nil
            if nav.folder == nil, library.roots.count == 1 {
                nav.swap(to: .init(pane: .folders, folder: library.roots[0].id))
            }
        }
        // A folder no longer watched: back to the list.
        .onChange(of: library.roots.map(\.id)) { _, ids in
            if let id = nav.folder, !ids.contains(id) { nav.leavePage() }
        }
    }

    private var list: some View {
        Form {
            PaneCard(tab: .folders)
            Section {
                Group {
                    if library.nothingGranted {
                        Text("No folders yet. Click + or drop a folder here.")
                            .foregroundStyle(.secondary)
                    }
                    if library.waiting, library.roots.isEmpty {
                        Text(LaunchWait.reading(library.granted))
                            .foregroundStyle(.secondary)
                    }
                    if !library.roots.isEmpty || !library.adding.isEmpty {
                        CappedList(maxHeight: SettingsType.scaled(320)) {
                            ForEach(library.roots) { root in
                                FolderRow(root: root, name: library.name(of: root)) { nav.open(.folders, folder: root.id) }
                                    .contextMenu {
                                        if root.info.hasConfig {
                                            Button("Open .spacecommand.toml") { NSWorkspace.shared.open(Library.configURL(of: root.info.url)) }
                                        }
                                        Button("Stop Watching…") { stopping = root }
                                    }
                                // A link not followed yet, offered under the folder
                                // that holds it, as a submodule is offered an ignore.
                                ForEach(root.info.links.filter(\.isOffered), id: \.path) { link in
                                    LinkOffer(link: link, root: root) { follow(link, in: root) }
                                }
                            }
                            ForEach(library.adding, id: \.self) { url in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(url.lastPathComponent)
                                        Text(abbreviated(url)).font(SettingsType.captionMono).foregroundStyle(.secondary)
                                        Text("Scanning…").font(SettingsType.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    ProgressView().controlSize(.small)
                                }
                            }
                        }
                    }
                }
                .modifier(SurfaceRows())
            } header: {
                GroupHeading(title: "Watched folders", explain: "Space Command reads these, and every folder inside them.")
            } footer: { Group {
                VStack(alignment: .leading, spacing: 8) {
                    Button(action: chooseFolders) { Image(systemName: "plus").frame(width: 16, height: 16) }
                        .help("Add a folder")
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    if let problem = linkProblem ?? library.problem {
                        Text(problem).foregroundStyle(.red)
                    }
                }
            }.font(SettingsType.note)
            }
        }
        .formStyle(.grouped)
        .fillsPane()
        .dropDestination(for: URL.self) { urls, _ in
            let folders = urls.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            library.add(folders)
            return !folders.isEmpty
        }
    }

    /// A folder's own page: a card with its name, path and status, its
    /// projects, its ignored paths, then Stop Watching….
    private func page(_ root: Library.Root) -> some View {
        Form {
            FolderCard(root: root, library: library)
            ProjectsSection(root: root, library: library)
                .id("projects-\(root.id)")
            IgnoresSection(root: root, library: library)
                .id(root.id)
            Section {
                Group {
                    LabeledContent {
                        Button(followedLink(root) == nil ? "Stop Watching…" : "Stop Following…") { stopping = root }
                    } label: {
                        Text(followedLink(root) == nil ? "Stop watching this folder" : "Stop following this link")
                        Text("Nothing in the folder changes.").font(SettingsType.note).foregroundStyle(.secondary)
                    }
                }
                .modifier(SurfaceRows())
            }
        }
        .formStyle(.grouped)
        .fillsPane()
        .id(root.id)
    }

    private func stopTitle(_ root: Library.Root) -> String {
        "\(followedLink(root) == nil ? "Stop watching" : "Stop following") \(abbreviated(root.info.url))?"
    }

    /// The folder holding the link this one is watched through, if it was followed.
    private func followedLink(_ root: Library.Root) -> (Library.Root, FolderLink)? {
        library.roots.lazy.compactMap { holder in
            holder.info.links.first { $0.state == .followed(root.id) }.map { (holder, $0) }
        }.first
    }

    private func chooseFolders() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL.homeDirectory
        panel.prompt = "Add"
        panel.message = "Choose folders for Space Command to watch."
        let name = NSTextField(string: "")
        name.placeholderString = "The folder's name"
        name.widthAnchor.constraint(equalToConstant: 220).isActive = true
        let row = NSStackView(views: [NSTextField(labelWithString: "Project name:"), name])
        row.edgeInsets = NSEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)
        row.toolTip = "Adding one folder that is a project: the name it shows under. The folder keeps its own."
        panel.accessoryView = row
        panel.isAccessoryViewDisclosed = true
        // One focus rule: the app is active before a picker opens.
        NSApp.activate()
        if panel.runModal() == .OK { library.add(panel.urls, name: name.stringValue) }
    }

    /// A followed folder unfollows its link, so the folder holding it stops
    /// noting it; any other stops being watched. Then back to the list.
    private func stopWatching(_ root: Library.Root) {
        if let (holder, link) = followedLink(root) {
            Task { linkProblem = await library.unfollow(link, in: holder) }
        } else {
            library.remove(root.id)
        }
        prefs.folderNames[root.id] = nil
        stopping = nil
        if nav.folder == root.id { nav.leavePage() }
    }

    private func follow(_ link: FolderLink, in root: Library.Root) {
        Task { linkProblem = await library.follow(link, in: root) }
    }
}

extension FolderLink {
    /// Not watched yet: offered with Follow.
    var isOffered: Bool { state == .notFollowed || state == .followedNotGranted }
}

/// A symlinked folder that isn't watched, in Sage under its folder.
private struct LinkOffer: View {
    let link: FolderLink
    let root: Library.Root
    let follow: () -> Void

    var body: some View {
        HStack(spacing: SettingsType.scaled(8)) {
            FolderGlyph(link: true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(link.path)/ → \(abbreviated(link.target))")
                    .font(SettingsType.mono)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text("A symlink in \(abbreviated(root.info.url)), not watched")
                    .font(SettingsType.note)
                    .opacity(0.85)
            }
            Spacer()
            Button("Follow", action: follow)
        }
        .foregroundStyle(Palette.sage)
        .padding(.leading, SettingsType.scaled(24))
        .help("Links aren't followed on their own. Follow watches where this one points as a folder of its own.")
    }
}

/// A folder's glyph in Settings' lists: a folder, or a folder with a link
/// arrow for a symlinked one.
private struct FolderGlyph: View {
    var link = false

    var body: some View {
        Image(systemName: "folder")
            .font(.system(size: SettingsType.scaled(15)))
            .overlay(alignment: .bottomTrailing) {
                if link {
                    Image(systemName: "arrow.turn.down.right")
                        .font(.system(size: SettingsType.scaled(8), weight: .bold))
                        .offset(x: SettingsType.scaled(2), y: SettingsType.scaled(1))
                }
            }
            .frame(width: SettingsType.scaled(20))
            .accessibilityLabel(link ? "Symlinked folder" : "Folder")
    }
}

/// The selected folder's projects, to review (question 71). Projects
/// directly in it list one by one; a subfolder holding two or more (an
/// `archive/`) is one row, folded, with its own Ignore All (docs/design/
/// settings.md, Settings sidebar). Ignore writes the folder to the
/// folder's ignored paths, as + under Ignored paths does, with ⌘Z. A
/// submodule says so on its row, and is offered nowhere else. The folder
/// itself, when it's a project, has no row: the card above names it and
/// renames it (question 180), and removing the folder ignores it.
private struct ProjectsSection: View {
    let root: Library.Root
    let library: Library
    @State private var refusal: String?
    @State private var open: Set<String> = []
    /// The project whose row is its rename's field, and what's typed there.
    @State private var renaming: RootPath?
    @State private var draft = ""
    @FocusState private var typing: Bool
    #if DEBUG
    /// `--unfold` opens every group, for `--snapshot`.
    private let unfold = CommandLine.arguments.contains("--unfold")
    #else
    private let unfold = false
    #endif

    enum Row: Identifiable {
        case project(ProjectInfo)
        case group(String, [ProjectInfo])

        var id: String {
            switch self {
            case .project(let project): "p:" + project.ref.path
            case .group(let path, _): "g:" + path
            }
        }

        var path: String {
            switch self {
            case .project(let project): project.ref.path
            case .group(let path, _): path
            }
        }
    }

    /// Projects one by one, with each subfolder that holds two or more (and
    /// isn't a project itself) as one row, in path order.
    static func rows(_ projects: [ProjectInfo]) -> [Row] {
        func parent(_ path: String) -> String { path.split(separator: "/").dropLast().joined(separator: "/") }
        let paths = Set(projects.map(\.ref.path))
        let groups = Dictionary(grouping: projects.filter { !$0.ref.path.isEmpty }) { parent($0.ref.path) }
            .filter { !$0.key.isEmpty && $0.value.count >= 2 && !paths.contains($0.key) }
        let grouped = Set(groups.values.joined().map(\.ref.path))
        let rows = projects.filter { !grouped.contains($0.ref.path) }.map(Row.project)
            + groups.map { Row.group($0.key, $0.value) }
        return rows.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    var body: some View {
        // A project being left out goes at once, before the index has it.
        let edit = library.ignoreEdits[root.id]
        let leaving = edit?.adding.map(IgnoreRules.folder(ofEntry:)) ?? []
        let projects = (library.full?.projects ?? [])
            // The folder's own project is the card, not a row (question 180).
            .filter { $0.ref.root == root.id && !$0.ref.path.isEmpty }
            .filter { project in !leaving.contains { project.ref.path == $0 || project.ref.path.hasPrefix($0 + "/") } }
            .sorted { $0.ref.path.localizedStandardCompare($1.ref.path) == .orderedAscending }
        Section {
            Group {
                #if DEBUG
                let _ = openRenameFixture(projects)
                #endif
                if projects.isEmpty {
                    Text("No projects inside this folder.")
                        .foregroundStyle(.secondary)
                } else {
                    CappedList(maxHeight: SettingsType.scaled(300)) {
                        ForEach(Self.rows(projects)) { row in
                            switch row {
                            case .project(let project):
                                projectRow(project)
                            case .group(let path, let members):
                                groupRow(path, members)
                                if open.contains(path) || unfold {
                                    ForEach(members, id: \.ref) { projectRow($0, under: path) }
                                }
                            }
                        }
                    }
                }
            }
            .modifier(SurfaceRows())
        } header: {
            VStack(alignment: .leading, spacing: SettingsType.scaled(3)) {
                HStack {
                    Text("Projects")
                    Spacer()
                    if edit != nil { Updating() }
                }
                GroupExplanation("Projects Space Command found inside this folder.")
            }
            .font(SettingsType.header)
        } footer: {
            if let refusal {
                Text(refusal).foregroundStyle(.red).font(SettingsType.note).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func projectRow(_ project: ProjectInfo, under group: String? = nil) -> some View {
        if renaming == project.ref {
            renameRow(project, under: group)
        } else {
            plainRow(project, under: group)
        }
    }

    #if DEBUG
    /// `--rename-project <name>`: that row starts as its field, for `--snapshot`.
    private func openRenameFixture(_ projects: [ProjectInfo]) {
        guard renaming == nil, let project = projects.first(where: { ProjectRename.startsOpen($0.project) }) else { return }
        DispatchQueue.main.async {
            guard renaming == nil else { return }
            draft = ProjectRename.fixture ?? project.project.name
            renaming = project.ref
        }
    }
    #endif

    /// Rename… in Settings: the row becomes the field, with the system's
    /// controls and the same note as the panel's card.
    private func renameRow(_ project: ProjectInfo, under group: String?) -> some View {
        let path = project.ref.path
        let check = ProjectRename.check(draft, for: project, in: library.full)
        let rename = {
            guard check.canRename else { return }
            library.renameProject(project.ref, to: draft)
            renaming = nil
        }
        return VStack(alignment: .leading, spacing: SettingsType.scaled(6)) {
            HStack(spacing: SettingsType.scaled(8)) {
                ProjectKind(project: project.project)
                Text(path.isEmpty ? "This folder" : (group.map { String(path.dropFirst($0.count + 1)) } ?? path) + "/")
                    .font(path.isEmpty ? SettingsType.body : SettingsType.mono)
                    .foregroundStyle(path.isEmpty ? .secondary : .primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                TextField("New name", text: $draft, prompt: Text(project.project.folderName))
                    .textFieldStyle(.roundedBorder)
                    .labelsHidden()
                    .focused($typing)
                    .onSubmit(rename)
                    .onExitCommand { renaming = nil }
                    .onAppear { typing = true }
            }
            if !check.note.isEmpty {
                Text(check.note)
                    .font(SettingsType.note)
                    .foregroundStyle(check.warns ? Palette.amber : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: SettingsType.scaled(8)) {
                Spacer()
                if project.project.isRenamed {
                    Button("Use Folder Name") {
                        library.renameProject(project.ref, to: nil)
                        renaming = nil
                    }
                }
                Button("Cancel") { renaming = nil }
                Button("Rename", action: rename)
                    .buttonStyle(.borderedProminent)
                    .disabled(!check.canRename)
            }
        }
        .padding(.leading, group == nil ? 0 : SettingsType.scaled(30))
        .padding(.vertical, 1)
    }

    @ViewBuilder private func plainRow(_ project: ProjectInfo, under group: String? = nil) -> some View {
        let path = project.ref.path
        HStack(spacing: SettingsType.scaled(8)) {
            ProjectKind(project: project.project)
            Text(path.isEmpty ? "This folder" : (group.map { String(path.dropFirst($0.count + 1)) } ?? path) + "/")
                .font(path.isEmpty ? SettingsType.body : SettingsType.mono)
                .foregroundStyle(path.isEmpty ? .secondary : .primary)
                .lineLimit(1)
                .truncationMode(.middle)
            if root.info.submodules.contains(path) {
                Text("submodule")
                    .font(SettingsType.caption)
                    .foregroundStyle(Palette.sage)
                    .help("A submodule, from .gitmodules")
            }
            // The folder's own row needn't: its name heads the page.
            if project.project.isRenamed, !path.isEmpty {
                Text("shows as \(project.project.name)")
                    .font(SettingsType.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer()
            RowIcon(symbol: "pencil", label: "Rename…", help: "Show this project under another name; its folder and files stay as they are") {
                draft = project.project.name
                renaming = project.ref
            }
            if !path.isEmpty {
                RowIcon(symbol: "eye.slash", label: "Ignore", tooltip: "Ignore this folder") { ignore(path) }
            }
        }
        .padding(.leading, group == nil ? 0 : SettingsType.scaled(30))
        .overlay(alignment: .leading) {
            if group != nil {
                // The guide line from the folder row above.
                Rectangle().fill(Palette.edge).frame(width: 1).padding(.leading, SettingsType.scaled(10))
            }
        }
        .padding(.vertical, 1)
    }

    /// A folder of projects: the whole row opens and closes it; the folder
    /// glyph says it opens (no triangle, so the glyphs stay in line).
    private func groupRow(_ path: String, _ members: [ProjectInfo]) -> some View {
        let isOpen = open.contains(path) || unfold
        func toggle() {
            withAnimation(Preferences.shared.reducesMotion ? nil : .easeOut(duration: 0.15)) {
                if isOpen { open.remove(path) } else { open.insert(path) }
            }
        }
        return HStack(spacing: SettingsType.scaled(8)) {
            Image(systemName: "folder.fill")
                .font(.system(size: SettingsType.scaled(14)))
                .frame(width: SettingsType.scaled(20))
                .foregroundStyle(Palette.sage)
                .accessibilityHidden(true)
            Text(path + "/")
                .font(SettingsType.mono.weight(.semibold))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            Button("Ignore All") { ignore(path) }
        }
        .padding(.vertical, 1)
        .contentShape(.rect)
        .onTapGesture(perform: toggle)
        .help(isOpen ? "Hide its projects" : "Show its projects")
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(path)/, \(isOpen ? "open" : "closed")")
        .accessibilityAction(named: isOpen ? "Hide projects" : "Show projects", toggle)
    }

    private func ignore(_ path: String) {
        Task {
            let refused = await library.editIgnores(root, adding: [IgnoreRules.entry(forFolder: path)])
            refusal = refused.flatMap { RefusalText($0, rootName: { _ in root.info.name })?.message }
        }
    }
}

/// What a project is: a repo, an Obsidian vault, a Hugo site, another site, or a folder
/// marked as a project.
private struct ProjectKind: View {
    let project: Project

    /// Its glyph and the words for it, for its tooltip and a folder's card.
    static func kind(_ project: Project) -> (symbol: String, label: String) {
        project.signals.contains(.vault) ? ("shippingbox", "Obsidian vault")
            : project.signals.contains(.hugo) ? ("globe", "Hugo site")
            : project.signals.contains(.site) ? ("globe", "Site inside a project")
            : project.signals.contains(.git) ? ("arrow.triangle.branch", "Git repo")
            : ("folder", "Folder you made a project")
    }

    var body: some View {
        let (symbol, label) = Self.kind(project)
        Image(systemName: symbol)
            .font(.system(size: SettingsType.scaled(13)))
            .frame(width: SettingsType.scaled(20), height: SettingsType.scaled(20))
            .foregroundStyle(.secondary)
            // The whole glyph's square shows the tooltip, not only its strokes.
            .contentShape(.rect)
            .help(label)
            .accessibilityElement()
            .accessibilityLabel(label)
    }
}

/// A button drawn as an outline, for a row's less prominent action.
/// A project row's small action: an icon alone, its name on hover and to
/// VoiceOver, so the folder's name gets the room.
private struct RowIcon: View {
    let symbol: String
    let label: String
    var help: String = ""
    /// The whole tooltip, in place of "label: help".
    var tooltip: String?
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: SettingsType.scaled(13)))
                .foregroundStyle(hovering ? .primary : .secondary)
                .frame(width: SettingsType.scaled(24), height: SettingsType.scaled(24))
                .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: SettingsType.scaled(5)))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(tooltip ?? "\(label): \(help)")
        .accessibilityLabel(label)
    }
}

private struct QuietButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .padding(.horizontal, SettingsType.scaled(10))
                .padding(.vertical, SettingsType.scaled(3))
                .overlay(RoundedRectangle(cornerRadius: SettingsType.scaled(6)).strokeBorder(Palette.edge))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
    }
}

/// "Updating…" by a section's header, while an edit waits for the index.
private struct Updating: View {
    var body: some View {
        HStack(spacing: 6) {
            ProgressView().controlSize(.mini)
            Text("Updating…")
        }
        .font(SettingsType.note)
        .fontWeight(.regular)
        .foregroundStyle(.secondary)
    }
}

// MARK: Sites

/// Settings › Sites (Hugo Sites until plain Markdown blogs, question 156):
/// whether a Hugo site inside a project becomes a
/// project of its own, the folders whose sites never do, and the Preview
/// command. It's to take post defaults too
/// (docs/design/settings.md, A Hugo Sites tab).
private struct HugoSitesSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Show posts for sites", group: "Posts", also: "blog posts hugo jekyll hexo eleventy astro"),
        SettingsEntry("When Preview starts", group: "Preview",
                      also: "preview hugo server browser open page site background in front don't open it"),
        SettingsEntry("Treat sites inside a project as projects", group: "Sites inside projects", also: "microsite docs hugo jekyll hexo eleventy astro blog"),
        SettingsEntry("Never treat as sites", group: "Sites inside projects", also: "never treat these as sites not sites fixtures exampleSite hugo",
                      unfolds: NotSitesFold.key),
        SettingsEntry("New posts", group: "Site settings", also: "folders single files bundles section layout"),
        SettingsEntry("Recent", group: "Site settings", also: "all sites published count"),
        SettingsEntry("Draft note", group: "Site settings", also: "working_on front matter field"),
        SettingsEntry("Images", group: "Site settings", also: "save to post image folder static bundle screenshots"),
        SettingsEntry("Preview", group: "Site settings", also: "hugo server command config preview.toml"),
        SettingsEntry("System", group: "Site settings", also: "hugo markdown blog plain"),
        SettingsEntry("Stop Treating as Blog", group: "Site settings", also: "markdown blog folder"),
    ]
    /// Read in the body, so the groups follow the index.
    let sites: () -> [HugoSite]
    let nav: SettingsNav
    let library: Library
    @Bindable private var prefs = Preferences.shared

    var body: some View {
        let all = sites()
        if let ref = nav.site, let site = all.first(where: { $0.ref == ref }) {
            // A site's own page, its name in the title row.
            Form {
                SiteSection(site: site, library: library)
            }
            .formStyle(.grouped)
            .fillsPane()
            .id(ref)
        } else {
            list(all)
        }
    }

    /// As the mock's Proposed pane (mocks/settings-system-style.html): Posts,
    /// Preview, Sites inside projects (with Never folded under it, 122) and
    /// Site settings, each with its line.
    private func list(_ all: [HugoSite]) -> some View {
        Form {
            PaneCard(tab: .hugoSites)
            Section(settings: "Posts", explain: "Which sites list their posts on the Posts tab.") {
                Toggle(isOn: $prefs.postsForSites) {
                    Text("Show posts for sites")
                    Text("Off, show each site from the Posts tab.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            Section(settings: "Preview", explain: "Seeing a post as it will look, served by the site's own tools.") {
                Picker(selection: $prefs.previewOpening) {
                    ForEach(Preferences.PreviewOpening.allCases, id: \.self) { Text($0.title) }
                } label: {
                    Text("When Preview starts")
                    Text("Preview on a post always opens its page in front.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
            Section(settings: "Sites inside projects",
                    explain: "A docs/ site or blog inside a project, as a project of its own.") {
                Toggle("Treat sites inside a project as projects", isOn: $prefs.micrositesAreProjects)
                if prefs.micrositesAreProjects {
                    NotSitesFold(nav: nav)
                }
            }
            // One row per site, opening its own page (question 89).
            if !all.isEmpty {
                Section(settings: "Site settings", explain: "Each site's new posts, images, draft note, and Preview command.") {
                    ForEach(all, id: \.ref) { site in
                        SiteRow(site: site) { nav.open(.hugoSites, site: site.ref) }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .fillsPane()
    }
}

/// A site in Sites' list: its name, its kind and what it sets for itself,
/// and a ›. The whole row opens its page.
private struct SiteRow: View {
    let site: HugoSite
    let open: () -> Void
    @Bindable private var prefs = Preferences.shared

    var body: some View {
        Button(action: open) {
            HStack(spacing: SettingsType.scaled(8)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(site.name)
                    Text(summary).font(SettingsType.note).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(SettingsType.note.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Open \(site.name)'s settings")
    }

    /// The site's kind, "Hugo"; what it sets shows on its page (item 50).
    private var summary: String { site.system == .markdown ? "Markdown blog" : site.system.title }
}

/// One site's page: a card naming it, its kind and folder, then New posts
/// (how they're laid out, where their images go, the draft note's field)
/// and Preview (its command), each with its line (question 121), then how
/// many recent posts All sites shows, and Stop Treating as Blog. Kept
/// app-side, per site, as before.
private struct SiteSection: View {
    let site: HugoSite
    @Bindable private var prefs = Preferences.shared

    let library: Library?

    private var kind: String { site.system == .markdown ? "Markdown blog" : site.system.title }

    /// "Hugo · ~/projects/sites/w42".
    private var detail: String {
        guard let folder = library?.folder(of: site.ref), !folder.isEmpty else { return kind }
        return "\(kind) · \(abbreviated(URL(fileURLWithPath: folder)))"
    }

    var body: some View {
        // Each names its system (question 156).
        PaneCard(tab: .hugoSites, title: site.name, detail: detail)
        Section(settings: "New posts", explain: "Where a new post goes, and how it's made.") {
            if site.system == .hugo {
                let layout = PostsController.layout(of: site)
                LabeledContent {
                    NewPostLayoutPicker(site: site)
                } label: {
                    Text("New posts")
                    Text(HugoNewPost.summary(PostsController.sections(of: site), layout: layout)).font(SettingsType.note).foregroundStyle(.secondary)
                }
            } else if site.system.staticKind != nil || site.system == .astro {
                LabeledContent("New posts") {
                    // The drafts folder (Astro's, the collection's), inside the site.
                    Text((site.draftsFolder ?? "_drafts").dropFirst(site.buildRef.path.isEmpty ? 0 : site.buildRef.path.count + 1) + "/")
                        .font(SettingsType.mono)
                }
            } else {
                LabeledContent("New posts") {
                    Text("Beside the newest post")
                }
            }
            LabeledContent {
                SiteImagesField(site: site, library: library)
            } label: {
                Text("Images")
                Text(SiteImagesField.note(site, library: library)).font(SettingsType.note).foregroundStyle(.secondary)
            }
            if site.system.builds {
                LabeledContent("Draft note") {
                    SiteNoteField(site: site)
                }
            }
        }
        if site.system.builds {
            // Jekyll's and Hexo's default is their own (question 6), shown
            // as the field's placeholder, so the line needn't say it (14).
            Section(settings: "Preview", explain: "The command ▶ runs in the site's folder.") {
                LabeledContent("Command") {
                    SitePreviewField(site: site, library: library)
                }
            }
        }
        Section(settings: "Posts", explain: "How many of this site's posts count as recent, and where they're kept.") {
            LabeledContent("Recent") {
                Text("\(PostsController.recentCount) posts")
            }
            if site.isChosen, let library {
                // How to undo Treat as Blog, where it's kept (question 150).
                if library.full?.configBlogs.contains(site.ref) == true {
                    LabeledContent("Kept in") {
                        Text(".spacecommand.toml").font(SettingsType.mono)
                    }
                } else {
                    LabeledContent {
                        Button("Stop Treating as Blog") { library.treatAsBlog(site.ref, false) }
                    } label: {
                        Text("A folder of Markdown posts")
                        Text("You made it a blog. Its posts go back to being notes.").font(SettingsType.note).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

/// A site's own Preview command: Return or leaving the field saves it;
/// blank runs the command for every site (docs/design/posts.md, Preview
/// and a site's preview config).
private struct SitePreviewField: View {
    let site: HugoSite
    let library: Library?
    @Bindable private var prefs = Preferences.shared
    @State private var text = ""
    @FocusState private var editing: Bool

    var body: some View {
        TextField("Preview", text: $text, prompt: Text(fallback))
            .labelsHidden()
            .font(SettingsType.mono)
            .multilineTextAlignment(.trailing)
            .focused($editing)
            .onAppear { text = prefs.previewCommands[site.ref] ?? "" }
            .onChange(of: prefs.previewCommands[site.ref]) { _, now in if !editing { text = now ?? "" } }
            .onSubmit(save)
            .onChange(of: editing) { _, now in if !now { save() } }
    }

    /// What blank runs: everyone's Hugo command, or Jekyll's or Hexo's own.
    private var fallback: String {
        PostsController.defaultPreviewCommand(for: site, folder: library?.folder(of: site.ref) ?? "")
    }

    private func save() {
        let command = text.trimmingCharacters(in: .whitespacesAndNewlines)
        prefs.previewCommands[site.ref] = command.isEmpty || command == fallback ? nil : command
        text = prefs.previewCommands[site.ref] ?? ""
    }
}

/// Where Save to Post puts a site's images: blank follows what its posts
/// show (or the system's default), shown as the prompt; `.` is beside the
/// post, `/images/<slug>` a site path, `images/<slug>` beside it in a folder
/// (docs/design/clipboard.md › Images, files and Save to Post, question 112).
private struct SiteImagesField: View {
    let site: HugoSite
    let library: Library?
    @Bindable private var prefs = Preferences.shared
    @State private var text = ""
    @FocusState private var editing: Bool

    /// What blank means here: the rule the site's posts show, or the default.
    static func learned(_ site: HugoSite, library: Library?) -> (rule: String, learned: Bool) {
        let learned = library.flatMap { library in
            ClipboardController.learnedRule(site) { file in library.url(of: file.root).map { $0.appending(path: file.path) } }.rule
        }
        return (learned ?? ClipboardController.defaultRule(site), learned != nil)
    }

    static func note(_ site: HugoSite, library: Library?) -> String {
        let (rule, learned) = learned(site, library: library)
        // Hexo's post asset folders: a folder named for each post, beside it.
        let shown = rule.isEmpty ? (site.postAssets ? "each post's own folder" : "beside each post") : rule + "/"
        return "Where Save to Post puts images. " + (learned ? "Blank follows its posts: \(shown)." : "Blank: \(shown).")
    }

    var body: some View {
        let (rule, _) = Self.learned(site, library: library)
        TextField("Images", text: $text, prompt: Text(rule.isEmpty ? "." : rule))
            .labelsHidden()
            .font(SettingsType.mono)
            .multilineTextAlignment(.trailing)
            .focused($editing)
            .onAppear { text = prefs.imageFolders[site.ref] ?? "" }
            .onSubmit(save)
            .onChange(of: editing) { _, now in if !now { save() } }
    }

    private func save() {
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        prefs.imageFolders[site.ref] = typed.isEmpty ? nil : typed
        text = typed
    }
}

/// A site's draft note field: Return or leaving the field saves it; blank
/// is the default, `working_on`.
private struct SiteNoteField: View {
    let site: HugoSite
    @Bindable private var prefs = Preferences.shared
    @State private var text = ""
    @FocusState private var editing: Bool

    var body: some View {
        TextField("Draft note", text: $text, prompt: Text(PostFacts.defaultNoteField))
            .labelsHidden()
            .font(SettingsType.mono)
            .multilineTextAlignment(.trailing)
            .focused($editing)
            .onAppear { text = prefs.draftNoteFields[site.ref] ?? site.noteField }
            .onSubmit(save)
            .onChange(of: editing) { _, now in if !now { save() } }
    }

    private func save() {
        let field = text.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: ":"))
        prefs.draftNoteFields[site.ref] = field.isEmpty || field == PostFacts.defaultNoteField ? nil : field
        text = field.isEmpty ? PostFacts.defaultNoteField : field
    }
}

/// Settings › Sites › Never treat as sites, folded in place under Treat
/// sites inside a project as projects (question 122, C): the folders whose
/// sites, of any kind, are fixtures (a theme's `exampleSite`, its test
/// sites), which stay inside their project rather than becoming projects.
/// Their files are read all the same; ignores are what skip files. Folded
/// to start; search's match, or `--unfold`, opens it.
private struct NotSitesFold: View {
    static let key = "notSites"
    let nav: SettingsNav
    @Bindable private var prefs = Preferences.shared
    @State private var open: Bool = {
        #if DEBUG
        CommandLine.arguments.contains("--unfold")
        #else
        false
        #endif
    }()
    @State private var selection: String?
    @State private var newEntry: String?
    @FocusState private var editing: Bool

    var body: some View {
        Button {
            withAnimation(Motion.open) { open.toggle() }
        } label: {
            HStack(spacing: SettingsType.scaled(8)) {
                Image(systemName: "chevron.right")
                    .font(.system(size: SettingsType.scaled(12), weight: .semibold))
                    .rotationEffect(.degrees(open ? 90 : 0))
                    .foregroundStyle(.secondary)
                    .frame(width: SettingsType.scaled(16))
                Text("Never treat as sites")
                Spacer(minLength: 0)
                Text(count(prefs.notSites.count, "folder")).foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(open ? "Hide the folders never treated as sites" : "Show the folders never treated as sites")
        .accessibilityValue(open ? "Shown" : "Hidden")
        .onChange(of: nav.unfold, initial: true) { _, key in
            guard key == Self.key else { return }
            open = true
            nav.unfold = nil
        }
        if open {
            VStack(alignment: .leading, spacing: SettingsType.scaled(8)) {
                Text("Folders by these names are never sites, like a theme's exampleSite.")
                    .font(SettingsType.note)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                CappedList(maxHeight: SettingsType.scaled(200)) {
                    ForEach(prefs.notSites, id: \.self) { entry in
                        Text(entry)
                            .font(SettingsType.mono)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .selectableRow(entry == selection)
                            .contentShape(Rectangle())
                            .onTapGesture { selection = entry }
                    }
                }
                if newEntry != nil {
                    TextField("Folder name or pattern", text: Binding(get: { newEntry ?? "" }, set: { newEntry = $0 }))
                        .font(SettingsType.mono)
                        .labelsHidden()
                        .focused($editing)
                        .onSubmit(commit)
                        .onExitCommand { newEntry = nil }
                }
                PlusMinus(add: { newEntry = ""; editing = true }, remove: remove, canRemove: selection != nil)
            }
            .padding(.leading, SettingsType.scaled(24))
        }
    }

    private func commit() {
        let entry = (newEntry ?? "").trimmingCharacters(in: .whitespaces)
        newEntry = nil
        guard !entry.isEmpty, !prefs.notSites.contains(entry) else { return }
        prefs.notSites.append(entry)
    }

    private func remove() {
        guard let selection else { return }
        prefs.notSites.removeAll { $0 == selection }
        self.selection = nil
    }
}

/// The selected folder's ignored paths, saved in its `.spacecommand.toml`,
/// and its submodules that aren't projects, each offered under the list in
/// Sage. Nothing is ignored until it's added.
private struct IgnoresSection: View {
    let root: Library.Root
    let library: Library
    @State private var selection: String?
    @State private var refusal: String?
    /// The entry being edited in place, and its text so far.
    @State private var editing: String?
    @State private var text = ""
    /// Add Pattern's new row, while it's open.
    @State private var newPattern: String?
    @FocusState private var fieldFocused: Bool

    var body: some View {
        // An edit shows at once, before the index has it.
        let pending = library.ignoreEdits[root.id]
        let ignores = pending?.applied(to: root.info.ignores) ?? root.info.ignores
        // A submodule that's a project is offered on its project row instead.
        let projects = Set((library.full?.projects ?? []).filter { $0.ref.root == root.id }.map(\.ref.path))
        let submodules = root.info.submodules.filter { !projects.contains($0) && !ignores.contains(IgnoreRules.entry(forFolder: $0)) }
        Section {
            Group {
                if ignores.isEmpty && newPattern == nil {
                    Text("Nothing ignored here yet.")
                        .foregroundStyle(.secondary)
                }
                if !ignores.isEmpty || newPattern != nil {
                    CappedList(maxHeight: SettingsType.scaled(180)) {
                        ForEach(ignores, id: \.self) { entry in
                            if editing == entry {
                                field(prompt: entry) { commitEdit(of: entry) }
                            } else {
                                Text(entry)
                                    .font(SettingsType.mono)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .selectableRow(entry == selection)
                                    .contentShape(Rectangle())
                                    .onTapGesture(count: 2) { startEditing(entry) }
                                    .onTapGesture { selection = entry }
                            }
                        }
                        if newPattern != nil {
                            field(prompt: "build/ or *.bak", commit: commitNew)
                        }
                    }
                }
            }
            .modifier(SurfaceRows())
        } header: {
            VStack(alignment: .leading, spacing: SettingsType.scaled(3)) {
                HStack {
                    Text("Ignored paths")
                    Spacer()
                    if pending != nil { Updating() }
                }
                GroupExplanation("Folders and files Space Command never reads, or anything inside them."
                                 + (root.info.hasConfig ? "" : " Adding a path creates its .spacecommand.toml."))
            }
            .font(SettingsType.header)
        } footer: { Group {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 2) {
                    Menu {
                        Button("Choose Folder…", action: chooseFolders)
                        Button("Add Pattern") {
                            editing = nil
                            text = ""
                            newPattern = ""
                            fieldFocused = true
                        }
                    } label: {
                        Image(systemName: "plus").frame(width: 16, height: 16)
                    }
                    .menuStyle(.button)
                    .menuIndicator(.hidden)
                    .tint(.primary)
                    // A menu draws shorter than a button at the same size.
                    .controlSize(.regular)
                    .fixedSize()
                    .help("Add")
                    Button { selection.map { change(removing: [$0]) } } label: {
                        Image(systemName: "minus").frame(width: 16, height: 16)
                    }
                    .help("Remove")
                    .disabled(selection == nil)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                if let refusal {
                    Text(refusal).foregroundStyle(.red)
                }
                // A submodule that isn't a project, offered once, outside the list.
                ForEach(submodules, id: \.self) { path in
                    HStack(spacing: SettingsType.scaled(8)) {
                        Text("\(path)/ is a submodule, from .gitmodules.")
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 0)
                        Button("Ignore") { change(adding: [IgnoreRules.entry(forFolder: path)]) }
                            .help("Ignore this submodule")
                            .controlSize(.small)
                    }
                    .foregroundStyle(Palette.sage)
                }
            }
        }.font(SettingsType.note)
        }
    }

    /// An entry being typed: Return saves it, Esc puts it back.
    private func field(prompt: String, commit: @escaping () -> Void) -> some View {
        TextField(prompt, text: $text)
            .font(SettingsType.mono)
            .textFieldStyle(.roundedBorder)
            .focused($fieldFocused)
            .onSubmit(commit)
            .onExitCommand {
                editing = nil
                newPattern = nil
            }
            .accessibilityLabel("Ignore pattern")
    }

    private func startEditing(_ entry: String) {
        newPattern = nil
        selection = entry
        text = entry
        editing = entry
        fieldFocused = true
    }

    private func commitEdit(of entry: String) {
        let new = text.trimmingCharacters(in: .whitespaces)
        editing = nil
        guard !new.isEmpty, new != entry else { return }
        change(adding: [new], removing: [entry])
    }

    private func commitNew() {
        let new = text.trimmingCharacters(in: .whitespaces)
        newPattern = nil
        guard !new.isEmpty else { return }
        change(adding: [new])
    }

    /// Folders inside this one, as `path/` entries.
    private func chooseFolders() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.directoryURL = root.info.url
        panel.prompt = "Ignore"
        panel.message = "Choose folders inside \(abbreviated(root.info.url)) to ignore."
        // One focus rule: the app is active before a picker opens.
        NSApp.activate()
        guard panel.runModal() == .OK else { return }
        let base = root.info.url.standardizedFileURL.path + "/"
        let inside = panel.urls.map(\.standardizedFileURL.path).filter { $0.hasPrefix(base) }
        refusal = inside.count < panel.urls.count ? "Only folders inside \(abbreviated(root.info.url)) can be ignored here." : nil
        let entries = inside.map { IgnoreRules.entry(forFolder: String($0.dropFirst(base.count))) }
        if !entries.isEmpty { change(adding: entries) }
    }

    private func change(adding: [String] = [], removing: [String] = []) {
        Task {
            let refused = await library.editIgnores(root, adding: adding, removing: removing)
            refusal = refused.flatMap { RefusalText($0, rootName: { _ in root.info.name })?.message }
            if refused == nil, !removing.isEmpty { selection = adding.first }
        }
    }
}

/// A watched folder in Folders' list: its name, its path under it, its
/// status when there's any (no counts: question 161), the
/// `.spacecommand.toml` mark in Sage when it has one, and a ›. The whole
/// row opens its page.
private struct FolderRow: View {
    let root: Library.Root
    let name: String
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(alignment: .firstTextBaseline, spacing: SettingsType.scaled(8)) {
                // A folder watched because a link was followed has the link's glyph.
                FolderGlyph(link: root.info.followedFrom != nil)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text(abbreviated(root.info.url))
                        .font(SettingsType.captionMono)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    // Status only when something needs a look (items 48–49).
                    if let problems = FolderStatus.problems(root) {
                        StatusDot(.warn, "Needs a look", detail: problems)
                            .font(SettingsType.caption)
                    }
                }
                Spacer(minLength: 0)
                if root.info.hasConfig {
                    Text(".spacecommand.toml")
                        .font(SettingsType.captionMono)
                        .foregroundStyle(Palette.sage)
                        .help("This folder has a settings file")
                }
                Image(systemName: "chevron.right")
                    .font(SettingsType.note.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, SettingsType.scaled(4))
            .padding(.horizontal, SettingsType.scaled(8))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Open \(name)'s projects and ignored paths")
    }
}

extension FolderStatus {
    /// What needs a look on a folder, one per line, for its row's tooltip;
    /// nil when nothing does.
    static func problems(_ root: Library.Root) -> String? {
        let info = root.info
        let found = [info.unavailable.map { "Isn't available: \($0)" },
                     info.evictedFiles > 0 ? "\(count(info.evictedFiles, "file")) not downloaded" : nil,
                     info.configProblems.isEmpty ? nil
                        : "\(count(info.configProblems.count, "problem")) in .spacecommand.toml: " + info.configProblems.joined(separator: "; ")]
            .compactMap(\.self)
        return found.isEmpty ? nil : found.joined(separator: "\n")
    }
}

/// A watched folder's status line on its page's card: what kind of
/// project the folder is, when it's one (question 180), its settings file,
/// followed from …, then files not downloaded and problems in its
/// `.spacecommand.toml` in Amber ("Hugo site · .spacecommand.toml"), or
/// Isn't available. Nothing at all when there's nothing to say.
private struct FolderStatus: View {
    let root: Library.Root
    /// The folder's own project's kind, "Hugo site"; nil when it isn't one.
    let kind: String?

    var body: some View {
        let info = root.info
        if let unavailable = info.unavailable {
            Text("Isn't available").foregroundStyle(Palette.amber).help(unavailable)
        } else {
            let plain = [kind ?? (root.isVault ? "Obsidian vault" : nil), info.hasConfig ? ".spacecommand.toml" : nil,
                         info.followedFrom.map { "followed from \(abbreviated($0))/" }]
            let warnings = [info.evictedFiles > 0 ? "\(count(info.evictedFiles, "file")) not downloaded" : nil,
                            info.configProblems.isEmpty ? nil : "\(count(info.configProblems.count, "problem")) in .spacecommand.toml"]
            let said = plain.compactMap(\.self).joined(separator: " · ")
            let shown = warnings.compactMap(\.self)
            if !said.isEmpty || !shown.isEmpty {
                HStack(spacing: 0) {
                    if !said.isEmpty {
                        Text(said.prefix(1).uppercased() + said.dropFirst()).foregroundStyle(.secondary)
                    }
                    if !shown.isEmpty {
                        Text((said.isEmpty ? "" : " · ") + shown.joined(separator: " · "))
                            .foregroundStyle(Palette.amber)
                            .help(info.configProblems.joined(separator: "\n"))
                    }
                }
                .lineLimit(1)
                .truncationMode(.middle)
            }
        }
    }
}

/// A folder's page's card: its name in bold, its path and status under
/// it, and Rename…. A folder that's itself a project has one name, the
/// project's, so Rename… here renames that project (question 165).
private struct FolderCard: View {
    let root: Library.Root
    let library: Library
    @Bindable private var prefs = Preferences.shared
    @State private var renaming = false
    @State private var draft = ""
    @FocusState private var typing: Bool

    init(root: Library.Root, library: Library) {
        self.root = root
        self.library = library
    }

    /// The folder itself, when it's a project: its name is the project's.
    private var project: ProjectInfo? { library.full?.project(RootPath(root: root.id, path: "")) }

    /// What the folder is, when it's a project: a site at its top by its
    /// tool ("Jekyll site", "Markdown blog"), git repo or not (question
    /// 181), so never "Site inside a project"; otherwise ProjectKind's words.
    private var kind: String? {
        guard let project else { return nil }
        if let site = library.full?.sites.first(where: { $0.ref == project.ref }) {
            return site.system == .markdown ? "Markdown blog" : "\(site.system.title) site"
        }
        let label = ProjectKind.kind(project.project).label
        return label == "Site inside a project" ? "Site" : label
    }

    var body: some View {
        Section {
            Group {
                HStack(alignment: .top, spacing: SettingsType.scaled(12)) {
                    PaneIcon(tab: .folders, size: 32)
                    VStack(alignment: .leading, spacing: SettingsType.scaled(2)) {
                        if renaming {
                            renameField
                        } else {
                            Text(library.name(of: root)).font(SettingsType.header)
                        }
                        Text(abbreviated(root.info.url))
                            .font(SettingsType.note.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        FolderStatus(root: root, kind: kind)
                            .font(SettingsType.note)
                    }
                    Spacer(minLength: 0)
                    if !renaming {
                        Button("Rename…") {
                            draft = library.name(of: root)
                            renaming = true
                        }
                        .help("Give this folder a name of your own; the folder stays as it is")
                    }
                }
                .padding(.vertical, SettingsType.scaled(2))
            }
            .modifier(SurfaceRows())
        }
    }

    private var renameField: some View {
        // A project's rename has the project's checks and note.
        let check = project.map { ProjectRename.check(draft, for: $0, in: library.full) }
        return VStack(alignment: .leading, spacing: SettingsType.scaled(6)) {
            TextField("Name", text: $draft, prompt: Text(root.info.url.lastPathComponent))
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .focused($typing)
                .onSubmit(rename)
                .onExitCommand { renaming = false }
                .onAppear { typing = true }
            if let check, !check.note.isEmpty {
                Text(check.note)
                    .font(SettingsType.note)
                    .foregroundStyle(check.warns ? Palette.amber : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: SettingsType.scaled(8)) {
                Spacer()
                if project?.project.isRenamed ?? (prefs.folderNames[root.id] != nil) {
                    Button("Use Folder Name") {
                        if let project { library.renameProject(project.ref, to: nil) } else { prefs.folderNames[root.id] = nil }
                        renaming = false
                    }
                }
                Button("Cancel") { renaming = false }
                Button("Rename", action: rename)
                    .buttonStyle(.borderedProminent)
                    .disabled(check.map { !$0.canRename } ?? false)
            }
        }
    }

    /// An empty name, or the folder's own, goes back to the folder's name.
    private func rename() {
        if let project {
            guard ProjectRename.check(draft, for: project, in: library.full).canRename else { return }
            library.renameProject(project.ref, to: draft)
        } else {
            let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
            prefs.folderNames[root.id] = name.isEmpty || name == root.info.url.lastPathComponent ? nil : name
        }
        renaming = false
    }
}

// MARK: Open In

/// Which editors files open in, when where they live doesn't decide it
/// (docs/architecture.md, Opening files).
private struct OpenInSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Code editor", group: "Editors", also: "editor vscode zed xcode"),
        SettingsEntry("Markdown editor", group: "Editors", also: "editor typora"),
        SettingsEntry("Vault Markdown opens in Obsidian", group: "Editors", also: "obsidian vault"),
        SettingsEntry("Projects with their own editor", also: "editor per project overrides"),
    ]
    let library: Library
    @Bindable private var prefs = Preferences.shared
    @State private var selection: String?
    private let installed = Set(Editor.allCases.filter(Opener.isInstalled))

    var body: some View {
        Form {
            PaneCard(tab: .openIn)
            Section {
                Group {
                    Picker(selection: codeEditor) {
                        ForEach(Editor.codeEditors.filter(installed.contains), id: \.self) {
                            Text($0.name).tag(EditorSetting.editor($0))
                        }
                        Divider()
                        Text("System default").tag(EditorSetting.system)
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("Code editor")
                            if prefs.codeEditor == nil {
                                Text("Detected")
                                    .font(SettingsType.caption)
                                    .foregroundStyle(Palette.sage)
                                    .help("Picked from the editors installed. Choose one to keep it.")
                            }
                        }
                    }
                    Picker("Markdown editor", selection: $prefs.markdownEditor) {
                        Text("Same as code editor").tag(Editor?.none)
                        Divider()
                        ForEach(markdownChoices, id: \.self) { Text($0.name).tag(Editor?.some($0)) }
                    }
                    if installed.contains(.obsidian) {
                        Toggle("Vault Markdown opens in Obsidian", isOn: $prefs.vaultMarkdownInObsidian)
                    }
                }
                .modifier(SurfaceRows())
            } header: {
                GroupHeading(title: "Editors",
                             explain: "The editor a click opens. A project that names its own uses it first.")
            }
            Section {
                Group {
                    let names = projectNames
                    if overridden(names).isEmpty {
                        Text("No projects with their own editor yet.").foregroundStyle(.secondary)
                    } else {
                        CappedList(maxHeight: 160) {
                            ForEach(overridden(names), id: \.self) { folder in
                                HStack {
                                    Text(names[folder] ?? (folder as NSString).lastPathComponent)
                                        .font(SettingsType.mono)
                                        .foregroundStyle(names[folder] == nil ? .secondary : .primary)
                                        .help((folder as NSString).abbreviatingWithTildeInPath)
                                    Spacer()
                                    Picker("Editor", selection: editor(for: folder)) {
                                        ForEach(overrideChoices, id: \.self) { Text($0.name).tag($0) }
                                    }
                                    .labelsHidden()
                                    .fixedSize()
                                }
                                .selectableRow(folder == selection)
                                .contentShape(Rectangle())
                                .onTapGesture { selection = folder }
                            }
                        }
                    }
                }
                .modifier(SurfaceRows())
            } header: {
                GroupHeading(title: "Projects with their own editor",
                             explain: "Projects that open in an editor of their own.")
            } footer: { Group {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 2) {
                        Menu {
                            ForEach(addable, id: \.folder) { project in
                                Button(project.name) { addOverride(project.folder) }
                            }
                        } label: {
                            Image(systemName: "plus").frame(width: 16, height: 16)
                        }
                        .menuIndicator(.hidden)
                        .help("Add")
                        Button(action: removeOverride) { Image(systemName: "minus").frame(width: 16, height: 16) }
                            .help("Remove")
                            .disabled(selection == nil)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .fixedSize()
                }
            }.font(SettingsType.note)
            }
        }
        .formStyle(.grouped)
        .fillsPane()
    }

    /// Every project and vault by its folder, named as the scope menu names them.
    private var projectNames: [String: String] {
        guard let snapshot = library.full else { return [:] }
        var names: [String: String] = [:]
        for entry in TaskList.scopes(in: snapshot) {
            switch entry.scope {
            case .project(let ref): names[library.folder(of: ref)] = entry.name
            default: break
            }
        }
        return names
    }

    /// The folders with an override, by name.
    private func overridden(_ names: [String: String]) -> [String] {
        prefs.projectEditors.keys.sorted { a, b in
            (names[a] ?? a).localizedStandardCompare(names[b] ?? b) == .orderedAscending
        }
    }

    /// The projects and vaults without one yet, for +.
    private var addable: [(folder: String, name: String)] {
        projectNames.filter { prefs.projectEditors[$0.key] == nil }
            .map { (folder: $0.key, name: $0.value) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Any installed editor can be a project's, Obsidian and Xcode included.
    private var overrideChoices: [Editor] {
        Editor.allCases.filter(installed.contains)
    }

    private func editor(for folder: String) -> Binding<Editor> {
        Binding(get: { prefs.projectEditors[folder] ?? overrideChoices.first ?? .vscode },
                set: { prefs.projectEditors[folder] = $0 })
    }

    /// Starts from the code editor in use; the row's picker changes it.
    private func addOverride(_ folder: String) {
        let current: Editor? = switch prefs.codeEditor {
        case .editor(let editor): editor
        case .system: nil
        case nil: Opener.detectedCodeEditor
        }
        guard let editor = current ?? overrideChoices.first else { return }
        prefs.projectEditors[folder] = editor
        selection = folder
    }

    private func removeOverride() {
        guard let selection else { return }
        prefs.projectEditors[selection] = nil
        self.selection = nil
    }

    /// The detected editor until one is picked.
    private var codeEditor: Binding<EditorSetting> {
        Binding(get: { prefs.codeEditor ?? Opener.detectedCodeEditor.map(EditorSetting.editor) ?? .system },
                set: { prefs.codeEditor = $0 })
    }

    /// Markdown apps first, then the code editors. Obsidian opens only
    /// notes in its vaults, so it isn't offered for Markdown elsewhere.
    private var markdownChoices: [Editor] {
        (Editor.markdownEditors.filter { $0 != .obsidian } + Editor.codeEditors).filter(installed.contains)
    }
}

// MARK: Advanced

/// What you set once.
/// What you put away, each with a way back: suggestions answered Not Now,
/// hidden health checks and ignored setup files, and unlinked tags.
private struct HiddenSection: View {
    let library: Library

    var body: some View {
        let hidden = library.full?.hidden ?? HiddenItems()
        Section {
            Group {
                if hidden.isEmpty {
                    Text("Nothing hidden.").foregroundStyle(.secondary)
                } else {
                    CappedList(maxHeight: 220) { entries(hidden) }
                }
            }
            .modifier(SurfaceRows())
        } header: {
            GroupHeading(title: "Hidden", explain: "Suggestions, health checks and tag links you put away, and sites kept inside their project.")
        }
    }

    @ViewBuilder private func entries(_ hidden: HiddenItems) -> some View {
            ForEach(hidden.suggestions, id: \.folder) { suggestion in
                entry(library.full.map { ProjectSuggestionCard.name(suggestion.folder, in: $0) } ?? suggestion.folder.path,
                      "Treat as project?", "Show Again") { library.dismissSuggestion(suggestion.folder, false) }
            }
            ForEach(hidden.fixtureSites, id: \.self) { site in
                entry(siteName(site), "A test site, not a project", "Treat as Project") { library.promote(site) }
            }
            ForEach(hidden.blogSuggestions, id: \.folder) { suggestion in
                entry(suggestion.folder.path.isEmpty ? BlogSuggestionCard.name(suggestion.folder, in: library.full) : suggestion.folder.path,
                      "Looks like a blog", "Show Again") { library.dismissBlogSuggestion(suggestion.folder, false) }
            }
            ForEach(hidden.testFolders, id: \.self) { project in
                entry(name(project), "Ignore test folders?", "Ask Again") { library.showTestFolders(project) }
            }
            ForEach(hidden.healthChecks.map { (id: "\($0.project.root)/\($0.project.path)|\($0.check)", project: $0.project, check: $0.check) },
                    id: \.id) { hidden in
                entry(name(hidden.project), Self.check(hidden.check), "Show Again") {
                    library.showHealthCheck(hidden.check, for: hidden.project)
                }
            }
            ForEach(hidden.tagChoices, id: \.self) { tag in
                entry("#" + tag, "Which project it means", "Ask Again") { library.showTagChoice(tag) }
            }
            ForEach(hidden.unlinkedTags, id: \.self) { tag in
                entry("#" + tag, "Unlinked from its project", "Link Again") { library.relinkTag(tag) }
            }
    }

    /// Laid out by hand: inside the list's scroll view, LabeledContent
    /// loses the form's trailing column.
    private func entry(_ title: String, _ detail: String, _ action: String, _ run: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(SettingsType.note).foregroundStyle(.secondary)
            }
            Spacer()
            Button(action, action: run)
                .help(action == "Ask Again" ? "Ask again which project it means" : "Link it to its project again")
        }
    }

    private func name(_ project: RootPath) -> String {
        library.full?.project(project)?.project.name ?? (project.path as NSString).lastPathComponent
    }

    /// A fixture site by its path from its project, as Posts names it.
    private func siteName(_ site: RootPath) -> String {
        library.full?.sites.first { $0.ref == site }?.name ?? site.path
    }

    /// "Docs may be out of date", or "No LICENSE" for one file.
    static func check(_ key: String) -> String {
        if key.hasPrefix("missingSetup:") {
            return "No " + HealthFlag.display(setupFile: String(key.dropFirst("missingSetup:".count)))
        }
        return switch ProjectHealth.Check(rawValue: key) {
        case .recency: "Activity"
        case .docDrift: "Docs may be out of date"
        case .missingSetup: "Missing setup files"
        case nil: key
        }
    }
}

private struct AdvancedSettings: View {
    /// What search finds here: keep it in step with the form below.
    static let search: [SettingsEntry] = [
        SettingsEntry("Ignored in every folder", also: "ignore global node_modules"),
        SettingsEntry("Honour .gitignore", group: "Git", also: "gitignore ignore"),
        SettingsEntry("Hidden", also: "suggestions health checks tag links restore"),
        SettingsEntry("Read every folder again", group: "Start over", also: "rescan rebuild index"),
        SettingsEntry("Reset the panel", group: "Start over", also: "reset panel state"),
    ]
    let library: Library
    let resetPanel: () -> Void
    @Bindable private var prefs = Preferences.shared
    @State private var confirmingReset = false
    @State private var selection: String?
    @State private var newIgnore: String?
    @FocusState private var editing: Bool

    var body: some View {
        Form {
            PaneCard(tab: .advanced)
            Section {
                Group {
                    CappedList(maxHeight: 160) {
                        ForEach(prefs.globalIgnores, id: \.self) { pattern in
                            HStack {
                                Text(pattern).font(SettingsType.mono)
                                if pattern == ".*" { Text("Dot folders").foregroundStyle(.secondary) }
                                Spacer()
                            }
                            .selectableRow(pattern == selection)
                            .contentShape(Rectangle())
                            .onTapGesture { selection = pattern }
                        }
                    }
                    if newIgnore != nil {
                        TextField("Folder name or pattern", text: Binding(get: { newIgnore ?? "" }, set: { newIgnore = $0 }))
                            .font(SettingsType.mono)
                            .labelsHidden()
                            .focused($editing)
                            .onSubmit(commitIgnore)
                            .onExitCommand { newIgnore = nil }
                    }
                }
                .modifier(SurfaceRows())
            } header: {
                GroupHeading(title: "Ignored in every folder", explain: "Folders and files Space Command never reads in any watched folder, or anything inside them.")
            } footer: { Group {
                PlusMinus(add: { newIgnore = ""; editing = true },
                          remove: removeIgnore, canRemove: selection != nil)
            }.font(SettingsType.note)
            }
            Section(settings: "Git", explain: "Whether git's own ignore files count.") {
                Toggle("Honour .gitignore", isOn: $prefs.honourGitignore)
            }
            HiddenSection(library: library)
            Section(settings: "Start over", explain: "Reading everything again, or resetting the panel, when something looks wrong.") {
                LabeledContent {
                    if library.rebuilding {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("Read Again") { library.rebuild() }
                    }
                } label: {
                    Text("Read every folder again")
                    Text("Your settings and history stay.").font(SettingsType.note).foregroundStyle(.secondary)
                }
                LabeledContent {
                    Button("Reset…") { confirmingReset = true }
                } label: {
                    Text("Reset the panel")
                    Text("As on first launch. Folders and settings stay.").font(SettingsType.note).foregroundStyle(.secondary)
                }
            }
        }
        .confirmationDialog("Reset the panel?", isPresented: $confirmingReset) {
            Button("Reset Panel", role: .destructive, action: resetPanel)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("""
            Clears each tab's scope, the open tab, the daily focus prompts, focus offers, open focus cards, \
            and the panel's side and width.
            Your folders, editor settings and other settings stay, and so does the index.
            """)
        }
        .formStyle(.grouped)
        .fillsPane()
    }

    private func commitIgnore() {
        let pattern = (newIgnore ?? "").trimmingCharacters(in: .whitespaces)
        newIgnore = nil
        guard !pattern.isEmpty, !prefs.globalIgnores.contains(pattern) else { return }
        prefs.globalIgnores.append(pattern)
    }

    private func removeIgnore() {
        guard let selection else { return }
        prefs.globalIgnores.removeAll { $0 == selection }
        self.selection = nil
    }
}

// MARK: Shared

extension View {
    /// A row in one of Settings' lists that can be selected: its content
    /// padded inside a rounded Sage highlight, inset from the list's edges,
    /// as an inset list draws it. Every row gets the padding, so they line up.
    func selectableRow(_ selected: Bool) -> some View {
        padding(.vertical, SettingsType.scaled(4))
            .padding(.horizontal, SettingsType.scaled(8))
            .background(selected ? Palette.sage.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: SettingsType.scaled(7)))
    }
}

extension View {
    /// Settings: a pane's form fills the window, and scrolls inside it when
    /// it's longer, as System Settings' panes do.
    func fillsPane() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// A list inside a form row that grows with its rows up to `maxHeight`,
/// then scrolls, so a long list doesn't make the whole tab scroll.
/// A list that grows with its rows to `maxHeight`, then scrolls inside
/// itself, so no Settings tab scrolls as a whole (docs/design/settings.md):
/// every list that can grow, with your data or with new features, is one.
/// Its rows are laid out by hand, since a Form's LabeledContent loses its
/// trailing column in a scroll view.
struct CappedList<Content: View>: View {
    let maxHeight: CGFloat
    @ViewBuilder let content: Content
    @State private var height: CGFloat = 0
    /// Rows hidden above and below, so a list cut at a row's edge fades
    /// there and reads as one with more.
    @State private var more: (above: Bool, below: Bool) = (false, false)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onScrollGeometryChange(for: [Bool].self) { geometry in
            [geometry.contentOffset.y > 1,
             geometry.contentOffset.y + geometry.containerSize.height < geometry.contentSize.height - 1]
        } action: { _, new in
            more = (new[0], new[1])
        }
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(more.above ? 0 : 1), .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: 24)
                Rectangle()
                LinearGradient(colors: [.black, .black.opacity(more.below ? 0 : 1)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 24)
            }
        }
        #if DEBUG
        // --scrolled starts it at its end, for --snapshot.
        .defaultScrollAnchor(CommandLine.arguments.contains("--scrolled") ? .bottom : nil)
        #endif
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height } action: { _, new in height = new }
        .frame(height: min(max(height, 1), maxHeight))
    }
}

/// The + and − under a list, at AppKit's own small size.
private struct PlusMinus: View {
    let add: () -> Void
    let remove: () -> Void
    let canRemove: Bool

    var body: some View {
        HStack(spacing: 2) {
            Button(action: add) { Image(systemName: "plus").frame(width: 16, height: 16) }
                .help("Add")
            Button(action: remove) { Image(systemName: "minus").frame(width: 16, height: 16) }
                .help("Remove")
                .disabled(!canRemove)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }
}

/// `~/projects` rather than `/Users/…/projects`.
private func abbreviated(_ url: URL) -> String {
    WelcomeView.abbreviated(url)
}

private func count(_ n: Int, _ noun: String) -> String {
    "\(n) \(noun)\(n == 1 ? "" : "s")"
}

extension KeepInFront {
    var title: String {
        switch self {
        case .never: "Never"
        case .whenDocked: "When docked"
        case .always: "Always"
        }
    }
}

extension ClearFinished {
    var title: String {
        switch self {
        case .fiveMinutes: "After 5 minutes"
        case .fifteenMinutes: "After 15 minutes"
        case .nextDay: "The next day"
        }
    }
}
