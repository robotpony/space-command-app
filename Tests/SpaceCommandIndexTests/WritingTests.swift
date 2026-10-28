import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// Posts' notes and docs (docs/design/panel.md, A project picker, and
/// Projects as a tab, questions 65–66).
@Suite(.serialized) struct WritingTests {
    func snapshot(_ files: [String: String], repos: [String] = []) async throws -> (IndexSnapshot, RootID, TempTree) {
        let tree = try TempTree()
        for repo in ["app"] + repos { try tree.gitRepo(repo, committed: Date()) }
        for (path, text) in files { try tree.write(path, text) }
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        return (try await index.snapshot(), root, tree)
    }

    func titles(_ docs: [WrittenDoc]) -> [String] { docs.map(\.title).sorted() }

    /// A repo's root README and its docs, without the changelog, the task
    /// files, a Hugo site's content or a nested project's (66).
    @Test func aReposDocsAreItsReadmeAndDocsFolder() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/README.md": "# App\n",
            "app/CHANGELOG.md": "# Changes\n",
            "app/PLAN.md": "# Plan\n",
            "app/notes.md": "Not a doc.\n",
            "app/docs/architecture.md": "# Architecture\n",
            "app/docs/design/panel.md": "# Panel\n",
            "app/docs/TODO.md": "- [ ] Later\n",
            "app/docs/site/hugo.toml": "title = \"Docs\"\n",
            "app/docs/site/content/intro.md": "---\ntitle: Intro\n---\n",
            "app/Sources/README.md": "# Sources\n",
            "app/docs/lib/README.md": "# Lib\n",
        ], repos: ["app/docs/lib"])
        let docs = Writing.docs(in: RootPath(root: root, path: "app"), of: snapshot)
        #expect(titles(docs) == ["README.md", "docs/architecture.md", "docs/design/panel.md"])
        #expect(docs.allSatisfy { $0.kind == .doc && !$0.isDraft })
    }

    /// A vault's notes, drafts among them, titled as they're written (65).
    @Test func aVaultsNotesWithTheirDrafts() async throws {
        let (snapshot, root, _) = try await snapshot([
            "book/.obsidian/app.json": "{}",
            "book/Chapter 4.md": "---\nworking_on: the rye section\n---\n\n# Chapter 4 · Starters\n",
            "book/Hydration table.md": "| Flour | Water |\n",
            "book/Kitchen log.md": "# Kitchen log #draft\n",
            "book/TODO.md": "- [ ] Bake #todo\n",
        ])
        let docs = Writing.docs(in: RootPath(root: root, path: "book"), of: snapshot)
        #expect(titles(docs) == ["Chapter 4 · Starters", "Hydration table", "Kitchen log"])
        #expect(docs.filter(\.isDraft).map(\.title).sorted() == ["Chapter 4 · Starters", "Kitchen log"])
        #expect(docs.first { $0.title.hasPrefix("Chapter") }?.note == "the rye section")
    }

    /// A site lists its posts, not docs.
    @Test func aSiteHasNoDocs() async throws {
        let (snapshot, root, _) = try await snapshot([
            "app/hugo.toml": "title = \"App\"\n",
            "app/README.md": "# App\n",
        ])
        #expect(Writing.docs(in: RootPath(root: root, path: "app"), of: snapshot).isEmpty)
    }
}
