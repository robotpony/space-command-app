import AppKit
import Carbon.HIToolbox
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The welcome, flow E (docs/design/settings.md, Onboarding, questions 67
/// and 72): on a launch with no folders, four short steps. Choose folders,
/// set the defaults before the scan, confirm the count, then keep it a key
/// away. Onboarding stays simple: Settings is where everything is set, and
/// the welcome links there rather than repeating it.
@MainActor @Observable
final class WelcomeFlow {
    enum Step: String, CaseIterable {
        case folders, defaults, count, key
    }

    enum TourOffer { case ask, added, declined }

    var step = Step.folders
    var folders: [URL] = []
    var tour = TourOffer.ask
    /// Where the tour goes: one of the chosen folders.
    var tourFolder: URL?
    var tourProblem: String?
    /// Review in Settings… opened Settings › Folders beside the welcome.
    var settingsOpened = false
    /// `--scanning` with `--welcome count`: the first scan's wait, drawn
    /// with the finished scan's counts, for `--snapshot`.
    var drawsScanning = false

    /// Past this, the count step says "That's a lot of projects".
    static let lot = 40

    func add(_ urls: [URL]) {
        let dirs = urls.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
        for url in dirs where !folders.contains(where: { $0.standardizedFileURL == url.standardizedFileURL }) {
            folders.append(url)
        }
    }

    func chooseFolders() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        // The app can't look around until something's granted, so it starts at home.
        panel.directoryURL = URL.homeDirectory
        panel.prompt = "Choose"
        panel.message = "Choose the folders you work in."
        #if DEBUG
        // --trace-windows: when the picker opens, each selection, and when
        // it closes, to find where a slow pick spends its time (BUGS.md).
        let tracer = CommandLine.arguments.contains("--trace-windows") ? PanelTracer() : nil
        panel.delegate = tracer
        NSLog("[windows] open panel: showing")
        defer { NSLog("[windows] open panel: closed") }
        #endif
        // Shown at launch, the welcome may be up without the app active, and
        // the picker then waits a long while on its first pick (BUGS.md).
        // One focus rule: the app is active before a picker opens.
        NSApp.activate()
        if panel.runModal() == .OK { add(panel.urls) }
    }
}

#if DEBUG
/// Logs an open panel's selections, with times, for `--trace-windows`. It
/// only watches: it never reads or checks what's picked.
private final class PanelTracer: NSObject, NSOpenSavePanelDelegate {
    func panelSelectionDidChange(_ sender: Any?) {
        NSLog("[windows] open panel: selection %@", (sender as? NSOpenPanel)?.url?.path ?? "none")
    }

    func panel(_ sender: Any, didChangeToDirectoryURL url: URL?) {
        NSLog("[windows] open panel: in %@", url?.path ?? "none")
    }
}
#endif

