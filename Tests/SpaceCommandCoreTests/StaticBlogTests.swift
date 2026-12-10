import Foundation
import Testing
@testable import SpaceCommandCore

@Suite struct StaticBlogTests {
    @Test func config() {
        let config = StaticBlog.Config(text: """
        title: "Crumb" # a comment
        url: https://example.org
        baseurl: "/blog"
        permalink: pretty
        destination: _out
          nested: no
        post_asset_folder: true
        new_post_name: :year-:month-:title.md
        exclude:
          - Gemfile
        """)
        #expect(config["title"] == "Crumb")
        #expect(config["nested"] == nil)
        #expect(config.folder("destination", default: "_site") == "_out")
        #expect(config.flag("post_asset_folder"))
        #expect(config["new_post_name"] == ":year-:month-:title.md")
        #expect(config.address?.absoluteString == "https://example.org/blog/")
        #expect(StaticBlog.Config(text: "url = \"https://a.org/\"").address?.absoluteString == "https://a.org/")
    }

    @Test func places() {
        #expect(StaticBlog.place(of: "_posts/2026-11-05-stew.md", kind: .jekyll) == .post(categories: []))
        #expect(StaticBlog.place(of: "food/_posts/2026-11-05-stew.md", kind: .jekyll) == .post(categories: ["food"]))
        #expect(StaticBlog.place(of: "_posts/stew.md", kind: .jekyll) == nil)
        #expect(StaticBlog.place(of: "_drafts/stew.md", kind: .jekyll) == .draft)
        #expect(StaticBlog.place(of: "food/_drafts/stew.md", kind: .jekyll) == .draft)
        #expect(StaticBlog.place(of: "_site/_drafts/stew.md", kind: .jekyll) == nil)
        #expect(StaticBlog.swappedFolder(of: "site/food/_posts/2026-11-07-stew.md") == "site/food/_drafts")
        #expect(StaticBlog.swappedFolder(of: "site/food/_drafts/stew.md") == "site/food/_posts")
        #expect(StaticBlog.swappedFolder(of: "site/stew.md") == nil)
        #expect(StaticBlog.place(of: "_site/_posts/2026-11-05-stew.md", kind: .jekyll) == nil)
        #expect(StaticBlog.place(of: "source/_posts/stew.md", kind: .hexo) == .post(categories: []))
        #expect(StaticBlog.place(of: "source/_drafts/soup.md", kind: .hexo) == .draft)
        #expect(StaticBlog.place(of: "src/_posts/stew.md", kind: .hexo, sourceDir: "src") == .post(categories: []))
        #expect(StaticBlog.place(of: "source/about/index.md", kind: .hexo) == nil)
    }

