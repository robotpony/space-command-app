import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// Plain Markdown blogs (docs/design/posts.md › A plain Markdown blog,
/// questions 150–152), read from the fixture blogs in Core's `Fixtures/blogs`,
/// kept as `.fixture` files so this repo's own folders never look like one.
@Suite(.serialized) struct BlogTests {
    static let fixtures = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "SpaceCommandCoreTests/Fixtures/blogs")

    /// The fixture blogs under `under` in a fresh tree, with `extra` files.
    func world(under folder: String = "", extra: [String: String] = [:]) throws -> TempTree {
        let tree = try TempTree()
        let walker = FileManager.default.enumerator(at: Self.fixtures, includingPropertiesForKeys: [.isRegularFileKey])
        while let url = walker?.nextObject() as? URL {
            guard url.pathExtension == "fixture" else { continue }
            let relative = String(url.path.dropFirst(Self.fixtures.path.count + 1).dropLast(".fixture".count))
            try tree.write((folder.isEmpty ? "" : folder + "/") + relative, try String(contentsOf: url, encoding: .utf8))
        }
        for (path, text) in extra { try tree.write(path, text) }
        return tree
    }

    func index(_ tree: TempTree) async throws -> (IndexService, RootID) {
        let index = IndexService(store: try Store(), watching: false)
        return (index, try await index.addRoot(tree.url))
    }

    @Test func aFolderOfMostlyDatedFilesIsOfferedNeverAssumed() async throws {
        let (index, root) = try await index(try world())
        let snapshot = try await index.snapshot()
        // news: 5 posts (the README isn't one), 4 dated by date:. journal: 3,
        // dated by name, two in year folders. daily's names are only dates,
        // and notes has 1 of 3 dated.
        #expect(snapshot.blogSuggestions.map(\.folder.path) == ["journal", "news"])
        #expect(snapshot.blogSuggestions.map(\.posts) == [3, 5])
        #expect(snapshot.blogSuggestions.map(\.dated) == [3, 4])
        #expect(!snapshot.sites.contains { $0.system == .markdown })

        // Not Now puts it in Hidden; Show Again brings it back.
        try await index.setBlogSuggestionDismissed(RootPath(root: root, path: "news"), true)
        var hidden = try await index.snapshot()
        #expect(hidden.blogSuggestions.map(\.folder.path) == ["journal"])
        #expect(hidden.hidden.blogSuggestions.map(\.folder.path) == ["news"])
        try await index.setBlogSuggestionDismissed(RootPath(root: root, path: "news"), false)
        hidden = try await index.snapshot()
        #expect(hidden.blogSuggestions.count == 2)
    }

    @Test func treatAsBlogListsItsPostsByTheirOwnDay() async throws {
        let (index, root) = try await index(try world())
        try await index.setBlog(RootPath(root: root, path: "news"), true)
        try await index.setBlog(RootPath(root: root, path: "journal"), true)
        let snapshot = try await index.snapshot()
        #expect(snapshot.blogSuggestions.isEmpty)
        let news = try #require(snapshot.sites.first { $0.ref.path == "news" })
        #expect(news.system == .markdown)
        #expect(!news.system.builds)
        // The undated sketch goes by its last change, today, so it leads.
        #expect(news.posts.map(\.title) == ["Sketch", "Upcoming", "Links for October", "Why stew", "The first post"])
        // draft: true, published: false and #draft; working_on: alone is a note.
        #expect(news.drafts.map(\.title) == ["Sketch", "Upcoming", "The first post"])
        #expect(news.posts.first { $0.title == "Links for October" }?.note == nil)
        let journal = try #require(snapshot.sites.first { $0.ref.path == "journal" })
        #expect(journal.posts.map(\.title) == ["Today", "Rye, again", "First loaf"])
        #expect(journal.posts.map { $0.date.map(day) } == ["2026-11-05", "2026-02-14", "2025-06-01"])
        #expect(journal.drafts.isEmpty)

        try await index.setBlog(RootPath(root: root, path: "news"), false)
        let after = try await index.snapshot()
        #expect(!after.sites.contains { $0.ref.path == "news" })
        #expect(after.blogSuggestions.map(\.folder.path) == ["news"])
    }

    @Test func aRootsConfigCanNameABlog() async throws {
        let (index, _) = try await index(try world(extra: [".spacecommand.toml": "blogs = [\"journal/\"]\n"]))
        let snapshot = try await index.snapshot()
        #expect(snapshot.sites.filter { $0.system == .markdown }.map(\.ref.path) == ["journal"])
        #expect(snapshot.blogSuggestions.map(\.folder.path) == ["news"])
    }

    /// In a vault, a blog's posts leave its notes and list as the blog's own,
    /// named inside the vault as a nested site is (question 150).
    @Test func aBlogInAVaultTakesItsPostsFromTheNotes() async throws {
        let (index, root) = try await index(try world(under: "kitchen", extra: [
            "kitchen/.obsidian/app.json": "{}",
            "kitchen/Pantry.md": "# Pantry\n",
        ]))
        let vault = RootPath(root: root, path: "kitchen")
        var snapshot = try await index.snapshot()
        #expect(Writing.docs(in: vault, of: snapshot).contains { $0.title == "Why stew" })
        try await index.setBlog(RootPath(root: root, path: "kitchen/news"), true)
        snapshot = try await index.snapshot()
        let notes = Writing.docs(in: vault, of: snapshot).map(\.title)
        #expect(notes.contains("Pantry") && notes.contains("News"))
        #expect(!notes.contains("Why stew"))
        let news = try #require(snapshot.sites.first { $0.ref.path == "kitchen/news" })
        #expect(news.nestedIn == vault)
        #expect(news.posts.count == 5)
    }

    /// A blog is never found inside a Hugo site's content.
    @Test func aHugoSitesContentIsNeverOffered() async throws {
        let (index, _) = try await index(try world(under: "site/content", extra: ["site/hugo.toml": "title = \"Site\"\n"]))
        let snapshot = try await index.snapshot()
        #expect(snapshot.blogSuggestions.isEmpty)
    }

    /// Publish and Unpublish through the Writer, and ⌘Z (question 153).
    @Test func publishAndUnpublishWriteTheBlogsOwnFlags() async throws {
        let tree = try world()
        let (index, root) = try await index(tree)
        try await index.setBlog(RootPath(root: root, path: "news"), true)
        let upcoming = RootPath(root: root, path: "news/upcoming.md")
        try await index.perform("Publish", FileChange(upcoming, .edit { MarkdownBlog.publish($0, day: "2026-11-05") }))
        #expect(try String(contentsOf: tree.url.appending(path: "news/upcoming.md"), encoding: .utf8)
            == "---\ntitle: Upcoming\ndate: 2026-11-01\npublished: true\n---\n\nNot yet.\n")
        var snapshot = try await index.snapshot()
        var news = try #require(snapshot.sites.first { $0.ref.path == "news" })
        #expect(!news.drafts.contains { $0.title == "Upcoming" })
        // A blog that keeps draft: (two posts) more than published: (one) writes draft: true.
        #expect(!news.usesPublished)

        _ = try await index.undoLast()
        snapshot = try await index.snapshot()
        news = try #require(snapshot.sites.first { $0.ref.path == "news" })
        #expect(news.drafts.contains { $0.title == "Upcoming" })

        let sketch = RootPath(root: root, path: "news/sketch.md")
        try await index.perform("Publish", FileChange(sketch, .edit { MarkdownBlog.publish($0, day: "2026-11-05") }))
        snapshot = try await index.snapshot()
        news = try #require(snapshot.sites.first { $0.ref.path == "news" })
        let published = try #require(news.posts.first { $0.title == "Sketch" })
        #expect(!published.isDraft)
        #expect(published.date.map(day) == "2026-11-05")
    }

    func day(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
