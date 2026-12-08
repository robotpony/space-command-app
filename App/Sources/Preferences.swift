import AppKit
import ServiceManagement
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The app's own settings, kept in `UserDefaults`. What's meaningful lives
/// in files as tags; these only change how the app reads and shows them
/// (docs/architecture.md, hybrid state).
@MainActor @Observable
final class Preferences {
    static let shared = Preferences()

    enum Appearance: String, CaseIterable {
        case system, light, dark

        var title: String {
            switch self {
            case .system: "System"
            case .light: "Light"
            case .dark: "Dark"
            }
        }
    }

    var appearance: Appearance {
        didSet {
            defaults.set(appearance.rawValue, forKey: Key.appearance)
            applyAppearance()
        }
    }

    var dateStyle: FriendlyDate.Style {
        didSet { defaults.set(dateStyle.rawValue, forKey: Key.dateStyle) }
    }

    /// Days either side of now that read as relative; nil is always absolute.
    /// Set with the format, from Appearance › Dates › Format's one picker:
    /// 30 days or never (question 146).
    var relativeWithin: Int? {
        didSet { defaults.set(relativeWithin ?? 0, forKey: Key.relativeWithin) }
    }

    var staleDays: Int {
        didSet { defaults.set(staleDays, forKey: Key.staleDays); indexSettingsChanged() }
    }

    /// Settings › Tasks › Snooze for: what S writes, 1 Day (tomorrow's
    /// date) unless changed (docs/design/tasks.md, Snooze dates, round 2).
    var snoozeFor: SnoozeLength {
        didSet { defaults.set(snoozeFor.rawValue, forKey: Key.snoozeFor) }
    }

    var globalIgnores: [String] {
        didSet { defaults.set(globalIgnores, forKey: Key.globalIgnores); indexSettingsChanged() }
    }

    var honourGitignore: Bool {
        didSet { defaults.set(honourGitignore, forKey: Key.honourGitignore); indexSettingsChanged() }
    }

    /// Settings › Tasks › Task files: the well-known files turned off, read
    /// like any other note. App-wide, never written to a file.
    var wellKnownOff: Set<WellKnownFile> {
        didSet { defaults.set(wellKnownOff.map(\.rawValue).sorted(), forKey: Key.wellKnownOff); indexSettingsChanged() }
    }

    /// Each site's own Preview command, from Settings › Sites, where
    /// it isn't the one for every site (docs/design/posts.md, Preview and a
    /// site's preview config).
    var previewCommands: [RootPath: String] {
        didSet { defaults.set(try? JSONEncoder().encode(previewCommands), forKey: Key.previewCommands) }
    }

    /// Sites asked once whether to preview with their preview config, by folder.
    var previewConfigsAsked: [String] {
        didSet { defaults.set(previewConfigsAsked, forKey: Key.previewConfigsAsked) }
    }

    /// Each site's draft note field, from its ⓘ, where it isn't `working_on`.
    var draftNoteFields: [RootPath: String] {
        didSet {
            defaults.set(try? JSONEncoder().encode(draftNoteFields), forKey: Key.draftNoteFields)
            indexSettingsChanged()
        }
    }

    /// Each site's New post layout, from its ⓘ, where it isn't Match each section.
    var newPostLayouts: [RootPath: String] {
        didSet { defaults.set(try? JSONEncoder().encode(newPostLayouts), forKey: Key.newPostLayouts) }
    }

    /// Settings › Sites: a project's Hugo site shows its posts until
    /// it's hidden. Off, each one waits to be shown from the Posts tab.
    /// The welcome sets it before the first scan.
    var postsForSites: Bool {
        didSet { defaults.set(postsForSites, forKey: Key.postsForSites) }
    }

    /// Settings › Sites › When Preview starts: once the server is up, the
    /// site opens in the browser behind the panel (the default), in front,
    /// or not at all (docs/design/posts.md, question 208). A post's Preview
    /// always opens its page in front, whatever this says.
    enum PreviewOpening: String, CaseIterable {
        case background, front, never

        var title: String {
            switch self {
            case .background: "Open the site in the background"
            case .front: "Open the site in front"
            case .never: "Don't open it"
            }
        }
    }

    var previewOpening: PreviewOpening {
        didSet { defaults.set(previewOpening.rawValue, forKey: Key.previewOpening) }
    }