    @Test func pagePaths() {
        #expect(StaticBlog.pagePath(kind: .jekyll, permalink: nil, title: "stew", day: "2026-11-05", categories: [])
            == "2026/11/05/stew.html")
        #expect(StaticBlog.pagePath(kind: .jekyll, permalink: nil, title: "stew", day: "2026-11-05", categories: ["Food"])
            == "food/2026/11/05/stew.html")
        #expect(StaticBlog.pagePath(kind: .jekyll, permalink: "pretty", title: "stew", day: "2026-11-05", categories: [])
            == "2026/11/05/stew/")
        #expect(StaticBlog.pagePath(kind: .jekyll, permalink: "/:title/", title: "stew", day: "2026-11-05", categories: [])
            == "stew/")
        #expect(StaticBlog.pagePath(kind: .hexo, permalink: nil, title: "stew", day: "2026-11-05", categories: [])
            == "2026/11/05/stew/")
        #expect(StaticBlog.builtFile(of: "2026/11/05/stew/") == "2026/11/05/stew/index.html")
        #expect(StaticBlog.builtFile(of: "2026/11/05/stew.html") == "2026/11/05/stew.html")
    }

    @Test func names() {
        #expect(StaticBlog.slug(of: "_posts/2026-11-05-a-stew.md", kind: .jekyll) == "a-stew")
        #expect(StaticBlog.slug(of: "source/_posts/2026-11-05-a-stew.md", kind: .hexo) == "2026-11-05-a-stew")
        #expect(StaticBlog.fileStem(fromTitle: "Stew, Revisited: Café!") == "stew-revisited-cafe")
        #expect(StaticBlog.publishedName(of: "_drafts/stew.md", kind: .jekyll, day: "2026-11-07") == "2026-11-07-stew.md")
        #expect(StaticBlog.publishedName(of: "_drafts/2026-01-01-stew.md", kind: .jekyll, day: "2026-11-07") == "2026-01-01-stew.md")
        #expect(StaticBlog.publishedName(of: "stew.md", kind: .hexo, day: "2026-11-07") == "stew.md")
        #expect(StaticBlog.publishedName(of: "stew.md", kind: .hexo, day: "2026-11-07", newPostName: ":year-:i_month-:title.md")
            == "2026-11-stew.md")
        #expect(StaticBlog.draftName(of: "_posts/2026-11-07-stew.md", kind: .jekyll) == "stew.md")
        #expect(StaticBlog.draftName(of: "2026-11-07-stew.md", kind: .hexo) == "2026-11-07-stew.md")
    }

    @Test func images() {
        #expect(PostImages.slug(of: "_posts/2026-10-01-first-loaf.md") == "first-loaf")
        #expect(PostImages.rule(of: "/assets/images/first-loaf/crumb.png", inPost: "_posts/2026-10-01-first-loaf.md")
            == "/assets/images/<slug>")
        let placed = PostImages.placement(of: "a.png", post: "site/_posts/2026-11-07-stew.md", rule: PostImages.jekyllDefault,
                                          site: "site", staticDir: "")
        #expect(placed == PostImages.Placement(file: "site/assets/images/stew/a.png", link: "/assets/images/stew/a.png"))
        let hexo = PostImages.placement(of: "a.png", post: "k/source/_posts/stew.md", rule: PostImages.hexoDefault, site: "k", staticDir: "source")
        #expect(hexo.file == "k/source/images/stew/a.png")
        #expect(PostImages.assetFolderPlacement(of: "a.png", post: "k/source/_posts/stew.md")
            == PostImages.Placement(file: "k/source/_posts/stew/a.png", link: "a.png"))
    }

    @Test func publishFillsTheDate() {
        #expect(StaticBlog.publishText("---\ntitle: Stew\n---\nBody\n", day: "2026-11-07") == "---\ntitle: Stew\ndate: 2026-11-07\n---\nBody\n")
        #expect(StaticBlog.publishText("---\ntitle: Stew\ndate: 2026-01-01\n---\n", day: "2026-11-07") == "---\ntitle: Stew\ndate: 2026-01-01\n---\n")
        #expect(StaticBlog.publishText("---\ntitle: S\npublished: false\n---\n", day: "2026-11-07").contains("published: true"))
    }

    @Test func newDrafts() {
        #expect(StaticBlog.newDraft(title: "Stew", kind: .jekyll, scaffold: nil, date: "x") == "---\nlayout: post\ntitle: \"Stew\"\n---\n\n")
        #expect(StaticBlog.newDraft(title: "Stew", kind: .hexo, scaffold: "---\ntitle: {{ title }}\ntags:\n---\n", date: "d")
            == "---\ntitle: Stew\ntags:\n---\n")
    }

    @Test func preview() {
        #expect(StaticBlog.address(in: "    Server address: http://127.0.0.1:4001/")?.absoluteString == "http://127.0.0.1:4001")
        #expect(StaticBlog.address(in: "INFO  Hexo is running at http://localhost:4000/ . Press Ctrl+C to stop.")?.absoluteString
            == "http://127.0.0.1:4000")
        #expect(StaticBlog.prepared("bundle exec jekyll serve --drafts", freePort: { 4001 }) == "bundle exec jekyll serve --drafts --port 4001")
        #expect(StaticBlog.prepared("npx hexo server --draft", freePort: { 4002 }) == "npx hexo server --draft -i 127.0.0.1 -p 4002")
        // Hexo listens only on this Mac unless the command names an address.
        #expect(StaticBlog.prepared("npx hexo server -p 5000", freePort: { 4002 }) == "npx hexo server -p 5000 -i 127.0.0.1")
        #expect(StaticBlog.prepared("npx hexo server --ip 0.0.0.0", freePort: { 4002 }) == "npx hexo server --ip 0.0.0.0 -p 4002")
        #expect(StaticBlog.prepared("jekyll serve -P 5000", freePort: { 4001 }) == "jekyll serve -P 5000")
        #expect(StaticBlog.isHexoPackage(#"{"dependencies": {"hexo": "^7.0.0"}}"#))
    }
}
