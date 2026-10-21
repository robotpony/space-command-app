import AppKit
import SpaceCommandCore
import SpaceCommandIndex

/// Opens files in the editor that fits where they live (docs/architecture.md,
/// Opening files). Core decides which editor and how; this finds what's
/// installed, looks at the folders around the file, and launches.
@MainActor
final class Opener {
    private let library: Library
    private let prefs = Preferences.shared
    /// Command-line tools found on the login shell's `PATH`, by name.
    private var tools: [String: String] = [:]
    private let sandboxed = ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil

    init(library: Library) {
        self.library = library
        guard !sandboxed else { return }
        Task { tools = await Self.findTools(["zed", "codium", "windsurf"]) }
    }

    // MARK: Which editor

    /// The code editor in use: the one picked in Settings, or the first
    /// installed one, which Settings marks as detected.
    var codeEditor: Editor? {
        switch prefs.codeEditor {
        case .editor(let editor): editor
        case .system: nil
        case nil: Self.detectedCodeEditor
        }
    }

    nonisolated static var detectedCodeEditor: Editor? {
        Editor.codeEditors.first(where: isInstalled)
    }

    nonisolated static func isInstalled(_ editor: Editor) -> Bool {
        appURL(editor) != nil
    }

    nonisolated static func appURL(_ editor: Editor) -> URL? {
        editor.bundleIDs.lazy.compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.first
    }

    /// The editors to try for a file, best first, ending with the system default.
    func resolve(_ file: URL, root: URL?) -> [EditorResolver.Choice] {
        let rootConfig = root.flatMap { try? String(contentsOf: $0.appending(path: ".spacecommand.toml"), encoding: .utf8) }
            .map(RootConfig.init(toml:))
        let choices = EditorResolver.Choices(projectOverride: projectFolder(of: file).flatMap { prefs.projectEditors[$0] },
                                             rootEditor: rootConfig?.editor,
                                             vaultMarkdownInObsidian: prefs.vaultMarkdownInObsidian,
                                             codeEditor: codeEditor, markdownEditor: prefs.markdownEditor)
        let resolver = EditorResolver(choices: choices, installed: Self.isInstalled)
        return resolver.resolve(path: file.path, markers: Self.markers(around: file, root: root))
    }

    /// The editors to try for a project's folder: its override, the root's
    /// editor, its own `.vscode` or `.idea`, then the code editor.
    func resolve(folder: URL, root: URL?) -> [EditorResolver.Choice] {
        // A name inside the folder, so the folder's own entries count as markers.
        resolve(folder.appending(path: ".spacecommand-folder"), root: root)
    }

    func open(folder: URL, root: URL?) {
        let choices = resolve(folder: folder, root: root)
        Task {
            for choice in choices where await launch(choice.editor, file: folder, line: nil) {
                return
            }
        }
    }

    /// "Open in Obsidian", for the button that opens a file.
    func title(for file: URL, root: URL?) -> String {
        guard let editor = resolve(file, root: root).first?.editor else { return "Open" }
        return "Open in \(editor.name)"
    }

    // MARK: Opening

    /// Opens a file in a granted folder, at a line (1-based) when the editor
    /// can. `anchor` is the item's text and heading, which the Obsidian
    /// plugin lands by when the line has moved.
    func open(_ file: RootPath, line: Int? = nil, anchor: Anchor? = nil) {
        guard let root = library.url(of: file.root) else { return }
        open(root.appending(path: file.path), root: root, line: line, anchor: anchor)
    }

    func open(_ file: URL, root: URL?, line: Int? = nil, anchor: Anchor? = nil) {
        let choices = resolve(file, root: root)
        Task {
            for choice in choices {
                if choice.editor == .obsidian {
                    // The plugin's URL opens at the line, where the vault's
                    // plugin knows it; otherwise `obsidian://open`, then the
                    // app, with a hint about the plugin (BUGS.md, 0.76.1).
                    let vault = Self.vault(of: file)
                    if let vault, Self.plugin(in: vault) == .opensLines,
                       NSWorkspace.shared.open(Self.pluginURL(for: file, in: vault, line: line, anchor: anchor)) { return }
                    ObsidianHint.shared.offer()
                    // Obsidian takes `obsidian://open` for a file in no vault
                    // it knows, and shows an error, so that goes to the app.
                    if await launch(.obsidian, file: file, line: line, urls: vault != nil) { return }
                    continue
                }
                if await launch(choice.editor, file: file, line: line) { return }
            }
        }
    }