    /// Settings › General: folders that look like projects are suggested on
    /// the All projects board. The welcome sets it before the first scan.
    var suggestProjects: Bool {
        didSet { defaults.set(suggestProjects, forKey: Key.suggestProjects) }
    }

    /// Settings › Sites: a Hugo site inside a project is a project
    /// too. On by default (question 141).
    var micrositesAreProjects: Bool {
        didSet { defaults.set(micrositesAreProjects, forKey: Key.micrositesAreProjects); indexSettingsChanged() }
    }

    /// The shared Preview command Settings › Sites had until 0.163.3, when
    /// the user changed it from Hugo's default: kept only until it's copied
    /// into each Hugo site without a command of its own, then dropped
    /// (question 94). Until then, a Hugo site without one still runs it.
    private(set) var sharedHugoPreview: String?

    /// Copies the old shared command into each of these Hugo sites that has
    /// none of its own, once, then forgets it.
    func adoptSharedPreview(into hugoSites: [RootPath]) {
        guard let shared = sharedHugoPreview else { return }
        var commands = previewCommands
        for ref in hugoSites where commands[ref] == nil { commands[ref] = shared }
        if commands != previewCommands { previewCommands = commands }
        sharedHugoPreview = nil
        defaults.removeObject(forKey: Key.previewCommand)
    }

    /// Settings › Sites › Never treat as sites: folders whose Hugo sites are fixtures.
    var notSites: [String] {
        didSet { defaults.set(notSites, forKey: Key.notSites); indexSettingsChanged() }
    }

    /// Projects whose changelogs are read for tasks, turned on in their ⓘ.
    var changelogProjects: Set<RootPath> {
        didSet {
            defaults.set(try? JSONEncoder().encode(changelogProjects), forKey: Key.changelogProjects)
            indexSettingsChanged()
        }
    }

    /// The project the demo follows (`docs/design/licensing/proposal.md` ›
    /// The demo): the most active at first, then the user's Follow Instead.
    /// Kept through Settings › Advanced › Reset, as a licence is. Kept with
    /// its folder's path and name, so a folder granted again keeps it.
    var demoFollowed: [DemoPick] {
        didSet { defaults.set(try? JSONEncoder().encode(demoFollowed), forKey: Key.demoFollowed) }
    }

    /// The day the demo's card was closed with ✕: it stays hidden that day.
    var demoCardClosed: Date? {
        didSet { defaults.set(demoCardClosed, forKey: Key.demoCardClosed) }
    }

    /// Nested repos called yours (true) or someone else's (false) in their ⓘ.
    var ownership: [RootPath: Bool] {
        didSet {
            defaults.set(try? JSONEncoder().encode(ownership), forKey: Key.ownership)
            indexSettingsChanged()
        }
    }

    /// Settings › Open In › Code editor: nil until the user picks one, when
    /// the detected editor is used. `.system` is the system default.
    /// Where the group line's + writes a project's tasks: a file in each
    /// project's top folder. Blank reads as the default.
    /// Quiet Mode: projects past the stale threshold fold away, and the
    /// menu bar's #p0 dot hides (docs/design/projects.md, Quiet Mode). The
    /// ⋮, the mark's menu, a hotkey and Settings › General all set it.
    var quietMode: Bool {
        didSet {
            defaults.set(quietMode, forKey: Key.quietMode)
            onQuietModeChange?(quietMode)
        }
    }
    var onQuietModeChange: ((Bool) -> Void)?

    /// Settings › General › Show a dot in the menu bar for #p0 tasks, on by
    /// default. Off, the dot never shows; Today's p0 card stays
    /// (docs/design/panel.md, Answering the #p0 dot).
    var menuBarDot: Bool {
        didSet {
            defaults.set(menuBarDot, forKey: Key.menuBarDot)
            onMenuBarDotChange?(menuBarDot)
        }
    }
    var onMenuBarDotChange: ((Bool) -> Void)?

    /// Settings › General › Menu bar icon (docs/design/panel.md, The menu
    /// bar icon, decided).
    enum MenuBarIcon: String, CaseIterable {
        case monochrome, colour, hidden

        var title: String {
            switch self {
            case .monochrome: "Monochrome"
            case .colour: "Colour"
            case .hidden: "Hidden"
            }
        }
    }

