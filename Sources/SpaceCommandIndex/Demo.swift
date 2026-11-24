import Foundation
import SpaceCommandCore

/// The demo's view of the index: one followed project, with every folder's
/// loose items (`docs/design/licensing/proposal.md` › The demo). The index
/// itself is never limited, so nothing is read again when a key arrives;
/// the app shows this snapshot in the panel and the full one in Settings.
extension IndexSnapshot {
    /// Projects the demo can follow, most active first: your own before
    /// someone else's (a vendored theme), then by the board's four weeks of
    /// activity, then the latest commit or change, then by name. A vault's
    /// own folder isn't one: its notes are loose items, shown either way.
    public var demoCandidates: [ProjectInfo] {
        projects.filter { !isVaultRoot($0.ref) }.sorted { a, b in
            if a.isYours != b.isYours { return a.isYours }
            let (ha, hb) = (health[a.ref], health[b.ref])
            let (ra, rb) = (ha?.recentActivity ?? 0, hb?.recentActivity ?? 0)
            if ra != rb { return ra > rb }
            let (la, lb) = (ha?.lastActivity ?? a.lastCommit ?? .distantPast, hb?.lastActivity ?? b.lastCommit ?? .distantPast)
            if la != lb { return la > lb }
            let order = a.project.name.localizedStandardCompare(b.project.name)
            return order == .orderedSame ? a.ref < b.ref : order == .orderedAscending
        }
    }

    /// The projects the demo leaves out, by name, for the board's
    /// "N more projects" line.
    public func demoUnfollowed(_ followed: Set<RootPath>) -> [ProjectInfo] {
        TaskList.ordered(demoCandidates.filter { !followed.contains($0.ref) })
    }

    /// This snapshot with only `followed` among the projects (and a vault's
    /// own folder, which isn't counted). Items, plans, health, sites, posts
    /// and docs inside a project left out go with it; loose ones stay. An
    /// item tagged for a project left out goes too, unless it's also in or
    /// tagged for one that stays, so a vault's note about another project
    /// doesn't turn loose.
    public func demo(following followed: Set<RootPath>) -> IndexSnapshot {
        let kept = Set(projects.lazy.map(\.ref).filter { followed.contains($0) || isVaultRoot($0) })
        let all = projects.map(\.ref)
        let dropped = Set(all).subtracting(kept)
        guard !dropped.isEmpty else { return self }
        // A file's place is worked out among every project, before any go,
        // or a file in a project left out would read as loose.
        func keeps(_ file: RootPath) -> Bool {
            Self.deepest(all, containing: file).map(kept.contains) ?? true
        }
        var demo = self
        demo.projects = projects.filter { kept.contains($0.ref) }
        demo.items = items.filter { indexed in
            if let project = indexed.project, dropped.contains(project) { return false }
            let linked = Set(indexed.item.categoryTags.compactMap { tagLinks[$0]?.project })
            guard !linked.isEmpty, linked.isSubset(of: dropped) else { return true }
            return indexed.project.map(kept.contains) ?? false
        }
        demo.plans = plans.filter { keeps($0.key) }
        demo.health = health.filter { kept.contains($0.key) }
        demo.sites = sites.filter { keeps($0.ref) }
        demo.markdown = markdown.filter { keeps($0.file) }
        demo.focusFiles = focusFiles.filter { keeps($0.key) }
        demo.testFolders = testFolders.filter { kept.contains($0.project) }
        demo.mentions = Mention.gather(demo.items)
        return demo
    }

    private func isVaultRoot(_ ref: RootPath) -> Bool {
        ref.path.isEmpty && vaults.contains(ref)
    }
}

/// The project the demo was told to follow, kept app-side. Beside its ID it
/// keeps its folder's path and its name, so a folder granted again under a
/// new ID keeps the choice, and a choice that's gone can still be named.
/// Decodes the bare `{"root", "path"}` kept before 0.170.0.
public struct DemoPick: Codable, Hashable, Sendable {
    public var root: RootID
    public var path: String
    /// The granted folder's path on disk, standardized.
    public var folder: String?
    /// The project's name when it was picked.
    public var name: String?

    public init(_ ref: RootPath, folder: String?, name: String?) {
        root = ref.root
        path = ref.path
        self.folder = folder
        self.name = name
    }

    public var ref: RootPath { RootPath(root: root, path: path) }

    /// The name to show for it: its own, or its folder's last part.
    public var title: String {
        name ?? (path.isEmpty ? folder.map { URL(filePath: $0).lastPathComponent } : path.split(separator: "/").last.map(String.init))
            ?? "The chosen project"
    }
}

/// What the demo follows, matched from the saved pick.
public struct DemoMatch: Equatable, Sendable {
    /// The project followed: the pick, found, or the most active meanwhile.
    public var followed: RootPath?
    /// The pick as it should be kept: its ID, folder and name brought up to
    /// date when found, unchanged when not (so it comes back with its folder).
    public var pick: DemoPick?
    /// The pick, when it isn't here and the demo follows another for now.
    public var fellBackFrom: DemoPick?
}

extension IndexSnapshot {
    /// The folder's path as a pick keeps it.
    public static func folderPath(_ url: URL) -> String { url.standardizedFileURL.path(percentEncoded: false) }

    /// The demo's project from `saved`: the same ID first; then the same
    /// folder's path, under the ID it's granted as now; then, for a pick
    /// kept before folders were (no `folder`), whose own folder isn't
    /// granted any more, the one candidate at the same path inside its
    /// folder. Failing those, the most active, as a fallback that says so.
    /// With nothing saved, the most active becomes the pick.
    public func demoMatch(_ saved: DemoPick?) -> DemoMatch {
        let candidates = demoCandidates
        func picked(_ project: ProjectInfo) -> DemoPick {
            DemoPick(project.ref, folder: roots.first { $0.id == project.ref.root }.map { Self.folderPath($0.url) },
                     name: project.project.name)
        }
        guard let saved else {
            let first = candidates.first
            return DemoMatch(followed: first?.ref, pick: first.map(picked))
        }
        var found = candidates.first { $0.ref == saved.ref }
        if found == nil, let folder = saved.folder,
           let root = roots.first(where: { Self.folderPath($0.url) == folder }) {
            found = candidates.first { $0.ref == RootPath(root: root.id, path: saved.path) }
        }
        if found == nil, saved.folder == nil, !saved.path.isEmpty, !roots.contains(where: { $0.id == saved.root }) {
            let same = candidates.filter { $0.ref.path == saved.path }
            if same.count == 1 { found = same[0] }
        }
        if let found { return DemoMatch(followed: found.ref, pick: picked(found)) }
        return DemoMatch(followed: candidates.first?.ref, pick: saved, fellBackFrom: candidates.isEmpty ? nil : saved)
    }
}