struct WelcomeView: View {
    let flow: WelcomeFlow
    let library: Library
    let showSettings: (SettingsTab) -> Void
    let finish: () -> Void
    /// The ✕ on every step, as Esc and ⌘W: closes the welcome, keeping
    /// what's done so far (T168).
    var close: () -> Void = {}
    @Bindable private var prefs = Preferences.shared
    @State private var dropping = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            StepDots(step: flow.step)
            // The mark leads every step, as it does About.
            AppMarkImage()
                .frame(width: 48, height: 48)
                .frame(maxWidth: .infinity)
            // Each step crossfades into the next (docs/design/motion.md, Onboarding).
            ZStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 14) {
                    switch flow.step {
                    case .folders: folders
                    case .defaults: defaults
                    case .count: count
                    case .key: key
                    }
                }
                .id(flow.step)
                .transition(.opacity)
            }
            .animation(Motion.fade, value: flow.step)
        }
        .padding(EdgeInsets(top: 24, leading: 24, bottom: 20, trailing: 24))
        .overlay(alignment: .topTrailing) {
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.dim)
                    .frame(width: 24, height: 24)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Close (Esc)")
            .accessibilityLabel("Close")
            .padding(10)
        }
        // Wider with its larger type, as Settings is.
        .frame(width: SettingsType.scaled(540))
        .font(WelcomeType.body())
        .controlSize(.large)
        .fixedSize(horizontal: false, vertical: true)
        .background(Palette.base)
        .tint(Palette.sage)
    }

    // MARK: Steps

    @ViewBuilder private var folders: some View {
        Title("Choose the folders you work in",
              sub: "Code, notes, and blogs. Space Command finds the projects, tasks, and ideas already in them.")
        if flow.folders.isEmpty {
            // Two ways in, through the same picker: the choice only frames it.
            HStack(alignment: .top, spacing: 10) {
                AddWay(symbol: "folder", title: "A folder of projects",
                       detail: "Like ~/projects. Every repo, vault, and site inside is added at once.",
                       action: flow.chooseFolders)
                AddWay(symbol: "square.stack", title: "Projects one at a time",
                       detail: "Only the folders you pick are read, so there's nothing to filter later.",
                       action: flow.chooseFolders)
            }
        }
        VStack(spacing: 8) {
            ForEach(flow.folders, id: \.self) { url in
                HStack {
                    Text(Self.abbreviated(url))
                        .font(WelcomeType.code())
                        .foregroundStyle(Palette.text)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button {
                        flow.folders.removeAll { $0 == url }
                    } label: {
                        Image(systemName: "minus.circle")
                            .frame(width: 24, height: 24)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Palette.dim)
                    .help("Remove")
                    .accessibilityLabel("Remove \(url.lastPathComponent)")
                }
            }
            Text(flow.folders.isEmpty ? "Or drop folders here" : "Drop more here")
                .font(WelcomeType.prose())
                .foregroundStyle(Palette.faint)
                .frame(maxWidth: .infinity, minHeight: flow.folders.isEmpty ? 44 : 30)
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(dropping ? Palette.sage : Palette.faint.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        }
        .dropDestination(for: URL.self) { urls, _ in
            flow.add(urls)
            return true
        } isTargeted: { dropping = $0 }
        Text("Read on this Mac. Nothing is written until you ask.")
            .font(WelcomeType.meta())
            .foregroundStyle(Palette.faint)
        Buttons {
            if !flow.folders.isEmpty {
                Button("Add Folder…", action: flow.chooseFolders)
            }
            Button("Continue") { flow.step = .defaults }
                .help("Go on to the defaults (Return)")
                .keyboardShortcut(.defaultAction)
                .disabled(flow.folders.isEmpty)
        }
    }

    @ViewBuilder private var defaults: some View {
        Title("How should it read them?",
              sub: "Defaults for everything it finds. Each one can be changed later in Settings.")
        Card {
            Switch("Show posts for sites", "Drafts and posts on the Posts tab.", isOn: $prefs.postsForSites)
            Switch("Suggest folders that look like projects", "A PLAN.md or numbered chapters; you say yes to each.",
                   isOn: $prefs.suggestProjects)
            Switch("Treat sites inside a project as projects", "A repo's docs/ site or blog, say.",
                   isOn: $prefs.micrositesAreProjects)
        }
        Self.clipboardNote
        Buttons {
            Button("Back") { flow.step = .folders }
                .help("Back to the folders")
            Button("Scan Folders") {
                // The defaults are already set, so the first scan reads with them.
                library.add(flow.folders, opening: false)
                flow.tourFolder = flow.tourFolder ?? flow.folders.first
                flow.step = .count
            }
            .help("Add the folders and read them (Return)")
            .keyboardShortcut(.defaultAction)
        }
    }

    @ViewBuilder private var count: some View {
        let roots = flow.folders.compactMap(root)
        let scanning = flow.drawsScanning || library.snapshot == nil || !library.adding.isEmpty
            || roots.count < flow.folders.count && library.problem == nil
        if scanning {
            Title("Reading your folders…", sub: "This takes a moment the first time.")
            // Each folder as its scan finishes, with its count: no counters ticking up.
            VStack(spacing: 0) {
                if !roots.isEmpty { found(roots) }
            }
            .animation(Motion.fade, value: roots.isEmpty)
            ScanTips(library: library)
            Buttons {
                Button("Back") { flow.step = .defaults }
                    .help("Back to the defaults")
                Button("Continue") {}.disabled(true)
                    .help("Waits for the scan to finish")
            }
        } else {
            let total = roots.reduce(0) { $0 + $1.projects }
            let lot = total > WelcomeFlow.lot
            let sites = (library.snapshot?.sites ?? []).count { site in roots.contains { $0.id == site.ref.root } }
            Title(lot ? "That's a lot of projects" : "Found \(Self.count(total, "project"))",
                  sub: lot ? "\(total) projects across \(Self.count(roots.count, "folder")), with \(Self.count(sites, "Hugo site")). "
                             + "Space Command handles that fine, but the lists will be long."
                           : "Ready when you are.")
            found(roots)
            if let problem = library.problem {
                Text(problem).font(WelcomeType.meta()).foregroundStyle(Palette.terracotta)
            }
            if lot {
                Note("To leave some out, review them in Settings › Folders, where each folder lists its projects. "
                     + "Quiet also folds away projects with no recent activity.")
            }
            tourOffer(hugo: sites > 0 && prefs.postsForSites)
            if flow.settingsOpened {
                Text("Settings › Folders opened beside this window.")
                    .font(WelcomeType.meta())
                    .foregroundStyle(Palette.faint)
            }
            Buttons {
                if lot {
                    Button("Review in Settings…") {
                        flow.settingsOpened = true
                        showSettings(.folders)
                    }
                        .help("Open Settings › Folders beside the welcome")
                }
                Button("Back") { flow.step = .defaults }
                    .help("Back to the defaults")
                Button(lot ? "Proceed" : "Continue") { flow.step = .key }
                    .help("Go on to the last step (Return)")
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    @ViewBuilder private var key: some View {
        let hotKeys = HotKeys.shared
        Title("Keep it a key away", sub: "A shortcut opens the panel from anywhere. ␣⌘ in the menu bar always works too.")
        Card {
            HStack {
                Text("Show the panel").font(WelcomeType.body()).foregroundStyle(Palette.text)
                Spacer()
                if hotKeys.shortcuts[.panel] == nil {
                    Button("Use ⌃⌥Space") { _ = hotKeys.set(.suggestedPanel, for: .panel) }
                        .help("Open the panel with ⌃⌥Space")
                        .buttonStyle(.plain)
                        .font(WelcomeType.control(.semibold))
                        .foregroundStyle(Palette.sage)
                        .frame(minHeight: 24)
                        .contentShape(.rect)
                }
                ShortcutRecorder(action: .panel)
            }
            HStack {
                Text("Menu bar icon").font(WelcomeType.body()).foregroundStyle(Palette.text)
                Spacer()
                // Hidden only with another way to the panel, as in Settings › Appearance.
                Picker("Menu bar icon", selection: $prefs.menuBarIcon) {
                    ForEach(Preferences.MenuBarIcon.allCases, id: \.self) { icon in
                        if icon != .hidden || prefs.hasOtherWayIn || prefs.menuBarIcon == .hidden {
                            Text(icon.title)
                        }
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
            }
            Switch("Show in Dock and app switcher", nil, isOn: $prefs.showInDock)
            Switch("Open at login", nil, isOn: Binding(get: { prefs.launchAtLogin }, set: { prefs.setLaunchAtLogin($0) }))
                .onAppear { prefs.refreshLaunchAtLogin() }
        }
        Buttons {
            Button("Back") { flow.step = .count }
                .help("Back to the count")
            Button("Open Space Command", action: finish)
                .help("Close the welcome and open the panel (Return)")
                .keyboardShortcut(.defaultAction)
        }
    }

    // MARK: The tour

    /// Offered once the count is known, never added on its own.
    @ViewBuilder private func tourOffer(hugo: Bool) -> some View {
        switch flow.tour {
        case .ask:
            VStack(alignment: .leading, spacing: 6) {
                Text(.suggestion("**Add a tour?** A small project with a few tasks to try things on"
                                 + (hugo ? ", and your Hugo site" : "") + ". Once they're done, it offers to remove itself.",
                                 bold: WelcomeType.prose(.semibold)))
                    .font(WelcomeType.prose())
                    .foregroundStyle(Palette.dim)
                HStack(spacing: 6) {
                    Text("In").font(WelcomeType.meta()).foregroundStyle(Palette.dim)
                    Menu {
                        ForEach(flow.folders, id: \.self) { url in
                            Button(Self.abbreviated(url)) { flow.tourFolder = url }
                        }
                    } label: {
                        Text((flow.tourFolder?.lastPathComponent ?? "") + "/\(Tour.folderName)/")
                            .font(WelcomeType.code(byMeta: true))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .menuStyle(.button)
                    .help(flow.tourFolder.map { Self.abbreviated($0) + "/\(Tour.folderName)/" } ?? "")
                    .frame(maxWidth: 320, alignment: .leading)
                    .fixedSize(horizontal: true, vertical: false)
                }
                if let problem = flow.tourProblem {
                    Text(problem).font(WelcomeType.meta()).foregroundStyle(Palette.terracotta)
                }
                ChoiceRow(choices: [Choice(title: "Not Now") { flow.tour = .declined },
                                    Choice(title: "Add Tour", help: "Add the tour to the chosen folder") { addTour(hugo: hugo) }])
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background {
                DashedCard(radius: 12)
                    .stroke(Palette.sage.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
        case .added:
            Text("Added \((flow.tourFolder.map(Self.abbreviated) ?? ""))/\(Tour.folderName)/")
                .font(WelcomeType.meta())
                .foregroundStyle(Palette.dim)
        case .declined:
            EmptyView()
        }
    }

    private func addTour(hugo: Bool) {
        guard let url = flow.tourFolder, let root = root(for: url) else { return }
        Task {
            if let problem = await Tour.shared.add(in: root.id, hugo: hugo) {
                flow.tourProblem = problem
            } else {
                flow.tour = .added
            }
        }
    }

    // MARK: Helpers

    private func root(for url: URL) -> Library.Root? {
        library.roots.first { $0.info.url.standardizedFileURL.path == url.standardizedFileURL.path }
    }

    /// The chosen folders scanned so far, each fading in as its scan
    /// finishes, with its projects and any vault wanting the plugin.
    private func found(_ roots: [Library.Root]) -> some View {
        Card {
            ForEach(roots) { root in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(Self.abbreviated(root.info.url))
                            .font(WelcomeType.code())
                            .foregroundStyle(Palette.text)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Text(Self.count(root.projects, "project"))
                            .font(WelcomeType.meta())
                            .foregroundStyle(Palette.dim)
                    }
                    if needsPlugin(root) {
                        HStack(spacing: 4) {
                            Text("Open notes at their line with Space Command for Obsidian.")
                                .font(WelcomeType.meta())
                                .foregroundStyle(Palette.dim)
                            Button("Get Plugin…") { NSWorkspace.shared.open(ObsidianLink.pluginPage) }
                                .help("Open the Space Command for Obsidian page")
                                .buttonStyle(.plain)
                                .font(WelcomeType.meta(.medium))
                                .foregroundStyle(Palette.sage)
                        }
                    }
                }
            }
        }
        .animation(Motion.fade, value: roots.map(\.id))
    }

    /// A vault in this folder whose Space Command plugin isn't there to open notes at their line.
    private func needsPlugin(_ root: Library.Root) -> Bool {
        (library.snapshot?.vaults ?? []).contains { vault in
            vault.root == root.id
                && Opener.plugin(in: vault.path.isEmpty ? root.info.url : root.info.url.appending(path: vault.path)) != .opensLines
        }
    }

    static let clipboardNote = Text(.suggestion("**Clipboard** The Clipboard tab reads what you copy only while the panel is open. "
                                                + "Settings can keep copies while it's closed.", bold: WelcomeType.prose(.semibold)))
        .font(WelcomeType.prose())
        .foregroundStyle(Palette.dim)

    nonisolated static func abbreviated(_ url: URL) -> String {
        #if DEBUG
        if let home = debugHome {
            let path = url.resolvingSymlinksInPath().path
            if path == home { return "~" }
            if path.hasPrefix(home + "/") { return "~" + path.dropFirst(home.count) }
        }
        #endif
        return (url.path as NSString).abbreviatingWithTildeInPath
    }

    #if DEBUG
    /// `--home <dir>`: paths under `<dir>` show as `~/…`, so a snapshot of a
    /// demo folder reads `~/projects` rather than its real path.
    nonisolated private static let debugHome: String? = {
        let args = CommandLine.arguments
        guard let flag = args.firstIndex(of: "--home"), flag + 1 < args.count else { return nil }
        let path = URL(filePath: args[flag + 1]).standardizedFileURL.resolvingSymlinksInPath().path
        return path.hasSuffix("/") && path.count > 1 ? String(path.dropLast()) : path
    }()
    #endif

    static func count(_ n: Int, _ noun: String) -> String {
        "\(n) \(noun)\(n == 1 ? "" : "s")"
    }
}

// MARK: Pieces

private struct StepDots: View {
    let step: WelcomeFlow.Step

    var body: some View {
        let all = WelcomeFlow.Step.allCases
        HStack(spacing: 6) {
            ForEach(all, id: \.self) { each in
                Circle()
                    .fill(each == step ? Palette.sage : Palette.faint.opacity(0.5))
                    .frame(width: 6, height: 6)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel("Step \((all.firstIndex(of: step) ?? 0) + 1) of \(all.count)")
    }
}

private struct Title: View {
    let title: String
    let sub: String

    init(_ title: String, sub: String) {
        self.title = title
        self.sub = sub
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(WelcomeType.title())
                .foregroundStyle(Palette.text)
            Text(sub)
                .font(WelcomeType.prose())
                .foregroundStyle(Palette.dim)
        }
    }
}

/// One way to add folders on the welcome's first step: the card is the
/// button, and opens the folder picker.
private struct AddWay: View {
    let symbol: String
    let title: String
    let detail: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: SettingsType.scaled(16), weight: .semibold))
                    .foregroundStyle(Palette.sage)
                    .frame(width: SettingsType.scaled(30), height: SettingsType.scaled(30))
                    .background(Palette.sage.opacity(0.16), in: RoundedRectangle(cornerRadius: 7))
                    .accessibilityHidden(true)
                Text(title)
                    .font(WelcomeType.prose(.semibold))
                    .foregroundStyle(Palette.text)
                Text(detail)
                    .font(WelcomeType.meta())
                    .foregroundStyle(Palette.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Palette.surface, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(hovering ? Palette.sage : Palette.edge))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityHint("Opens the folder picker")
    }
}

private struct Note: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(WelcomeType.meta())
            .foregroundStyle(Palette.dim)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.edge))
    }
}

private struct Switch: View {
    let title: String
    let detail: String?
    @Binding var isOn: Bool

    init(_ title: String, _ detail: String?, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        _isOn = isOn
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(WelcomeType.body()).foregroundStyle(Palette.text)
                if let detail {
                    Text(detail).font(WelcomeType.meta()).foregroundStyle(Palette.dim)
                }
            }
            Spacer()
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
    }
}

