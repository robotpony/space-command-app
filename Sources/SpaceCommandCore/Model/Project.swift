import Foundation

/// A folder that was detected or promoted as a project.
public struct Project: Hashable, Sendable, Codable {
    /// Why the app thinks this folder is a project. Every reason is shown,
    /// so the inference stays visible.
    public enum Signal: String, Hashable, Sendable, Codable {
        /// A `.git` directory.
        case git
        /// A Hugo config (`hugo.*` or `config.*`, at the top or in `config/_default/`).
        case hugo
        /// Marked by the user, in the UI or the root's `.spacecommand.toml`.
        case promoted
        /// An Obsidian vault (`.obsidian/`).
        case vault
        /// A site of another kind inside a project, made a project of its
        /// own by "Treat sites inside a project as projects": Jekyll, Hexo,
        /// Eleventy or Astro by its config, or a folder you made a blog
        /// (docs/design/posts.md › The Sites settings cover every kind of site).
        case site
    }

    /// The name it shows under: the folder's, or the one the user gave it
    /// (`docs/design/projects.md`, Rename a project).
    public var name: String
    /// The folder's own name, whatever the project shows under.
    public var folderName: String
    /// Names it had before this one, which still find it. Its folder's own
    /// isn't among them: that always does.
    public var earlierNames: [String]
    /// Path relative to its root ("" for the root itself).
    public var path: String
    public var signals: Set<Signal>

    public init(name: String, path: String, signals: Set<Signal>, folderName: String? = nil, earlierNames: [String] = []) {
        self.name = name
        self.folderName = folderName ?? name
        self.earlierNames = earlierNames
        self.path = path
        self.signals = signals
    }

    public var isPromoted: Bool { signals.contains(.promoted) }
    public var isHugoSite: Bool { signals.contains(.hugo) }
    /// A vault and nothing else: not a repo, a site or a folder the user marked.
    public var isVaultOnly: Bool { signals == [.vault] }

    /// The tag that links to this project without asking: its name as a
    /// slug (`Space Command` and `space_command` both give `space-command`).
    public var tagSlug: String { Self.slug(name) }
    /// Every tag that links without asking: a renamed project's new one, and
    /// its folder's as an alias, since files are never rewritten.
    public var tagSlugs: Set<String> { [tagSlug, Self.slug(folderName)] }
    /// Tags from its earlier names, which link only when no project has that
    /// name or folder now.
    public var earlierSlugs: Set<String> { Set(earlierNames.map(Self.slug)) }
    /// Every name that finds it: this one, its folder's, then its earlier ones.
    public var allNames: [String] {
        var seen = Set<String>()
        return ([name, folderName] + earlierNames).filter { seen.insert($0.lowercased()).inserted }
    }
    /// Whether it shows under a name of the user's.
    public var isRenamed: Bool { name != folderName }

    /// Lowercased, with runs of spaces, underscores and dots as one `-`.
    public static func slug(_ text: String) -> String {
        var slug = ""
        var pendingDash = false
        for character in text.lowercased() {
            if character.isLetter || character.isNumber || character == "/" {
                if pendingDash, !slug.isEmpty { slug.append("-") }
                pendingDash = false
                slug.append(character)
            } else {
                pendingDash = true
            }
        }
        return slug
    }
}
