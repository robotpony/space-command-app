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
    }

    /// The folder's name, which is also what tags link by.
    public var name: String
    /// Path relative to its root ("" for the root itself).
    public var path: String
    public var signals: Set<Signal>

    public init(name: String, path: String, signals: Set<Signal>) {
        self.name = name
        self.path = path
        self.signals = signals
    }

    public var isPromoted: Bool { signals.contains(.promoted) }
    public var isHugoSite: Bool { signals.contains(.hugo) }
    /// A vault and nothing else: not a repo, a site or a folder the user marked.
    public var isVaultOnly: Bool { signals == [.vault] }

    /// The tag that links to this project without asking: its folder name as
    /// a slug (`Space Command` and `space_command` both give `space-command`).
    public var tagSlug: String { Self.slug(name) }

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
