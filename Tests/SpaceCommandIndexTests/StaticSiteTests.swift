import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// Jekyll and Hexo sites (docs/design/posts.md › Other blogging systems),
/// read from Core's `Fixtures/static-sites`, kept as `.fixture` files.
@Suite(.serialized) struct StaticSiteTests {
    static let fixtures = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "SpaceCommandCoreTests/Fixtures/static-sites")

    func world() throws -> TempTree {
        let tree = try TempTree()
        let walker = FileManager.default.enumerator(at: Self.fixtures, includingPropertiesForKeys: [.isRegularFileKey])
        while let url = walker?.nextObject() as? URL {
            guard url.pathExtension == "fixture" else { continue }
            let relative = String(url.path.dropFirst(Self.fixtures.path.count + 1).dropLast(".fixture".count))
            try tree.write(relative, try String(contentsOf: url, encoding: .utf8))
        }
        return tree
    }

    func sites() async throws -> [HugoSite] {
        let tree = try world()
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        return try await index.snapshot().sites
    }

    @Test func jekyll() async throws {
        let site = try #require(try await sites().first { $0.ref.path == "jekyll-site" })
        #expect(site.system == .jekyll)
        #expect(site.baseURL?.absoluteString == "https://crumb.example/")
        #expect(site.outputDir == "_site")
        #expect(site.draftsFolder == "jekyll-site/_drafts")
        #expect(site.postsFolder == "jekyll-site/_posts")
        let byTitle = Dictionary(site.posts.map { ($0.title, $0) }, uniquingKeysWith: { a, _ in a })
        // `notes.md` has no date in its name, so it isn't a post.
        #expect(Set(byTitle.keys) == ["First loaf", "Rye week", "Not yet", "Soup", "Sidebars, revisited", "Stock"])
        #expect(byTitle["Sidebars, revisited"]?.isDraft == true)
        #expect(byTitle["Sidebars, revisited"]?.note == "the second half")
        #expect(byTitle["Not yet"]?.isDraft == true)
        #expect(byTitle["First loaf"]?.isDraft == false)
        #expect(byTitle["First loaf"]?.pagePath == "2026/10/01/first-loaf.html")
        #expect(byTitle["Soup"]?.pagePath == "food/2026/09/01/soup.html")
        #expect(byTitle["Stock"]?.isDraft == true)
        #expect(byTitle["Stock"]?.section == "food")
        // The day comes from the name when the post has no date.
        #expect(byTitle["Rye week"]?.date == HealthCheck.date("2026-10-20"))
    }

    /// A Jekyll site and an Astro site inside a repo, with "Treat sites
    /// inside a project as projects" on, are projects and sites of their own
    /// (question 23).
    @Test func sitesInsideAProject() async throws {
        let tree = try TempTree()
        try tree.write("app/.git/HEAD", "ref: refs/heads/main\n")
        try tree.write("app/TODO.md", "# App\n")
        let walker = FileManager.default.enumerator(at: Self.fixtures, includingPropertiesForKeys: [.isRegularFileKey])
        while let url = walker?.nextObject() as? URL {
            guard url.pathExtension == "fixture" else { continue }
            let relative = String(url.path.dropFirst(Self.fixtures.path.count + 1).dropLast(".fixture".count))
            for (from, to) in [("jekyll-site/", "app/blog/"), ("astro-site/", "app/companion/")] where relative.hasPrefix(from) {
                try tree.write(to + relative.dropFirst(from.count), try String(contentsOf: url, encoding: .utf8))
            }
        }
        let index = IndexService(store: try Store(), watching: false)
        try await index.update(settings: IndexSettings(micrositesAreProjects: true))
        _ = try await index.addRoot(tree.url)
        let snapshot = try await index.snapshot()
        #expect(Set(snapshot.projects.map(\.ref.path)) == ["app", "app/blog", "app/companion"])
        let sites = snapshot.sites.map { "\($0.ref.path) \($0.system) \($0.name) \($0.nestedIn?.path ?? "-")" }.sorted()
        #expect(sites == ["app/blog jekyll app/blog -", "app/companion/src/content/blog astro app/companion -"])
    }

    @Test func hexo() async throws {
        let site = try #require(try await sites().first { $0.ref.path == "hexo-site" })
        #expect(site.system == .hexo)
        #expect(site.baseURL?.absoluteString == "https://hexo.example/blog/")
        #expect(site.outputDir == "public")
        #expect(site.staticDir == "source")
        #expect(site.postAssets)
        #expect(site.newPostName == ":title.md")
        #expect(site.draftsFolder == "hexo-site/source/_drafts")
        // The about page isn't a post.
        #expect(Set(site.posts.map(\.title)) == ["First loaf", "Rye week", "Stew night"])
        #expect(site.posts.first { $0.title == "Stew night" }?.isDraft == true)
        #expect(site.posts.first { $0.title == "First loaf" }?.pagePath == "2026/10/01/first-loaf/")
    }

    @Test func nestedInAProject() async throws {
        let tree = try TempTree()
        try tree.write("book/.git/HEAD", "ref: refs/heads/main\n")
        try tree.write("book/README.md", "# Book\n")
        try tree.write("book/site/_config.yml", "title: Book\n")
        try tree.write("book/site/_posts/2026-01-02-a-start.md", "---\ntitle: A start\n---\n")
        try tree.write("blog/_config.yml", "url: https://x.example\n")
        try tree.write("blog/package.json", #"{"dependencies": {"hexo": "^7"}}"#)
        try tree.write("blog/source/_posts/one.md", "---\ntitle: One\ndate: 2026-01-01\n---\n")
        // A _config.yml with no _posts and no Hexo is neither.
        try tree.write("other/_config.yml", "title: Other\n")
        let index = IndexService(store: try Store(), watching: false)
        _ = try await index.addRoot(tree.url)
        let sites = try await index.snapshot().sites
        let site = try #require(sites.first { $0.ref.path == "book/site" })
        #expect(site.system == .jekyll)
        #expect(site.nestedIn?.path == "book")
        #expect(site.posts.map(\.title) == ["A start"])
        #expect(sites.first { $0.ref.path == "blog" }?.system == .hexo)
        #expect(!sites.contains { $0.ref.path == "other" })
    }

    @Test func eleventy() async throws {
        let tree = try world()
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        var snapshot = try await index.snapshot()
        // The folder its data file tags `posts` is the blog, named for the site.
        let site = try #require(snapshot.sites.first { $0.ref.path == "eleventy-site/content/blog" })
        #expect(site.system == .eleventy)
        #expect(site.name == "eleventy-site")
        #expect(site.buildRef.path == "eleventy-site")
        #expect(site.outputDir == "_site")
        #expect(site.baseURL?.absoluteString == "https://eleventy.example/")
        let byTitle = Dictionary(site.posts.map { ($0.title, $0) }, uniquingKeysWith: { a, _ in a })
        #expect(Set(byTitle.keys) == ["First loaf", "Rye week", "Sidebars, revisited", "Held back", "Custom page"])
        #expect(byTitle["Sidebars, revisited"]?.isDraft == true)
        #expect(byTitle["Sidebars, revisited"]?.note == "the second half")
        #expect(byTitle["Held back"]?.isDraft == true)
        #expect(byTitle["First loaf"]?.pagePath == "blog/first-loaf/")
        #expect(byTitle["Rye week"]?.pagePath == "blog/rye-week/")
        #expect(byTitle["Custom page"]?.pagePath == "soup/")
        // The other dated folder is offered, as a blog is.
        #expect(snapshot.blogSuggestions.map(\.folder.path).contains("eleventy-site/content/notes"))

        // Two dated folders and no tagged one: each offered; made a blog, it's Eleventy's.
        #expect(!snapshot.sites.contains { $0.ref.path.hasPrefix("eleventy-two") })
        #expect(Set(snapshot.blogSuggestions.map(\.folder.path)).isSuperset(of: ["eleventy-two/src/news", "eleventy-two/src/journal"]))
        try await index.setBlog(RootPath(root: root, path: "eleventy-two/src/news"), true)
        snapshot = try await index.snapshot()
        let news = try #require(snapshot.sites.first { $0.ref.path == "eleventy-two/src/news" })
        #expect(news.system == .eleventy)
        #expect(news.chosenBlog)
        #expect(news.buildRef.path == "eleventy-two")
        #expect(news.posts.first?.pagePath == "news/2026-01-03-c/")
    }

    @Test func astro() async throws {
        let tree = try world()
        let index = IndexService(store: try Store(), watching: false)
        let root = try await index.addRoot(tree.url)
        var snapshot = try await index.snapshot()
        let site = try #require(snapshot.sites.first { $0.ref.path == "astro-site/src/content/blog" })
        #expect(site.system == .astro)
        #expect(site.name == "astro-site")
        #expect(site.buildRef.path == "astro-site")
        #expect(site.outputDir == "dist")
        #expect(site.baseURL?.absoluteString == "https://astro.example/")
        #expect(site.usesDraft)
        #expect(site.dateKey == "pubDate")
        #expect(site.draftsFolder == "astro-site/src/content/blog")
        let byTitle = Dictionary(site.posts.map { ($0.title, $0) }, uniquingKeysWith: { a, _ in a })
        #expect(Set(byTitle.keys) == ["First post", "Using MDX", "Sidebars, revisited"])
        #expect(byTitle["Sidebars, revisited"]?.isDraft == true)
        #expect(byTitle["Sidebars, revisited"]?.note == "the second half")
        #expect(byTitle["First post"]?.date == HealthCheck.date("2022-07-08"))
        #expect(byTitle["First post"]?.pagePath == "blog/first-post/")
        #expect(byTitle["Using MDX"]?.pagePath == "blog/using-mdx/")

        // Two collections: each offered; made a blog, it's Astro's, with no drafts.
        #expect(!snapshot.sites.contains { $0.ref.path.hasPrefix("astro-two") })
        #expect(Set(snapshot.blogSuggestions.map(\.folder.path)).isSuperset(of: ["astro-two/src/content/blog", "astro-two/src/content/notes"]))
        try await index.setBlog(RootPath(root: root, path: "astro-two/src/content/notes"), true)
        snapshot = try await index.snapshot()
        let notes = try #require(snapshot.sites.first { $0.ref.path == "astro-two/src/content/notes" })
        #expect(notes.system == .astro)
        #expect(notes.chosenBlog)
        #expect(!notes.usesDraft)
        #expect(notes.posts.first?.pagePath == "notes/two/")
    }
}