    var menuBarIcon: MenuBarIcon {
        didSet {
            defaults.set(menuBarIcon.rawValue, forKey: Key.menuBarIcon)
            if menuBarIcon == .hidden, oldValue != .hidden {
                defaults.set(oldValue.rawValue, forKey: Key.menuBarIconShown)
            }
            if menuBarIcon != .hidden { iconCameBack = false }
            onMenuBarIconChange?(menuBarIcon)
        }
    }
    var onMenuBarIconChange: ((MenuBarIcon) -> Void)?

    /// The icon came back since Hidden lost its last other way in; Settings says so.
    private(set) var iconCameBack = false

    /// Another way to the panel than the menu bar icon: app mode's Dock
    /// and ⌘-Tab, or a panel hotkey. Hidden is offered only with one.
    var hasOtherWayIn: Bool { showInDock || HotKeys.shared.shortcuts[.panel] != nil }

    /// Hidden with no other way in: the icon comes back as it was before.
    func checkMenuBarIcon() {
        guard menuBarIcon == .hidden, !hasOtherWayIn else { return }
        menuBarIcon = defaults.string(forKey: Key.menuBarIconShown).flatMap(MenuBarIcon.init(rawValue:))
            .flatMap { $0 == .hidden ? nil : $0 } ?? .monochrome
        iconCameBack = true
    }

    /// The system's Reduce Motion, the only switch for the app's fallbacks
    /// since Show fewer animations went (docs/design/motion.md, question 143).
    var reducesMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// Settings › General › Squash › Squash done items: how long a
    /// finished row stays, struck through. After 5 minutes is the default;
    /// a choice that's gone reads as the nearest one left.
    var clearFinished: ClearFinished {
        didSet { defaults.set(clearFinished.rawValue, forKey: Key.clearFinished) }
    }

    /// Settings › General › Squash › Squash clipboard copies: how long a copy stays
    /// on the Clipboard tab, counted from when it was copied. After 5
    /// minutes by default, so copies nobody kept clear out on their own
    /// (docs/design/clipboard.md, Copies squash sooner); a choice already
    /// saved is kept.
    var squashCopies: ClearFinished {
        didSet { defaults.set(squashCopies.rawValue, forKey: Key.squashCopies) }
    }

    /// Settings › Clipboard: transforms whose chips are hidden. Services
    /// and hotkeys stay.
    var hiddenTransforms: Set<ClipTransform> {
        didSet { defaults.set(hiddenTransforms.map(\.rawValue).sorted(), forKey: Key.hiddenTransforms) }
    }

    /// Settings › Clipboard › Unindent by default: a copy with an indent
    /// to take out opens with Unindent on.
    var unindentByDefault: Bool {
        didSet { defaults.set(unindentByDefault, forKey: Key.unindentByDefault) }
    }

    /// Settings › Clipboard › Keep Images, on by default: image copies and
    /// files copied in Finder get tiles; off, only text is kept
    /// (docs/design/clipboard.md › Images, files and Save to Post, question 115).
    var keepImages: Bool {
        didSet { defaults.set(keepImages, forKey: Key.keepImages) }
    }

    /// Settings › Sites › Images: where Save to Post puts a site's images, by
    /// site, when it isn't what the site's own posts show (question 112).
    var imageFolders: [RootPath: String] {
        didSet { defaults.set(try? JSONEncoder().encode(imageFolders), forKey: Key.imageFolders) }
    }

    /// Settings › Clipboard › Keep copies while the panel is closed, off by
    /// default. It works only with Allow in Paste from Other Apps, since
    /// otherwise macOS would alert on every copy (docs/design/clipboard.md,
    /// Watching with the panel closed, decided).
    var keepCopiesClosed: Bool {
        didSet {
            defaults.set(keepCopiesClosed, forKey: Key.keepCopiesClosed)
            onKeepCopiesClosedChange?()
        }
    }
    var onKeepCopiesClosedChange: (() -> Void)?

    /// Settings › General › Projects › Latest copy: one line under the
    /// focus card (question 2; beside Quiet since question 145).
    var latestCopyInToday: Bool {
        didSet { defaults.set(latestCopyInToday, forKey: Key.latestCopyInToday) }
    }
    /// Settings › General › Projects › Draft in progress: the draft you
    /// changed last, as a line beside the latest copy (question 47).
    var draftInToday: Bool {
        didSet { defaults.set(draftInToday, forKey: Key.draftInToday) }
    }

