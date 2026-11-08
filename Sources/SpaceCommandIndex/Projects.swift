import Foundation
import SpaceCommandCore

/// Project detection and suggestions, from what the scanner recorded about
/// each folder. Detection follows conventions; promotion is the user's;
/// anything else is only ever a suggestion.
enum ProjectDetector {
    static let hugoConfigs: Set<String> = ["hugo.toml", "hugo.yaml", "hugo.yml", "hugo.json"]
    static let legacyConfigs: Set<String> = ["config.toml", "config.yaml", "config.yml", "config.json"]
    static let hugoFolders: Set<String> = ["content", "archetypes", "themes"]

    /// Hugo's config folder, whose files configure the folder above `config/`.
    static let configFolder = "config/_default"

    /// The signals a folder carries. `config.*` is common outside Hugo, so
    /// at the top it counts only with a Hugo folder beside it; in the config
    /// folder (`configFolder`), either name counts.
    static func signals(markers: [String], configFolder: [String] = []) -> Set<Project.Signal> {
        let markers = Set(markers)
        var signals: Set<Project.Signal> = []
        if markers.contains(".git") { signals.insert(.git) }
        if markers.contains(".obsidian") { signals.insert(.vault) }
        if !markers.isDisjoint(with: hugoConfigs)
            || (!markers.isDisjoint(with: legacyConfigs) && !markers.isDisjoint(with: hugoFolders))
            || !Set(configFolder).isDisjoint(with: hugoConfigs.union(legacyConfigs)) {
            signals.insert(.hugo)
        }
        return signals
    }

    static func markersByFolder(_ folders: [FolderRecord]) -> [String: [String]] {
        Dictionary(folders.map { ($0.path, $0.markers) }, uniquingKeysWith: { first, _ in first })
    }

    /// A folder's signals, its config folder's included (`markers` holds
    /// every folder's, by path).
    static func signals(of path: String, in markers: [String: [String]]) -> Set<Project.Signal> {
        let own = markers[path] ?? []
        if isConfigFolder(path) { return signals(markers: own.filter { $0 == ".git" }) }
        return signals(markers: own, configFolder: markers[path.isEmpty ? configFolder : path + "/" + configFolder] ?? [])
    }

    /// True for one of a site's config folders (`config/_default`, or an
    /// environment's, `config/production`), which isn't a site of its own.
    static func isConfigFolder(_ path: String) -> Bool {
        let parts = path.split(separator: "/")
        return parts.count >= 2 && parts[parts.count - 2] == "config"
    }

    /// - Parameters:
    ///   - promoted: folders the user marked, from the UI and the root's `.spacecommand.toml`.
    ///   - microsites: a site inside a project is a project too, without
    ///     the suggestion (Settings › Sites › Treat sites inside a project
    ///     as projects): a Hugo site by its signal, any other by `sites`.
    ///   - sites: the root's other sites' folders (Jekyll, Hexo, Eleventy,
    ///     Astro, and blogs), which count only inside a project.
    ///   - notSites: with `microsites`, the folders whose sites are fixtures
    ///     and stay inside their project (`isFixture`).
    /// - Returns: the projects, nested repos included, and the other folders
    ///   detected inside one of them (a docs site inside a repo), which
    ///   aren't projects by themselves and are only suggested, unless
    ///   promoted. Each maps to the project it's in. `fixtures` are the
    ///   sites `notSites` kept from being projects, by the project they're
    ///   in; they aren't suggested, and Settings › Advanced › Hidden lists them.
    static func detect(folders: [FolderRecord], promoted: Set<String>, rootName: String,
                       microsites: Bool = false, notSites: [String] = [], sites: Set<String> = [])
        -> (projects: [Project], nested: [String: String], fixtures: [String: String]) {
        var projects: [Project] = []
        var nested: [String: String] = [:]
        var fixtures: [String: String] = [:]
        let notSites = microsites ? notSiteGlobs(notSites) : []
        let markers = markersByFolder(folders)
        for folder in folders.sorted(by: { $0.path < $1.path }) {
            var signals = signals(of: folder.path, in: markers)
            if promoted.contains(folder.path) { signals.insert(.promoted) }
            let otherSite = microsites && sites.contains(folder.path)
            guard !signals.isEmpty || otherSite else { continue }
            // A repo inside a project (a submodule, a theme's clone) is a
            // project of its own; a vault inside one stays part of it; anything
            // else inside one is only suggested.
            if !signals.contains(.promoted), !signals.contains(.git),
               let outer = projects.last(where: { contains($0.path, folder.path) }) {
                if microsites, signals.contains(.hugo) || otherSite {
                    guard isFixture(folder.path, inside: outer.path, globs: notSites) else {
                        projects.append(Project(name: (folder.path as NSString).lastPathComponent,
                                                path: folder.path, signals: otherSite ? signals.union([.site]) : signals))
                        continue
                    }
                    fixtures[folder.path] = outer.path
                } else if signals != [.vault] {
                    nested[folder.path] = outer.path
                }
                continue
            }
            // Another kind of site is only counted inside a project.
            guard !signals.isEmpty else { continue }
            let name = folder.path.isEmpty ? rootName : (folder.path as NSString).lastPathComponent
            projects.append(Project(name: name, path: folder.path, signals: signals))
        }
        return (projects, nested, fixtures)
    }

