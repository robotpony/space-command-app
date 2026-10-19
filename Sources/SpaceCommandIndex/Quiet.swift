import Foundation
import SpaceCommandCore

/// Quiet Mode's rule (docs/design/projects.md, Quiet Mode): a project is
/// quiet once its last activity is past the stale threshold, the same rule
/// behind "Quiet since" and the Amber dot, unless it holds an open `#focus`
/// or `#p0` item, which keeps it out in the open. A project with no known
/// activity isn't quiet: nothing is guessed. The scope in view stays out
/// too, which the app decides.
extension IndexSnapshot {
    public func quietProjects(staleDays: Int, now: Date = Date()) -> Set<RootPath> {
        let threshold = now.addingTimeInterval(-Double(staleDays) * 86_400)
        return Set(projects.map(\.ref).filter { ref in
            guard let last = health[ref]?.lastActivity, last < threshold else { return false }
            let (located, tagged) = items(in: ref)
            return !(located + tagged).contains { indexed in
                let item = indexed.item
                return !item.isDone && !item.isSnoozed && (item.isFocus || item.priority == .p0)
            }
        })
    }

    /// A Hugo site is quiet as its project is; one that isn't a project
    /// goes by its own last change, its newest post's date.
    public func isQuiet(_ site: HugoSite, quiet: Set<RootPath>, staleDays: Int, now: Date = Date()) -> Bool {
        if project(site.ref) != nil { return quiet.contains(site.ref) }
        guard let newest = site.posts.compactMap(\.date).max() else { return false }
        return newest < now.addingTimeInterval(-Double(staleDays) * 86_400)
    }
}