    /// Settings › Clipboard › Unindent: the mode the chip starts in, Flush
    /// by default since terminal and editor copies are messy (question 4).
    var unindentMode: UnindentMode {
        didSet { defaults.set(unindentMode.rawValue, forKey: Key.unindentMode) }
    }

    /// Settings › Clipboard › Clean Link: the parameters it takes out of a
    /// copied link; `utm_*` matches any that start `utm_`.
    var linkParameters: [String] {
        didSet { defaults.set(linkParameters, forKey: Key.linkParameters) }
    }

    var newTasksFile: String {
        didSet { defaults.set(newTasksFile, forKey: Key.newTasksFile) }
    }

    /// The file name to write to, made safe: no folders climbing out.
    var newTasksName: String {
        let name = newTasksFile.trimmingCharacters(in: .whitespaces)
        let parts = name.split(separator: "/", omittingEmptySubsequences: false)
        guard !name.isEmpty, !name.hasPrefix("/"), !parts.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." })
        else { return Self.defaultNewTasksFile }
        return name
    }

    static let defaultNewTasksFile = "TODO.md"

    /// Settings › Tasks › Save references to: where Save as Reference keeps
    /// a project's saved clipboard items, in its top folder. Never read for
    /// tasks. Blank reads as the default.
    var referencesFile: String {
        didSet {
            defaults.set(referencesFile, forKey: Key.referencesFile)
            indexSettingsChanged()
        }
    }

    /// The file name to write to, made safe as `newTasksName` is.
    var referencesName: String {
        let name = referencesFile.trimmingCharacters(in: .whitespaces)
        let parts = name.split(separator: "/", omittingEmptySubsequences: false)
        guard !name.isEmpty, !name.hasPrefix("/"), !parts.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." })
        else { return IndexSettings.defaultReferenceFile }
        return name
    }

    /// Settings › Clipboard › All copies save to: the granted folder whose
    /// top holds All copies' reference file. Nil asks, when several are
    /// granted; with one, it's that one.
    var referencesFolder: RootID? {
        didSet { defaults.set(referencesFolder, forKey: Key.referencesFolder) }
    }

    var codeEditor: EditorSetting? {
        didSet { defaults.set(codeEditor?.rawValue, forKey: Key.codeEditor) }
    }

    /// Settings › Open In › Markdown editor; nil is the code editor.
    var markdownEditor: Editor? {
        didSet { defaults.set(markdownEditor?.rawValue, forKey: Key.markdownEditor) }
    }

    var vaultMarkdownInObsidian: Bool {
        didSet { defaults.set(vaultMarkdownInObsidian, forKey: Key.vaultMarkdownInObsidian) }
    }

    /// Settings › Open In › Project overrides: an editor per project or
    /// vault, by its folder's path, which comes first in the resolution order.
    var projectEditors: [String: Editor] {
        didSet { defaults.set(projectEditors.mapValues(\.rawValue), forKey: Key.projectEditors) }
    }

    /// Settings › Folders: a watched folder's name of the user's, by its
    /// RootID. Without one, a folder goes by its last path component.
    var folderNames: [String: String] {
        didSet { defaults.set(folderNames, forKey: Key.folderNames); indexSettingsChanged() }
    }

    /// Mirrors the login item's state, which System Settings can change too.
    private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled

    /// Told when anything the index reads changes.
    var onIndexSettingsChange: ((IndexSettings) -> Void)?

    /// Settings › General › Keep panel in front: Never, When docked (the
    /// default) or Always. Never lets a docked panel be covered like any
    /// window; Always keeps a let-go one over other apps' windows too.
    var keepInFront: KeepInFront {
        didSet {
            defaults.set(keepInFront.rawValue, forKey: Key.keepInFront)
            onPanelLevelChange?()
        }
    }

    var onPanelLevelChange: (() -> Void)?

    /// Settings › General › Dock to screen edges, on by default. Off, the
    /// panel never docks: a drop near an edge leaves it where it's let go,
    /// and Keep panel in front's When docked reads as Never.
    /// Settings › General › Panel › Reopen where you left it: at launch,
    /// the panel comes back shown or hidden, docked or floating, and where
    /// it was (question 74). Off by default.
    var reopenWhereLeft: Bool {
        didSet { defaults.set(reopenWhereLeft, forKey: Key.reopenWhereLeft) }
    }