    /// Whether the site at `path` is a fixture: it, or a folder above it
    /// inside the project at `outer`, matches a Not sites entry. An entry
    /// names a folder (a trailing `/` is optional) at any depth: `tests/`
    /// is any folder named tests, `themes/*/` any folder in a `themes/`.
    static func isFixture(_ path: String, inside outer: String, notSites: [String]) -> Bool {
        isFixture(path, inside: outer, globs: notSiteGlobs(notSites))
    }

    static func isFixture(_ path: String, inside outer: String, globs: [Glob]) -> Bool {
        let inside = outer.isEmpty ? path : String(path.dropFirst(outer.count + 1))
        let parts = inside.split(separator: "/")
        return parts.indices.contains { end in
            let folder = parts[...end].joined(separator: "/")
            return globs.contains { $0.matches(folder) }
        }
    }

    /// Not sites entries as globs: a name matches a folder of that name, a
    /// path matches at any depth.
    static func notSiteGlobs(_ entries: [String]) -> [Glob] {
        entries.compactMap { entry in
            var text = Substring(entry.trimmingCharacters(in: .whitespaces))
            while text.hasPrefix("/") { text = text.dropFirst() }
            while text.hasSuffix("/") { text = text.dropLast() }
            guard !text.isEmpty else { return nil }
            return Glob(text.contains("/") ? "**/" + text : String(text))
        }
    }

    static func contains(_ folder: String, _ other: String) -> Bool {
        folder.isEmpty ? !other.isEmpty : other.hasPrefix(folder + "/")
    }

    /// Folders with project signals that aren't projects and aren't inside
    /// one: a `PLAN.md`, three or more numbered chapters, or a note whose
    /// front-matter has a `project:` key.
    static func suggestions(root: RootID, folders: [FolderRecord], files: [FileRecord],
                            projects: [RootPath], nested: [String: String] = [:]) -> [ProjectSuggestion] {
        func insideProject(_ folder: String) -> Bool {
            projects.contains { $0.contains(RootPath(root: root, path: folder)) }
        }
        var reasons: [String: [ProjectSuggestion.Reason]] = [:]
        for (folder, outer) in nested {
            reasons[folder, default: []].append(.nested(inside: outer))
        }
        for folder in folders where !insideProject(folder.path) {
            if folder.markers.contains(where: { $0.caseInsensitiveCompare("PLAN.md") == .orderedSame }) {
                reasons[folder.path, default: []].append(.planFile)
            }
            if folder.chapterFiles >= 3 {
                reasons[folder.path, default: []].append(.chapterFiles(folder.chapterFiles))
            }
        }
        for file in files where file.declaresProject {
            let folder = (file.path as NSString).deletingLastPathComponent
            guard !insideProject(folder) else { continue }
            reasons[folder, default: []].append(.projectNote(file.path))
        }
        return reasons.map { folder, reasons in
            ProjectSuggestion(folder: RootPath(root: root, path: folder), reasons: reasons)
        }.sorted { $0.folder < $1.folder }
    }
}

