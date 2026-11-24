import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// The demo's one followed project (`docs/design/licensing/proposal.md` › The demo).
@Suite(.serialized) struct DemoTests {
    func world() async throws -> (IndexSnapshot, RootID, TempTree) {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.gitRepo("site", committed: Date().addingTimeInterval(-86_400 * 30))
        let files = [
            "app/TODO.md": "- [ ] #todo App's task\n",
            "app/PLAN.md": "# Plan\n\n## Phase 1\n\n- [ ] App's plan item\n",
            "site/TODO.md": "- [ ] #todo Site's task\n",
            "site/PLAN.md": "# Plan\n\n## Phase 1\n\n- [ ] Site's plan item\n",
            "site/docs/guide.md": "# Guide\n\nA doc.\n",
            "notes/inbox.md": "- [ ] #todo A loose task\n- [ ] #todo A note for the site #site\n- [ ] #todo For both #site #app\n",
        ]
        for (path, text) in files { try tree.write(path, text); try tree.touch(path, daysAgo: 2) }
        try tree.touch("app/TODO.md", daysAgo: 0.1)
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        return (try await index.snapshot(), root, tree)
    }

    /// Each task's text, its tags taken out.
    func texts(_ snapshot: IndexSnapshot) -> Set<String> {
        Set(snapshot.items.filter { $0.item.kind == .todo }.map { indexed in
            indexed.item.displayText.split(separator: " ").filter { !$0.hasPrefix("#") }.joined(separator: " ")
        })
    }

    @Test func followsOneProjectAndKeepsLooseItems() async throws {
        let (snapshot, root, _) = try await world()
        let app = RootPath(root: root, path: "app")
        let demo = snapshot.demo(following: [app])
        #expect(demo.projects.map(\.ref) == [app])
        let shown = texts(demo)
        #expect(shown.contains("App's task"))
        #expect(shown.contains("A loose task"))
        #expect(!shown.contains("Site's task"))
        // Tagged only for the project left out: it goes with it.
        #expect(!shown.contains("A note for the site"))
        // Tagged for the followed one too: it stays.
        #expect(shown.contains("For both"))
        #expect(demo.plans.keys.map(\.path) == ["app/PLAN.md"])
        #expect(Set(demo.health.keys) == [app])
        #expect(!demo.markdown.contains { $0.file.path.hasPrefix("site/") })
        #expect(demo.markdown.contains { $0.file.path == "notes/inbox.md" })
    }

    @Test func theFullSnapshotIsUntouched() async throws {
        let (snapshot, root, _) = try await world()
        _ = snapshot.demo(following: [RootPath(root: root, path: "app")])
        #expect(snapshot.projects.count == 2)
        #expect(texts(snapshot).contains("Site's task"))
        // Following every project changes nothing.
        let everything = snapshot.demo(following: Set(snapshot.projects.map(\.ref)))
        #expect(everything.items.count == snapshot.items.count)
    }

    @Test func theMostActiveComesFirst() async throws {
        let (snapshot, root, _) = try await world()
        #expect(snapshot.demoCandidates.map(\.ref.path) == ["app", "site"])
        let app = RootPath(root: root, path: "app")
        #expect(snapshot.demoUnfollowed([app]).map(\.ref.path) == ["site"])
    }

    @Test func aPickIsFoundByIDThenByFolder() async throws {
        let (snapshot, root, tree) = try await world()
        let folder = IndexSnapshot.folderPath(tree.url)
        // Nothing saved: the most active, kept with its folder and name.
        let fresh = snapshot.demoMatch(nil)
        #expect(fresh.followed?.path == "app")
        #expect(fresh.pick == DemoPick(RootPath(root: root, path: "app"), folder: folder, name: "app"))
        #expect(fresh.fellBackFrom == nil)
        // The same ID.
        let site = RootPath(root: root, path: "site")
        #expect(snapshot.demoMatch(DemoPick(site, folder: folder, name: "site")).followed == site)
        // Granted again under a new ID: matched by the folder's path, and the pick takes the new ID.
        let regranted = snapshot.demoMatch(DemoPick(RootPath(root: "OLD-ID", path: "site"), folder: folder, name: "site"))
        #expect(regranted.followed == site)
        #expect(regranted.pick?.root == root)
        #expect(regranted.fellBackFrom == nil)
        // Kept before folders were, its folder no longer granted: the one project at that path.
        let legacy = snapshot.demoMatch(DemoPick(RootPath(root: "OLD-ID", path: "site"), folder: nil, name: nil))
        #expect(legacy.followed == site)
        #expect(legacy.pick?.folder == folder)
    }

    @Test func aPickThatsGoneFallsBackAndIsKept() async throws {
        let (snapshot, _, _) = try await world()
        let gone = DemoPick(RootPath(root: "OLD-ID", path: "sourdough"), folder: "/nowhere", name: "sourdough-book")
        let match = snapshot.demoMatch(gone)
        #expect(match.followed?.path == "app")
        #expect(match.fellBackFrom == gone)
        // Kept as it was, so it comes back with its folder.
        #expect(match.pick == gone)
        #expect(gone.title == "sourdough-book")
        #expect(DemoPick(RootPath(root: "X", path: "a/b"), folder: nil, name: nil).title == "b")
    }

    @Test func aPickKeptBeforeFoldersDecodes() throws {
        let old = Data(#"[{"root":"318FCA6A","path":"warped-space-command"}]"#.utf8)
        let picks = try JSONDecoder().decode([DemoPick].self, from: old)
        #expect(picks == [DemoPick(RootPath(root: "318FCA6A", path: "warped-space-command"), folder: nil, name: nil)])
    }
}