    var dockToEdges: Bool {
        didSet {
            defaults.set(dockToEdges, forKey: Key.dockToEdges)
            onDockingChange?()
        }
    }

    var onDockingChange: (() -> Void)?

    /// Settings › General › Show in Dock and app switcher: a regular app,
    /// in the Dock and ⌘-Tab, with its own menu bar while it's in front.
    /// Off, it's the menu bar app it was. On by default for now, to learn
    /// from playtesting (docs/design/panel.md, App mode).
    var showInDock: Bool {
        didSet {
            defaults.set(showInDock, forKey: Key.showInDock)
            onShowInDockChange?(showInDock)
            checkMenuBarIcon()
        }
    }

    var onShowInDockChange: ((Bool) -> Void)?

    /// The one span Format offers.
    static let relativeSpan = 30

    var friendlyDate: FriendlyDate { FriendlyDate(style: dateStyle, relativeWithin: relativeWithin) }

    var indexSettings: IndexSettings {
        IndexSettings(globalIgnores: globalIgnores, honourGitignore: honourGitignore,
                      staleDays: staleDays, changelogProjects: changelogProjects,
                      ownership: ownership, referenceFile: referencesName, micrositesAreProjects: micrositesAreProjects,
                      notSites: notSites, draftNoteFields: draftNoteFields, wellKnownOff: wellKnownOff,
                      folderNames: folderNames)
    }

    private let defaults = UserDefaults.app

    /// Editor settings: kept by Reset Panel State…, cleared by `--reset-all`.
    static let editorKeys = [Key.codeEditor, Key.markdownEditor, Key.vaultMarkdownInObsidian, Key.projectEditors]
    /// Folder names: kept by Reset Panel State…, cleared by `--reset-all` with the folders.
    static let folderKeys = [Key.folderNames]

    private enum Key {
        static let appearance = "appearance"
        static let dateStyle = "dateStyle"
        static let relativeWithin = "relativeWithin"
        static let staleDays = "staleDays"
        static let snoozeFor = "snoozeFor"
        static let globalIgnores = "globalIgnores"
        static let honourGitignore = "honourGitignore"
        static let wellKnownOff = "wellKnownOff"
        static let micrositesAreProjects = "micrositesAreProjects"
        static let postsForSites = "postsForSites"
        /// Before 0.168.0, a switch: off reads as `.never`.
        static let openPreviewInBrowser = "openPreviewInBrowser"
        static let previewOpening = "previewOpening"
        static let suggestProjects = "suggestProjects"
        static let notSites = "notSites"
        static let previewCommand = "previewCommand"
        static let previewCommands = "previewCommands"
        static let previewConfigsAsked = "previewConfigsAsked"
        static let draftNoteFields = "draftNoteFields"
        static let newPostLayouts = "newPostLayouts"
        static let changelogProjects = "changelogProjects"
        static let ownership = "ownership"
        static let demoFollowed = "demoFollowed"
        static let demoCardClosed = "demoCardClosed"
        static let keepInFront = "keepInFront"
        static let dockToEdges = "dockToEdges"
        static let reopenWhereLeft = "panel.reopenWhereLeft"
        /// The switch it replaced (0.111.0), read once to carry it over.
        static let keepPanelInFront = "keepPanelInFront"
        static let showInDock = "showInDock"
        static let newTasksFile = "newTasksFile"
        static let clearFinished = "clearFinished"
        static let squashCopies = "clipboard.squashCopies"
        static let quietMode = "quietMode"
        static let menuBarDot = "menuBarDot"
        static let menuBarIcon = "menuBarIcon"
        static let menuBarIconShown = "menuBarIconShown"
        static let hiddenTransforms = "clipboard.hiddenTransforms"
        static let linkParameters = "clipboard.linkParameters"
        static let unindentByDefault = "clipboard.unindentByDefault"
        static let unindentMode = "clipboard.unindentMode"
        static let keepCopiesClosed = "clipboard.keepCopiesClosed"
        static let keepImages = "clipboard.keepImages"
        static let imageFolders = "imageFolders"
        static let latestCopyInToday = "clipboard.latestCopyInToday"
        static let draftInToday = "today.draftInProgress"
        static let referencesFile = "referencesFile"
        static let referencesFolder = "clipboard.referencesFolder"
        static let codeEditor = "codeEditor"
        static let markdownEditor = "markdownEditor"
        static let vaultMarkdownInObsidian = "vaultMarkdownInObsidian"
        static let projectEditors = "projectEditors"
        static let folderNames = "folderNames"
    }