    /// The vault a file is in: the nearest folder above it holding `.obsidian`.
    nonisolated static func vault(of file: URL) -> URL? {
        var folder = file.deletingLastPathComponent()
        while folder.path != "/" {
            if FileManager.default.fileExists(atPath: folder.appending(path: ".obsidian").path) { return folder }
            folder = folder.deletingLastPathComponent()
        }
        return nil
    }

    /// `obsidian://space-command` for a note in `vault`, which the plugin
    /// opens at the line (docs/design/obsidian-command.md, The two URLs).
    /// `path` is absolute: Obsidian picks the vault from any URL's `path`
    /// (the longest vault folder above it) and never reads `vault` then,
    /// so a vault-relative one found no vault (0.93.2).
    nonisolated static func pluginURL(for file: URL, in vault: URL, line: Int?, anchor: Anchor?) -> URL {
        ObsidianLink.open(vault: vault.lastPathComponent, path: file.standardizedFileURL.path, line: line,
                          text: anchor?.text, heading: anchor?.heading)
    }

    /// A vault's Space Command plugin, as far as opening goes.
    enum Plugin: Equatable {
        /// Not installed, or not on.
        case missing
        /// On, but from before it learned `obsidian://space-command`.
        case outdated
        case opensLines
    }

    /// Read-only: on in `community-plugins.json`, with a `manifest.json`
    /// whose version says whether it takes the plugin URL.
    nonisolated static func plugin(in vault: URL) -> Plugin {
        let config = vault.appending(path: ".obsidian")
        guard let data = try? Data(contentsOf: config.appending(path: "community-plugins.json")),
              let on = try? JSONDecoder().decode([String].self, from: data) else { return .missing }
        struct Manifest: Decodable { var version: String }
        var found = Plugin.missing
        for id in ObsidianLink.pluginIDs where on.contains(id) {
            guard let data = try? Data(contentsOf: config.appending(path: "plugins/\(id)/manifest.json")) else { continue }
            let version = (try? JSONDecoder().decode(Manifest.self, from: data))?.version ?? ""
            if ObsidianLink.pluginOpensLines(id: id, version: version) { return .opensLines }
            found = .outdated
        }
        return found
    }