/// The step's buttons, trailing, the primary last.
/// The welcome's type: the panel's rounded face at Settings' sizes (14 pt
/// text, 12 pt notes), scaled from the system's body size as Settings' is,
/// so onboarding doesn't read small beside it.
private enum WelcomeType {
    static func title() -> Font { Typeface.ui(SettingsType.scaled(20), weight: .semibold) }
    static func body(_ weight: Font.Weight = .regular) -> Font { Typeface.ui(SettingsType.scaled(14), weight: weight) }
    static func prose(_ weight: Font.Weight = .regular) -> Font { Typeface.ui(SettingsType.scaled(14), weight: weight) }
    static func control(_ weight: Font.Weight = .medium) -> Font { Typeface.ui(SettingsType.scaled(13), weight: weight) }
    static func meta(_ weight: Font.Weight = .regular) -> Font { Typeface.ui(SettingsType.scaled(12), weight: weight) }
    static func code(byMeta: Bool = false, weight: Font.Weight = .regular) -> Font {
        Typeface.mono(SettingsType.scaled(byMeta ? 12 : 13), weight: weight)
    }
}

private struct Buttons<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 8) {
            Spacer()
            content
        }
        .padding(.top, 4)
    }
}

extension Shortcut {
    init(keyCode: UInt32, modifiers: UInt32, key: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.key = key
    }

