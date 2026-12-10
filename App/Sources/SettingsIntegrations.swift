import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import ServiceManagement
import SwiftUI

// MARK: Integrations

/// What Space Command works with beyond its own folders: built ones only,
/// and a way to ask for another (docs/design/settings.md, Integrations;
/// mock docs/design/mocks/settings-integrations.html). Hugo stays on Hugo
/// Sites.
struct IntegrationsSettings: View {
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
        let vaults = (library.snapshot?.vaults ?? []).compactMap { vault in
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
/// Learn More…, a link to its page, when it's current (question 176). With
/// no status, just Get….
struct IntegrationRow: View {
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
struct ClaudeCodeRow: View {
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
    static let offered = "0.3.5"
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
        var status: IntegrationStatus?
    }

    static func state() -> State {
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
    static let offered = [0, 11, 2]
    static let page = URL(string: "https://space-command.ca/help/vscode/")!
    static let folderPrefix = "space-command.space-command-"
    static let editors = [("VS Code", ".vscode/extensions"), ("Cursor", ".cursor/extensions"),
                          ("VSCodium", ".vscode-oss/extensions")]

    /// On, with "VS Code and Cursor" in the tooltip; Update available, with
    /// which need it; or Not installed.
    static func status() -> IntegrationStatus? {
        let home = getpwuid(getuid()).flatMap { $0.pointee.pw_dir.map { String(cString: $0) } } ?? NSHomeDirectory()
        var found: [(editor: String, version: [Int])] = []
        for (editor, folder) in editors {
            let names = DiskPeek.names(in: "\(home)/\(folder)")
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
