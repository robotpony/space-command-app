/// Which editor a file opens in, in the context it lives in rather than by
/// whatever app owns its type (docs/architecture.md, Opening files). First match
/// wins; the rules after it are the fallbacks, in order, if it can't open.
public struct EditorResolver: Sendable {
    /// The user's choices, from Settings and the files.
    public struct Choices: Sendable, Equatable {
        /// Set on the project, app-side.
        public var projectOverride: Editor?
        /// The root's `.spacecommand.toml` `editor`.
        public var rootEditor: Editor?
        /// Settings › Open In › Vault Markdown opens in Obsidian.
        public var vaultMarkdownInObsidian: Bool
        /// Settings › Open In › Code editor; nil is the system default.
        public var codeEditor: Editor?
        /// Settings › Open In › Markdown editor; nil is the code editor.
        public var markdownEditor: Editor?

        public init(projectOverride: Editor? = nil, rootEditor: Editor? = nil, vaultMarkdownInObsidian: Bool = true,
                    codeEditor: Editor? = nil, markdownEditor: Editor? = nil) {
            self.projectOverride = projectOverride
            self.rootEditor = rootEditor
            self.vaultMarkdownInObsidian = vaultMarkdownInObsidian
            self.codeEditor = codeEditor
            self.markdownEditor = markdownEditor
        }
    }

    /// Why an editor was chosen, shown with it ("detected from .vscode/").
    public enum Reason: Equatable, Sendable {
        case projectOverride
        case rootConfig
        case vault
        case appleProject(marker: String)
        case marker(String)
        case codeEditor
        case markdownEditor
        /// Opened by whatever app owns the file type.
        case systemDefault
    }

    public struct Choice: Equatable, Sendable {
        /// nil is the system default.
        public var editor: Editor?
        public var reason: Reason
    }

    public var choices: Choices
    /// Whether an editor's app is installed.
    public var installed: @Sendable (Editor) -> Bool

    public init(choices: Choices, installed: @escaping @Sendable (Editor) -> Bool) {
        self.choices = choices
        self.installed = installed
    }

    /// The editors to try for a file, best first, ending with the system
    /// default. `markers` holds the entries of each folder from the file's
    /// up to its root (`.obsidian`, `.vscode`, `App.xcodeproj`, …).
    public func resolve(path: String, markers: Set<String>) -> [Choice] {
        let markdown = Self.isMarkdown(path)
        var found: [Choice] = []
        func add(_ editor: Editor?, _ reason: Reason) {
            guard let editor, installed(editor), !found.contains(where: { $0.editor == editor }) else { return }
            found.append(Choice(editor: editor, reason: reason))
        }

        add(choices.projectOverride, .projectOverride)
        add(choices.rootEditor, .rootConfig)
        if markdown, choices.vaultMarkdownInObsidian, markers.contains(".obsidian") {
            add(.obsidian, .vault)
        }
        if Self.isAppleSource(path), let apple = markers.sorted().first(where: Self.isAppleMarker) {
            add(.xcode, .appleProject(marker: apple))
        }
        if markers.contains(".vscode") {
            // A fork the user picked stands in for VS Code.
            let family = choices.codeEditor.flatMap { $0.isVSCodeFamily ? $0 : nil } ?? .vscode
            add(family, .marker(".vscode"))
        }
        if markers.contains(".idea") {
            add(.jetbrains, .marker(".idea"))
        }
        if markdown { add(choices.markdownEditor, .markdownEditor) }
        add(choices.codeEditor, .codeEditor)
        found.append(Choice(editor: nil, reason: .systemDefault))
        return found
    }

    public static func isMarkdown(_ path: String) -> Bool {
        let ext = path.split(separator: ".").last.map { $0.lowercased() } ?? ""
        return path.contains(".") && ["md", "markdown", "mdown", "mkd"].contains(ext)
    }

    /// Source files Xcode is for. Everything else in an Apple project
    /// (Markdown, scripts, YAML, TOML, JSON) goes to the code editor.
    public static func isAppleSource(_ path: String) -> Bool {
        let ext = path.split(separator: "/").last?.split(separator: ".").last.map { $0.lowercased() } ?? ""
        return path.contains(".") && ["swift", "m", "h", "c", "cpp", "metal"].contains(ext)
    }

    static func isAppleMarker(_ name: String) -> Bool {
        name == "Package.swift" || name.hasSuffix(".xcodeproj") || name.hasSuffix(".xcworkspace")
    }
}