    /// Settings cut in the pre-1.0 review (questions 138–144): their saved
    /// values are dropped, not carried over.
    private static let cutKeys = ["driftDays", "windowButtons", "panel.filterBarAtLaunch", "fewerAnimations",
                                  "clipboard.markdownStyles"]

    private init() {
        let defaults = UserDefaults.app
        for key in Self.cutKeys { defaults.removeObject(forKey: key) }
        appearance = defaults.string(forKey: Key.appearance).flatMap(Appearance.init(rawValue:)) ?? .system
        dateStyle = defaults.string(forKey: Key.dateStyle).flatMap(FriendlyDate.Style.init(rawValue:)) ?? .ordinal
        // Only 30 days or never since Relative dates folded into Format
        // (question 146): any other saved span reads as 30.
        let within = defaults.object(forKey: Key.relativeWithin) as? Int ?? Self.relativeSpan
        relativeWithin = within > 0 ? Self.relativeSpan : nil
        staleDays = defaults.object(forKey: Key.staleDays) as? Int ?? Health.defaultStaleDays
        snoozeFor = defaults.string(forKey: Key.snoozeFor).flatMap(SnoozeLength.init(rawValue:)) ?? .oneDay
        globalIgnores = defaults.stringArray(forKey: Key.globalIgnores) ?? IgnoreRules.defaultGlobal
        honourGitignore = defaults.object(forKey: Key.honourGitignore) as? Bool ?? true
        wellKnownOff = Set((defaults.stringArray(forKey: Key.wellKnownOff) ?? []).compactMap(WellKnownFile.init(rawValue:)))
        micrositesAreProjects = defaults.object(forKey: Key.micrositesAreProjects) as? Bool ?? true
        postsForSites = defaults.object(forKey: Key.postsForSites) as? Bool ?? true
        previewOpening = defaults.string(forKey: Key.previewOpening).flatMap(PreviewOpening.init(rawValue:))
            ?? (defaults.object(forKey: Key.openPreviewInBrowser) as? Bool == false ? .never : .background)
        suggestProjects = defaults.object(forKey: Key.suggestProjects) as? Bool ?? true
        notSites = defaults.stringArray(forKey: Key.notSites) ?? IndexSettings.defaultNotSites
        sharedHugoPreview = defaults.string(forKey: Key.previewCommand)
            .flatMap { $0.isEmpty || $0 == HugoServer.defaultCommand || HugoServer.oldDefaults.contains($0) ? nil : $0 }
        previewCommands = defaults.data(forKey: Key.previewCommands)
            .flatMap { try? JSONDecoder().decode([RootPath: String].self, from: $0) } ?? [:]
        previewConfigsAsked = defaults.stringArray(forKey: Key.previewConfigsAsked) ?? []
        newPostLayouts = defaults.data(forKey: Key.newPostLayouts)
            .flatMap { try? JSONDecoder().decode([RootPath: String].self, from: $0) } ?? [:]
        draftNoteFields = defaults.data(forKey: Key.draftNoteFields)
            .flatMap { try? JSONDecoder().decode([RootPath: String].self, from: $0) } ?? [:]
        changelogProjects = defaults.data(forKey: Key.changelogProjects)
            .flatMap { try? JSONDecoder().decode(Set<RootPath>.self, from: $0) } ?? []
        keepInFront = defaults.string(forKey: Key.keepInFront).flatMap(KeepInFront.init(rawValue:))
            ?? (defaults.object(forKey: Key.keepPanelInFront) as? Bool).map(KeepInFront.init(oldSwitch:)) ?? .whenDocked
        showInDock = defaults.object(forKey: Key.showInDock) as? Bool ?? true
        dockToEdges = defaults.object(forKey: Key.dockToEdges) as? Bool ?? true
        reopenWhereLeft = defaults.bool(forKey: Key.reopenWhereLeft)
        ownership = defaults.data(forKey: Key.ownership)
            .flatMap { try? JSONDecoder().decode([RootPath: Bool].self, from: $0) } ?? [:]
        demoFollowed = defaults.data(forKey: Key.demoFollowed)
            .flatMap { try? JSONDecoder().decode([DemoPick].self, from: $0) } ?? []
        demoCardClosed = defaults.object(forKey: Key.demoCardClosed) as? Date
        newTasksFile = defaults.string(forKey: Key.newTasksFile) ?? Self.defaultNewTasksFile
        quietMode = defaults.bool(forKey: Key.quietMode)
        #if DEBUG
        // `--quiet-mode`: on for this run, without saving it.
        if CommandLine.arguments.contains("--quiet-mode") { quietMode = true }
        #endif
        menuBarDot = defaults.object(forKey: Key.menuBarDot) as? Bool ?? true
        menuBarIcon = defaults.string(forKey: Key.menuBarIcon).flatMap(MenuBarIcon.init(rawValue:)) ?? .monochrome
        clearFinished = defaults.string(forKey: Key.clearFinished).flatMap(ClearFinished.init(saved:)) ?? .fiveMinutes
        squashCopies = defaults.string(forKey: Key.squashCopies).flatMap(ClearFinished.init(saved:)) ?? .fiveMinutes
        hiddenTransforms = Set((defaults.stringArray(forKey: Key.hiddenTransforms) ?? []).compactMap(ClipTransform.init(rawValue:)))
        linkParameters = defaults.stringArray(forKey: Key.linkParameters) ?? LinkCleaner.defaults
        unindentByDefault = defaults.object(forKey: Key.unindentByDefault) as? Bool ?? true
        unindentMode = defaults.string(forKey: Key.unindentMode).flatMap(UnindentMode.init(rawValue:)) ?? .flush
        keepCopiesClosed = defaults.bool(forKey: Key.keepCopiesClosed)
        keepImages = defaults.object(forKey: Key.keepImages) as? Bool ?? true
        imageFolders = defaults.data(forKey: Key.imageFolders)
            .flatMap { try? JSONDecoder().decode([RootPath: String].self, from: $0) } ?? [:]
        latestCopyInToday = defaults.object(forKey: Key.latestCopyInToday) as? Bool ?? true
        draftInToday = defaults.object(forKey: Key.draftInToday) as? Bool ?? true
        referencesFile = defaults.string(forKey: Key.referencesFile) ?? IndexSettings.defaultReferenceFile
        referencesFolder = defaults.string(forKey: Key.referencesFolder)
        codeEditor = defaults.string(forKey: Key.codeEditor).flatMap(EditorSetting.init(rawValue:))
        markdownEditor = defaults.string(forKey: Key.markdownEditor).flatMap(Editor.init(rawValue:))
        vaultMarkdownInObsidian = defaults.object(forKey: Key.vaultMarkdownInObsidian) as? Bool ?? true
        let stored = defaults.dictionary(forKey: Key.projectEditors) as? [String: String] ?? [:]
        projectEditors = stored.compactMapValues(Editor.init(rawValue:))
        folderNames = defaults.dictionary(forKey: Key.folderNames) as? [String: String] ?? [:]
    }

