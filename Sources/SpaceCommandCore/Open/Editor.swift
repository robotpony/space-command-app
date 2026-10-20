import Foundation

/// An editor Space Command knows how to open files in (docs/architecture.md,
/// Built-in editor profiles). Any other app is reached through Open with…,
/// which opens the file without a line.
public enum Editor: String, Sendable, CaseIterable, Codable {
    case vscode, cursor, windsurf, vscodium, zed, bbedit, nova, xcode
    case obsidian, iaWriter = "ia-writer", typora, markedit
    /// Whichever JetBrains IDE is installed, for projects with `.idea/`.
    case jetbrains

    public var name: String {
        switch self {
        case .vscode: "VS Code"
        case .cursor: "Cursor"
        case .windsurf: "Windsurf"
        case .vscodium: "VSCodium"
        case .zed: "Zed"
        case .bbedit: "BBEdit"
        case .nova: "Nova"
        case .xcode: "Xcode"
        case .obsidian: "Obsidian"
        case .iaWriter: "iA Writer"
        case .typora: "Typora"
        case .markedit: "MarkEdit"
        case .jetbrains: "JetBrains IDE"
        }
    }

    /// The app's bundle IDs, the first installed one wins.
    public var bundleIDs: [String] {
        switch self {
        case .vscode: ["com.microsoft.VSCode"]
        case .cursor: ["com.todesktop.230313mzl4w4u92"]
        case .windsurf: ["com.exafunction.windsurf"]
        case .vscodium: ["com.vscodium"]
        case .zed: ["dev.zed.Zed"]
        case .bbedit: ["com.barebones.bbedit"]
        case .nova: ["com.panic.Nova"]
        case .xcode: ["com.apple.dt.Xcode"]
        case .obsidian: ["md.obsidian"]
        case .iaWriter: ["pro.writer.mac"]
        case .typora: ["abnerworks.Typora"]
        case .markedit: ["app.cyan.markedit"]
        case .jetbrains: ["com.jetbrains.intellij", "com.jetbrains.intellij.ce", "com.jetbrains.WebStorm",
                          "com.jetbrains.pycharm", "com.jetbrains.pycharm.ce", "com.jetbrains.goland",
                          "com.jetbrains.rider", "com.jetbrains.CLion", "com.jetbrains.PhpStorm",
                          "com.jetbrains.rubymine", "com.jetbrains.rustrover"]
        }
    }

    /// Editors offered as the code editor in Settings, in the order the
    /// first installed one is detected.
    public static let codeEditors: [Editor] = [.vscode, .cursor, .zed, .windsurf, .vscodium, .nova, .bbedit, .xcode]
    /// Editors offered as the Markdown editor, besides the code editors.
    public static let markdownEditors: [Editor] = [.iaWriter, .typora, .markedit, .obsidian]

    /// The VS Code family, which a project's `.vscode/` points to.
    public var isVSCodeFamily: Bool { [.vscode, .cursor, .windsurf, .vscodium].contains(self) }

    /// How to open `path` at `line` (1-based), in order of preference: the
    /// opener tries each and falls back to the next when one can't run.
    public func launches(path: String, line: Int?, column: Int? = nil, cliAvailable: (String) -> Bool = { _ in false },
                         sandboxed: Bool = false) -> [Launch] {
        let at = line.map { ":\($0):\(column ?? 1)" } ?? ""
        let fileURL = URL(filePath: path)
        switch self {
        case .vscode, .cursor:
            let scheme = self == .vscode ? "vscode" : "cursor"
            return [.url(Self.url("\(scheme)://file", path: path, suffix: at)), .app]
        case .windsurf, .vscodium, .zed:
            let cli = switch self {
            case .windsurf: "windsurf"
            case .vscodium: "codium"
            default: "zed"
            }
            guard !sandboxed, line != nil, cliAvailable(cli) else { return [.app] }
            let target = path + at
            return [.cli(cli, self == .zed ? [target] : ["-g", target]), .app]
        case .bbedit:
            var parts = URLComponents(string: "x-bbedit://open")!
            parts.queryItems = [URLQueryItem(name: "url", value: fileURL.absoluteString)]
                + (line.map { [URLQueryItem(name: "line", value: "\($0)"), URLQueryItem(name: "column", value: "\(column ?? 1)")] } ?? [])
            return [parts.url.map(Launch.url), .app].compactMap(\.self)
        case .nova:
            var parts = URLComponents(string: "nova://open")!
            parts.queryItems = [URLQueryItem(name: "path", value: path)]
                + (line.map { [URLQueryItem(name: "line", value: "\($0):\(column ?? 1)")] } ?? [])
            return [parts.url.map(Launch.url), .app].compactMap(\.self)
        case .xcode:
            guard !sandboxed, let line else { return [.app] }
            return [.cli("/usr/bin/xed", ["-l", "\(line)", path]), .app]
        case .obsidian:
            // Obsidian takes the URL even when it can't open the file, so the
            // opener skips it for a file in no vault, for the app.
            var parts = URLComponents(string: "obsidian://open")!
            parts.queryItems = [URLQueryItem(name: "path", value: path)]
            return [parts.url.map(Launch.url), .app].compactMap(\.self)
        case .iaWriter, .typora, .markedit, .jetbrains:
            // iA Writer's URL scheme opens an empty document for a path
            // outside its library, so it's opened as an app.
            return [.app]
        }
    }

    /// `scheme://file/<path>:<line>:<col>`, with the path percent-encoded
    /// (spaces included) and its slashes kept.
    private static func url(_ base: String, path: String, suffix: String) -> URL {
        let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        return URL(string: base + encoded + suffix)!
    }
}

/// One way to open a file.
public enum Launch: Equatable, Sendable {
    /// Open this URL with whatever app owns its scheme.
    case url(URL)
    /// Run this command-line tool (a bare name is looked up on the login
    /// shell's `PATH`).
    case cli(String, [String])
    /// Open the file with the editor's app, without a line.
    case app
}