    /// ⌃⌥Space, suggested for the panel: free on most Macs.
    static let suggestedPanel = Shortcut(keyCode: 49, modifiers: UInt32(controlKey | optionKey), key: "Space")
}

/// The first scan's wait: what's been read so far, and a tip every few
/// seconds about what the app does with it (PLAN.md, Phase 15).
private struct ScanTips: View {
    let library: Library
    @State private var tip = 0

    static let tipsPage = URL(string: "https://space-command.ca/help/tips/")!

    static let tips: [String] = [
        "Tag a line `#todo` and it's a task. `#idea` makes it an idea.",
        "`#focus` marks the one thing that matters most. It leads every view.",
        "A `PLAN.md` needs no tags: its checkboxes are tasks, phase by phase.",
        "`#p0` to `#p4` set priority. `#snooze` puts a task away until you want it.",
        "Ticking a task writes to its file: `[x]`, or `#todo` becomes `#todone`. ⌘Z takes it back.",
        "Tags in code blocks and `backticks` are never tasks.",
        "Quiet folds away projects with no recent activity.",
        "The Clipboard tab reformats what you copy: Markdown, clean links, unindented code.",
    ]

    var body: some View {
        VStack(spacing: 14) {
            TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                let counts = library.scanProgress ?? ScanProgress.Counts()
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(counts.folders == 0 ? "Starting…"
                         : "\(WelcomeView.count(counts.folders, "folder")) read · "
                           + "\(WelcomeView.count(counts.projects, "project")) so far")
                        .font(WelcomeType.meta())
                        .foregroundStyle(Palette.dim)
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity)
                // Room of its own, apart from the subtitle and the tip.
                .padding(.vertical, SettingsType.scaled(8))
            }
            // Built as the focus card is, in Amber, which reads warm, like a
            // tip; the bulb says what it is, so there's no label.
            HStack(spacing: 12) {
                Image(systemName: "lightbulb")
                    .font(.system(size: SettingsType.scaled(16), weight: .semibold))
                    .foregroundStyle(Palette.amber)
                    .frame(width: SettingsType.scaled(30), height: SettingsType.scaled(30))
                    .background(Palette.amber.opacity(0.16), in: RoundedRectangle(cornerRadius: 7))
                    .accessibilityHidden(true)
                // Every tip laid out unseen, so the card is as tall as the
                // longest and a long one wraps rather than being cut.
                ZStack(alignment: .leading) {
                    ForEach(Self.tips, id: \.self) { text in
                        Text(LocalizedStringKey(text)).hidden()
                    }
                    Text(LocalizedStringKey(Self.tips[tip]))
                        .foregroundStyle(Palette.text)
                        .id(tip)
                        .transition(.opacity)
                }
                .font(WelcomeType.prose())
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .background(Palette.raised, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.amber.opacity(0.7), lineWidth: 1.5))
            .shadow(color: Palette.amber.opacity(0.18), radius: 8)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("Tip: ").followed(by: Text(LocalizedStringKey(Self.tips[tip]))))
            // The help site's tips page, for more while it reads.
            Link("More tips", destination: Self.tipsPage)
                .help("Open the tips page on space-command.ca")
                .font(WelcomeType.meta(.medium))
                .foregroundStyle(Palette.sage)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, -6)
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(6))
                withAnimation(Motion.reduced ? nil : .easeInOut(duration: 0.4)) {
                    tip = (tip + 1) % Self.tips.count
                }
            }
        }
    }
}