    func applyAppearance() {
        switch appearance {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    /// Registers or removes the login item. A refusal (an unsigned build,
    /// or one the user turned off in System Settings) leaves the switch
    /// showing what's true.
    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Launch at login: \(error)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func indexSettingsChanged() {
        onIndexSettingsChange?(indexSettings)
    }
}

/// A code editor choice: one of the profiles, or the system default.
enum EditorSetting: Hashable {
    case editor(Editor)
    case system

    init?(rawValue: String) {
        if rawValue == "system" { self = .system } else if let editor = Editor(rawValue: rawValue) { self = .editor(editor) } else { return nil }
    }

    var rawValue: String {
        switch self {
        case .editor(let editor): editor.rawValue
        case .system: "system"
        }
    }
}

/// Hands the panel the date format from Settings.
struct WithPreferences<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content.environment(\.friendlyDate, Preferences.shared.friendlyDate)
    }
}

extension UserDefaults {
    /// Where the app keeps its settings and panel state. A Debug run with
    /// `--store` keeps them apart as well as the index, so a test run, and
    /// its `--reset-all`, leave your own alone. UserDefaults is thread-safe.
    nonisolated(unsafe) static let app: UserDefaults = {
        #if DEBUG
        if CommandLine.arguments.contains("--store"),
           let test = UserDefaults(suiteName: "ca.space-command.SpaceCommand.test") {
            return test
        }
        #endif
        return .standard
    }()
}
