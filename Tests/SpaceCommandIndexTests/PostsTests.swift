import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

@Suite(.serialized) struct PostsTests {
    func makeSite() throws -> TempTree {
        let tree = try TempTree()
        try tree.write("cookbook/config/_default/hugo.toml",
                       "contentDir = \"writing\"\nignoreFiles = ['/[A-Z][A-Z0-9_-]*\\.md$']\n[params]\n")
        try tree.write("cookbook/writing/_index.md", "---\ntitle: Home\n---\n")
        try tree.write("cookbook/writing/essays/technique-essays/stew.md",
                       "---\ntitle: \"Condensed stew\"\ndate: 2026-10-17\ndraft: true\nworking_on: \"Needs a pass\"\n---\nBody\n")
        try tree.write("cookbook/writing/essays/IDEAS.md", "- More stews #idea\n")
        try tree.write("cookbook/writing/recipes/relish.md", "---\ntitle: Relish\ndate: 2025-03-18\nslug: quick-relish\n---\n")
        try tree.write("cookbook/writing/recipes/patty/index.md", "---\ntitle: Patty\ndate: 2026-01-02\nworking_on: done\n---\n")
        try tree.write("cookbook/writing/recipes/undated.md", "---\ndraft: false\n---\n")
        try tree.write("cookbook/content/stray.md", "---\ntitle: Not in contentDir\n---\n")
        return tree
    }