    /// Open with… another app, which opens the file without a line.
    func open(_ file: URL, with app: URL) {
        NSWorkspace.shared.open([file], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }

    /// The apps that can open a file, for Open with…: the default first,
    /// then the rest A–Z by name, as the Finder lists them.
    func apps(for file: URL) -> [URL] {
        let all = NSWorkspace.shared.urlsForApplications(toOpen: file)
        let preferred = NSWorkspace.shared.urlForApplication(toOpen: file)
        let others = all.filter { $0 != preferred }.sorted {
            FileManager.default.displayName(atPath: $0.path)
                .localizedCaseInsensitiveCompare(FileManager.default.displayName(atPath: $1.path)) == .orderedAscending
        }
        return (preferred.map { [$0] } ?? []) + others
    }

    /// Tries each way the editor opens a file, stopping at the first that
    /// works; without `urls`, its URL schemes are passed over.
    private func launch(_ editor: Editor?, file: URL, line: Int?, urls: Bool = true) async -> Bool {
        guard let editor else { return NSWorkspace.shared.open(file) }
        let launches = editor.launches(path: file.path, line: line, cliAvailable: { [tools] in tools[$0] != nil },
                                       sandboxed: sandboxed)
        for launch in launches {
            switch launch {
            case .url(let url):
                if urls, NSWorkspace.shared.open(url) { return true }
            case .cli(let tool, let arguments):
                if let path = tool.hasPrefix("/") ? tool : tools[tool],
                   await Self.run(path, arguments) { return true }
            case .app:
                guard let app = Self.appURL(editor) else { continue }
                if (try? await NSWorkspace.shared.open([file], withApplicationAt: app,
                                                       configuration: NSWorkspace.OpenConfiguration())) != nil {
                    return true
                }
            }
        }
        return false
    }

    // MARK: Looking around

    /// The folder of the project or vault a file belongs to, for its
    /// override: the deepest project holding it, else the deepest vault.
    func projectFolder(of file: URL) -> String? {
        let path = file.standardizedFileURL.path
        guard let snapshot = library.snapshot,
              let root = library.roots.first(where: { path.hasPrefix($0.info.url.standardizedFileURL.path + "/") }) else {
            return nil
        }
        let top = root.info.url.standardizedFileURL.path
        let relative = RootPath(root: root.id, path: String(path.dropFirst(top.count + 1)))
        let owner = snapshot.project(containing: relative)
            ?? snapshot.vaults.filter { $0.contains(relative) }.max { $0.path.count < $1.path.count }
        return owner.map { library.folder(of: $0) }
    }


    /// What the folders from the file's own up to its root hold, as far as
    /// choosing an editor goes. The home folder never counts: its `.vscode`
    /// and `.idea` are the editors' own settings, not a project's.
    static func markers(around file: URL, root: URL?) -> Set<String> {
        var found: Set<String> = []
        var folder = file.deletingLastPathComponent().standardizedFileURL
        let top = root?.standardizedFileURL.path ?? "/"
        let home = URL.homeDirectory.standardizedFileURL.path
        while folder.path != home, folder.path != "/" {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            found.formUnion(names.filter(isMarker))
            if folder.path == top || !folder.path.hasPrefix(top) { break }
            folder = folder.deletingLastPathComponent()
        }
        return found
    }

    private static func isMarker(_ name: String) -> Bool {
        [".obsidian", ".vscode", ".idea", "Package.swift"].contains(name)
            || name.hasSuffix(".xcodeproj") || name.hasSuffix(".xcworkspace")
    }

    /// Asks the login shell where each tool is, once, since an app started
    /// from the Dock or at login doesn't get the user's `PATH`.
    private nonisolated static func findTools(_ names: [String]) async -> [String: String] {
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        let output = await capture(shell, ["-l", "-c", "command -v " + names.joined(separator: " ")])
        var found: [String: String] = [:]
        for line in output.split(separator: "\n") where line.hasPrefix("/") {
            let path = String(line)
            found[URL(filePath: path).lastPathComponent] = path
        }
        return found
    }

    private nonisolated static func run(_ path: String, _ arguments: [String]) async -> Bool {
        await withCheckedContinuation { done in
            let process = Process()
            process.executableURL = URL(filePath: path)
            process.arguments = arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            process.terminationHandler = { done.resume(returning: $0.terminationStatus == 0) }
            do { try process.run() } catch { done.resume(returning: false) }
        }
    }

    private nonisolated static func capture(_ path: String, _ arguments: [String]) async -> String {
        await withCheckedContinuation { done in
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(filePath: path)
            process.arguments = arguments
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            process.terminationHandler = { _ in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                done.resume(returning: String(decoding: data, as: UTF8.self))
            }
            do { try process.run() } catch { done.resume(returning: "") }
        }
    }
}

/// The one-time hint after a note opened in Obsidian without the plugin
/// that opens it at its line: suggest installing or updating it, until
/// it's dismissed (BUGS.md, 0.76.1). Nothing is installed from here.
@MainActor @Observable
final class ObsidianHint {
    static let shared = ObsidianHint()
    static let key = "obsidianHintDone"

    /// On screen: offered since launch, and not yet dismissed.
    private(set) var showing = false

    private var done: Bool { UserDefaults.app.bool(forKey: Self.key) }

    private init() {
        #if DEBUG
        // --obsidian-hint shows it at launch, for --snapshot.
        showing = CommandLine.arguments.contains("--obsidian-hint")
        #endif
    }

    func offer() {
        if !done { showing = true }
    }

    /// Get Plugin opens its page; either choice puts the hint away for good.
    func dismiss(getting: Bool) {
        UserDefaults.app.set(true, forKey: Self.key)
        showing = false
        if getting { NSWorkspace.shared.open(ObsidianLink.pluginPage) }
    }
}