/// "Treat as project?": a folder that looks like a project but wasn't
/// detected. Shown once, until the user promotes it or says Not Now.
public struct ProjectSuggestion: Hashable, Sendable {
    public enum Reason: Hashable, Sendable {
        case planFile
        case chapterFiles(Int)
        /// A note whose front-matter has `project:`.
        case projectNote(String)
        /// A repo or Hugo site inside another project (a theme inside a site).
        case nested(inside: String)
    }

    public var folder: RootPath
    public var reasons: [Reason]

    static let dismissalKind = "treatAsProject"
}

/// How a project or category tag reaches a project.
/// A project's name of the user's (nil: its folder's) and its earlier names.
public struct ProjectNameState: Equatable, Sendable {
    public var name: String?
    public var earlierNames: [String]
}

/// What a rename's card says about a typed name, as it's typed.
public struct ProjectNameCheck: Equatable, Sendable {
    public var canRename: Bool
    /// The note in Amber: a name refused, or one with a consequence.
    public var warns: Bool
    public var note: String

    /// - Parameter reserved: lowercased names the panel's own scopes use.
    public init(_ typed: String, for project: Project, others: [Project], reserved: Set<String>) {
        let name = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = name.lowercased()
        let slug = Project.slug(name)
        let unchanged = "The folder and files don't change."
        (canRename, warns, note) = (true, false, "")
        if name.isEmpty {
            (canRename, note) = (false, "Type a name.")
        } else if reserved.contains(lower) {
            (canRename, warns, note) = (false, true, "\(name) is a name the panel already uses. Choose another.")
        } else if name == project.name {
            canRename = false
        } else if name == project.folderName {
            note = "Shows under its folder's name again. Its earlier names still find it."
        } else if project.isVaultOnly {
            note = unchanged
        } else if let clash = others.first(where: { !$0.isVaultOnly && $0.tagSlugs.contains(slug) }) {
            (warns, note) = (true, "\(clash.name) already has this name, so #\(slug) will ask which project it means.")
        } else {
            var seen: Set<String> = [slug]
            let still = project.allNames.map(Project.slug).filter { seen.insert($0).inserted }.map { "#" + $0 }
            let back = project.earlierNames.contains { $0.lowercased() == lower } ? "Takes back an earlier name. " : ""
            let links = still.isEmpty ? "" : " \(still.joined(separator: ", ")) still \(still.count == 1 ? "links" : "link")."
            note = "\(back)Tags use #\(slug).\(links) \(unchanged)"
        }
    }
}

public enum TagLink: Hashable, Sendable {
    /// Its slug matches exactly one project's name or folder's name, or
    /// failing those, one's earlier name.
    case matched(RootPath)
    /// The user pointed it at a project.
    case redirected(RootPath)
    /// The user unlinked it: a tag-only group.
    case unlinked
    /// Its slug matches several projects, so it links to none, and the user
    /// is asked which one it means.
    case ambiguous([RootPath])
    /// No project matches: a tag-only group.
    case unmatched

    public var project: RootPath? {
        switch self {
        case .matched(let project), .redirected(let project): project
        default: nil
        }
    }

    static func resolve(tag: String, projects: [ProjectInfo], override: TagLinkRecord?) -> TagLink {
        let slug = Project.slug(tag)
        // Vaults never take tags: they're projects for scopes, the board
        // and health only (docs/architecture.md, Projects).
        let linkable = projects.filter { !$0.project.isVaultOnly }
        var matches = linkable.filter { $0.project.tagSlugs.contains(slug) }.map(\.ref)
        if matches.isEmpty { matches = linkable.filter { $0.project.earlierSlugs.contains(slug) }.map(\.ref) }
        if let override {
            guard let root = override.rootID, let path = override.path else { return .unlinked }
            let target = RootPath(root: root, path: path)
            // A redirect to a project that's gone, or to a vault, falls back to matching.
            if linkable.contains(where: { $0.ref == target }) { return .redirected(target) }
        }
        switch matches.count {
        case 0: return .unmatched
        case 1: return .matched(matches[0])
        default: return .ambiguous(matches.sorted())
        }
    }

    static let dismissalKind = "tagChoice"
}
