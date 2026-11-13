import Foundation
import SpaceCommandCore

/// The global settings the index reads. They live in the app's Settings
/// window; the index is handed a copy.
public struct IndexSettings: Sendable, Equatable {
    /// Settings › Advanced › Ignored in every folder.
    public var globalIgnores: [String]
    /// Settings › Advanced › Honour `.gitignore`.
    public var honourGitignore: Bool
    /// Settings › General › Health: projects go stale after this many quiet days.
    public var staleDays: Int
    /// Projects whose changelogs are read for tagged lines, turned on in
    /// their ⓘ. Changelogs elsewhere aren't task sources.
    public var changelogProjects: Set<RootPath>
    /// Nested repos the user called theirs (true) or someone else's (false)
    /// in the ⓘ, over what the app works out.
    public var ownership: [RootPath: Bool]
    /// Settings › Tasks › Save references to: each project's saved
    /// clipboard items. Never read for tasks, like a changelog.
    public var referenceFile: String
    /// Settings › Hugo Sites › Treat Hugo sites inside a project as
    /// projects: a Hugo site inside a project (a `docs/` site) is a project
    /// of its own, without the suggestion. Off here; the app's switch is on
    /// by default (question 141).
    public var micrositesAreProjects: Bool
    /// Settings › Folders › Not sites: folders whose Hugo sites are
    /// fixtures (a theme's `exampleSite`, its test sites), which stay sites
    /// inside their project even with microsites as projects. A root's
    /// `.spacecommand.toml` adds its own (`not_sites`).
    public var notSites: [String]
    /// A site's ⓘ › Draft note: the front-matter key its drafts' notes come
    /// from, by site, where it isn't `working_on`.
    public var draftNoteFields: [RootPath: String]
    /// Settings › Tasks › Task files: well-known files turned off, read as
    /// tagged lines like any other note.
    public var wellKnownOff: Set<WellKnownFile>
    /// Watched folders' names of the user's, by root (Settings › Folders'
    /// Rename…). A folder without one goes by its last path component.
    public var folderNames: [RootID: String]

    public static let defaultReferenceFile = "REFERENCE.md"
    public static let defaultNotSites = ["exampleSite", "tests/", "test/", "testdata/", "fixtures/", "themes/*/"]

    public init(globalIgnores: [String] = IgnoreRules.defaultGlobal, honourGitignore: Bool = true,
                staleDays: Int = Health.defaultStaleDays,
                changelogProjects: Set<RootPath> = [], ownership: [RootPath: Bool] = [:],
                referenceFile: String = IndexSettings.defaultReferenceFile, micrositesAreProjects: Bool = false,
                notSites: [String] = IndexSettings.defaultNotSites, draftNoteFields: [RootPath: String] = [:],
                wellKnownOff: Set<WellKnownFile> = [], folderNames: [RootID: String] = [:]) {
        self.globalIgnores = globalIgnores
        self.honourGitignore = honourGitignore
        self.staleDays = staleDays
        self.changelogProjects = changelogProjects
        self.ownership = ownership
        self.referenceFile = referenceFile
        self.micrositesAreProjects = micrositesAreProjects
        self.notSites = notSites
        self.draftNoteFields = draftNoteFields
        self.wellKnownOff = wellKnownOff
        self.folderNames = folderNames
    }

    /// Whether `path` is a project's reference file, which holds no tasks.
    public func isReferenceFile(_ path: String) -> Bool {
        (path as NSString).lastPathComponent.caseInsensitiveCompare(referenceFile) == .orderedSame
    }

    /// Whether a changelog at this path is read for tagged lines.
    public func readsChangelog(_ file: RootPath) -> Bool {
        changelogProjects.contains { $0.contains(file) }
    }
}

/// A granted root's identity. Stable across renames and moves of the folder,
/// since the bookmark follows it.
public typealias RootID = String

/// A project, a file or a folder, named by its root and its path in it.
public struct RootPath: Hashable, Sendable, Codable, Comparable {
    public var root: RootID
    /// Root-relative, "" for the root itself.
    public var path: String

    public init(root: RootID, path: String) {
        self.root = root
        self.path = path
    }

    public static func < (a: RootPath, b: RootPath) -> Bool {
        (a.root, a.path) < (b.root, b.path)
    }

    /// True when `other` is this folder or somewhere inside it.
    public func contains(_ other: RootPath) -> Bool {
        root == other.root && (path.isEmpty || other.path == path || other.path.hasPrefix(path + "/"))
    }
}
