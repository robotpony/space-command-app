import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import ServiceManagement
import SwiftUI

/// Settings is the native window: toolbar tabs, plain grouped rows, system
/// greys, and Sage as the accent (docs/design/settings.md, Settings). Posts
/// and Shortcuts join as the features they set arrive.
enum SettingsTab: String, CaseIterable {
    case general, appearance, folders, openIn = "open-in", integrations, tasks, hugoSites = "hugo-sites", clipboard, advanced

    /// The tabs this build has.
    static var shown: [SettingsTab] { allCases }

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
            window.undo = { [library] in
                Task { if await library.undoLastSettingsWrite() != nil { NSSound.beep() } }
            }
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
        }
        return content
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
            for _ in 0..<100 where library.snapshot == nil { try? await Task.sleep(for: .milliseconds(100)) }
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
/// removed or fixed, an ignore), and beeps when the last write was the
/// panel's; unless a text field is being edited,
/// where it undoes the typing. ⌘W closes it here, since its own close
/// button is hidden. ⌘[ and ⌘] go back and forward, as ‹ › do.
private final class SettingsPanelWindow: KeyWindow {
    var undo: () -> Void = {}
    var back: () -> Void = {}
    var forward: () -> Void = {}

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.numericPad, .function, .capsLock]) == .command else {
            return super.performKeyEquivalent(with: event)
        }
        if event.charactersIgnoringModifiers?.lowercased() == "z", !(firstResponder is NSText) {
            undo()
            return true
        }
        if event.charactersIgnoringModifiers?.lowercased() == "w" {
            close()
            return true
        }
        if event.charactersIgnoringModifiers?.lowercased() == "[" {
            back()
            return true
        }
        if event.charactersIgnoringModifiers?.lowercased() == "]" {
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
        }
    }
}
