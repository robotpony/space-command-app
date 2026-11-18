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