    @Test func aSiteListsItsPostsNewestFirst() async throws {
        let tree = try makeSite()
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let site = try #require(try await index.snapshot().sites.first)
        #expect(site.ref == RootPath(root: root, path: "cookbook"))
        #expect(site.contentDir == "writing")
        #expect(site.configFile == "config/_default/hugo.toml")
        #expect(site.nestedIn == nil)
        #expect(site.posts.map(\.title) == ["Condensed stew", "Patty", "Relish", "Undated"])
        #expect(site.posts.map(\.section) == ["technique-essays", "recipes", "recipes", "recipes"])
        #expect(site.drafts.map(\.title) == ["Condensed stew"])
        #expect(site.posts.map(\.note) == ["Needs a pass", nil, nil, nil])
        #expect(site.posts.last?.date == nil)
        #expect(site.posts.map(\.pagePath)
            == ["essays/technique-essays/stew/", "recipes/patty/", "recipes/quick-relish/", "recipes/undated/"])
        await index.stop()
    }

    @Test func aSiteCanNameItsOwnDraftNoteField() async throws {
        let tree = try TempTree()
        try tree.gitRepo("blog", committed: Date())
        try tree.write("blog/hugo.toml", "title = \"Blog\"\n")
        try tree.write("blog/content/posts/a.md", "---\ntitle: A\ndraft: true\nworking_on: Old habit\nstatus: Needs photos\n---\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let blog = RootPath(root: root, path: "blog")
        func note() async throws -> String? { try await index.snapshot().sites.first?.drafts.first?.note }
        #expect(try await note() == "Old habit")
        try await index.update(settings: IndexSettings(draftNoteFields: [blog: "status"]))
        #expect(try await note() == "Needs photos")
        #expect(try await index.snapshot().sites.first?.noteField == "status")
    }

    @Test func publishFlipsDraftAndTheListFollows() async throws {
        let tree = try makeSite()
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let stew = RootPath(root: root, path: "cookbook/writing/essays/technique-essays/stew.md")
        try await index.perform("Publish", FileChange(stew, .publish))
        #expect(try await index.snapshot().sites.first?.drafts.isEmpty == true)
        #expect(try String(contentsOfFile: tree.absolute(stew.path), encoding: .utf8).contains("draft: false"))
        try await index.undoLast()
        #expect(try await index.snapshot().sites.first?.drafts.map(\.file) == [stew])
        await index.stop()
    }

    @Test func aPostSavedInPlaceUpdatesItsRow() async throws {
        // As Obsidian saves (BUGS.md, 0.102.1): the same file rewritten, one path.
        let tree = try makeSite()
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let path = "cookbook/writing/essays/technique-essays/stew.md"
        func stew() async throws -> Post? {
            try await index.snapshot().sites.first?.posts.first { $0.file.path == path }
        }
        let before = try #require(try await stew())
        let handle = try FileHandle(forWritingTo: tree.url.appending(path: path))
        try handle.truncate(atOffset: 0)
        try handle.write(contentsOf: Data("---\ntitle: \"Stew, condensed\"\ndate: 2026-10-20\ndraft: false\n---\nA new intro.\n".utf8))
        try handle.close()
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: 5)],
                                              ofItemAtPath: tree.absolute(path))
        await index.apply(paths: [tree.absolute(path)], root: root)
        let after = try #require(try await stew())
        #expect(after.title == "Stew, condensed")
        #expect(after.isDraft == false)
        #expect(after.note == nil)
        #expect(after.date != before.date)
        #expect(after.modified != before.modified)
        await index.stop()
    }

    /// The same save with the real watcher, twice in a row, the second a
    /// same-length edit (question 99).
    @Test func aPostSavedInPlaceUpdatesItsRowWhileWatching() async throws {
        let tree = try makeSite()
        let index = IndexService(store: try Store(), latency: 0.05)
        _ = try await index.addRoot(tree.url)
        let path = "cookbook/writing/essays/technique-essays/stew.md"
        func save(_ text: String) throws {
            let handle = try FileHandle(forWritingTo: tree.url.appending(path: path))
            try handle.truncate(atOffset: 0)
            try handle.write(contentsOf: Data(text.utf8))
            try handle.close()
        }
        func waitFor(_ check: (Post) -> Bool) async throws -> Post? {
            for _ in 0..<60 {
                if let post = try await index.snapshot().sites.first?.posts.first(where: { $0.file.path == path }), check(post) {
                    return post
                }
                try await Task.sleep(for: .milliseconds(50))
            }
            return nil
        }
        try await Task.sleep(for: .milliseconds(200))
        try save("---\ntitle: \"Stew, condensed\"\ndate: 2026-10-20\ndraft: true\nworking_on: \"Needs photos\"\n---\nBody\n")
        #expect(try await waitFor { $0.title == "Stew, condensed" }?.note == "Needs photos")
        try save("---\ntitle: \"Stew, condensed\"\ndate: 2026-10-21\ndraft: true\nworking_on: \"Needs prints\"\n---\nBody\n")
        #expect(try await waitFor { $0.note == "Needs prints" } != nil)
        await index.stop()
    }

    @Test func aSiteInsideAProjectIsListedAsNested() async throws {
        let tree = try makeSite()
        try tree.write("cookbook/themes/fugu/exampleSite/hugo.toml", "baseURL = 'https://demo.example/'\n")
        try tree.write("cookbook/themes/fugu/exampleSite/content/hello.md", "---\ntitle: Hello\n---\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let sites = try await index.snapshot().sites
        #expect(sites.map(\.ref.path) == ["cookbook", "cookbook/themes/fugu/exampleSite"])
        #expect(sites.map(\.nestedIn) == [nil, RootPath(root: root, path: "cookbook")])
        #expect(sites.last?.name == "cookbook/…/fugu/exampleSite")
        #expect(sites.last?.baseURL == URL(string: "https://demo.example/"))
        #expect(sites.last?.posts.map(\.title) == ["Hello"])
        await index.stop()
    }

    @Test func testFoldersAreOfferedOutAndLeftOutOnYes() async throws {
        let tree = try TempTree()
        try tree.gitRepo("site", committed: Date())
        try tree.gitRepo("site/themes/fugu", committed: Date())
        try tree.write("site/themes/fugu/PLAN.md", "## Phase 1\n\n- [ ] Real work\n")
        try tree.write("site/themes/fugu/tests/sites/a/log.md", "- Fixture task #todo\n")
        try tree.write("site/themes/fugu/tests/sites/b/log.md", "- Another #todo\n")
        try tree.write("site/themes/fugu/exampleSite/content/log.md", "- Demo #todo\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        let fugu = RootPath(root: root, path: "site/themes/fugu")
        var snapshot = try await index.snapshot()
        // The nested repo is its own project, and holds its tasks.
        #expect(snapshot.items.filter { $0.project == fugu }.count == 4)
        let found = try #require(snapshot.testFolders.first)
        #expect(found == TestFolderSuggestion(project: fugu, count: 3, folders: ["exampleSite", "tests"]))
        #expect(found.hasTests && found.hasExamples)

        try await index.perform("Leave Test Folders Out", FileChange(RootPath(root: root, path: "site/themes/fugu/.spacecommand.toml"),
                                                                     .create(ConfigEditor.newFile(ignoring: ["exampleSite/", "tests/"]))))
        snapshot = try await index.snapshot()
        #expect(snapshot.items.map(\.item.path) == ["site/themes/fugu/PLAN.md"])
        #expect(snapshot.testFolders.isEmpty)
        await index.stop()
    }

    @Test func theReferenceFileHoldsNoTasks() async throws {
        let tree = try TempTree()
        try tree.gitRepo("app", committed: Date())
        try tree.write("app/REFERENCE.md", "# References\n\n## Agents\n\n- claude #todo\n")
        try tree.write("app/TODO.md", "- [ ] Real #todo\n")
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        #expect(try await index.snapshot().items.map(\.item.path) == ["app/TODO.md"])
        try await index.update(settings: IndexSettings(referenceFile: "SNIPPETS.md"))
        #expect(try await index.snapshot().items.map(\.item.path).sorted() == ["app/REFERENCE.md", "app/TODO.md"])
        await index.stop()
    }

    /// A batch touching a site's public/ says which site, once: live drafts
    /// look again without public/ being scanned.
    @Test func builtFoldersAreTheFoldersHoldingPublic() {
        let paths = ["not-a-chef/public/recipes/bonito/index.html", "not-a-chef/public/index.xml",
                     "public/index.html", "blog/public", "blog/content/public-notes.md", "notes/TODO.md"]
        #expect(IndexService.builtFolders(paths) == ["not-a-chef", "", "blog"])
    }

    @Test func aBatchInPublicSaysWhichSite() async throws {
        let tree = try makeSite()
        try tree.write("cookbook/public/recipes/relish/index.html", "<title>Relish</title>\n")
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        await index.apply(paths: [tree.absolute("cookbook/public/recipes/relish/index.html"),
                                  tree.absolute("cookbook/public/index.xml")], root: root)
        var built = index.builtChanges.makeAsyncIterator()
        #expect(await built.next() == [RootPath(root: root, path: "cookbook")])
        await index.stop()
    }
}
