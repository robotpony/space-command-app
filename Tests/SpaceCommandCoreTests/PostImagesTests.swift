import Testing
@testable import SpaceCommandCore

@Suite struct PostImagesTests {
    @Test func slugs() {
        #expect(PostImages.slug(of: "content/posts/sidebars-revisited/index.md") == "sidebars-revisited")
        #expect(PostImages.slug(of: "content/posts/on-notebooks.md") == "on-notebooks")
        #expect(PostImages.isBundle("content/posts/a/index.md"))
        #expect(!PostImages.isBundle("content/posts/a.md"))
        #expect(PostImages.folderPost("content/posts/on-notebooks.md") == "content/posts/on-notebooks/index.md")
    }

    @Test func references() {
        let body = """
        ![A](shot-1.png) and ![B](/images/x/y.jpg "title")
        <img src="pic.gif" alt="">
        {{< figure src="fig.png" >}}
        ![web](https://example.com/a.png)
        `![code](no.png)` stays in for now
        """
        let found = PostImages.references(in: body)
        #expect(found.contains("shot-1.png"))
        #expect(found.contains("/images/x/y.jpg"))
        #expect(found.contains("pic.gif"))
        #expect(found.contains("fig.png"))
        #expect(!found.contains { $0.contains("example.com") })
    }

    @Test func rules() {
        #expect(PostImages.rule(of: "a.png", inPost: "content/posts/s/index.md") == "")
        #expect(PostImages.rule(of: "/images/on-notebooks/a.png", inPost: "content/posts/on-notebooks.md") == "/images/<slug>")
        #expect(PostImages.rule(of: "./images/stew/a.png", inPost: "notes/stew.md") == "images/<slug>")
        #expect(PostImages.rule(of: "../a.png", inPost: "notes/stew.md") == nil)
    }

    @Test func learnsTheMostUsed() {
        let posts = [
            PostImages.PostText(path: "content/posts/a/index.md", body: "![x](a-1.png)"),
            PostImages.PostText(path: "content/posts/b/index.md", body: "![x](b-1.png) ![y](b-2.png)"),
            PostImages.PostText(path: "content/posts/c.md", body: "![x](/images/c/1.png)"),
        ]
        #expect(PostImages.learn(from: posts) == "")
        #expect(PostImages.learn(from: [PostImages.PostText(path: "p.md", body: "no images")]) == nil)
        #expect(PostImages.usesBundles(posts.map(\.path)))
        #expect(!PostImages.usesBundles(["a.md", "b.md", "c/index.md"]))
    }

    /// A rule from Settings with `..` never places an image outside the site
    /// (CR-15): the setting is passed over, and placement keeps it by the post.
    @Test func rulesThatClimbOutArePassedOver() {
        #expect(PostImages.siteRule(setting: "../../outside", learned: "images", hugo: false) == "images")
        #expect(PostImages.siteRule(setting: "/static/../../x", learned: nil, hugo: true) == "/images/<slug>")
        #expect(PostImages.siteRule(setting: "images/..", learned: nil, hugo: false) == "images/<slug>")
        #expect(PostImages.siteRule(setting: "images/..x", learned: nil, hugo: false) == "images/..x")
        let placed = PostImages.placement(of: "a.png", post: "blog/_posts/2026-01-01-hi.md", rule: "../../../etc", site: "blog",
                                          staticDir: "")
        #expect(placed.file == "blog/_posts/a.png")
        #expect(!PostImages.placement(of: "a.png", post: "site/content/posts/hi.md", rule: "/../../x", site: "site", hugo: true)
            .file.contains(".."))
    }

    @Test func siteRules() {
        #expect(PostImages.siteRule(setting: nil, learned: nil, hugo: true) == "/images/<slug>")
        #expect(PostImages.siteRule(setting: nil, learned: nil, hugo: false) == "images/<slug>")
        #expect(PostImages.siteRule(setting: " static/ ", learned: "", hugo: true) == "static")
        #expect(PostImages.siteRule(setting: "./", learned: "x", hugo: true) == "")
        #expect(PostImages.siteRule(setting: "", learned: "", hugo: true) == "")
    }

    @Test func placements() {
        // A bundle: beside it, linked by name.
        #expect(PostImages.placement(of: "s-1.png", post: "w42/content/posts/s/index.md", rule: "", site: "w42", hugo: true)
            == .init(file: "w42/content/posts/s/s-1.png", link: "s-1.png"))
        // A single-file Hugo post on the default.
        #expect(PostImages.placement(of: "n-1.png", post: "w42/content/posts/n.md", rule: "/images/<slug>", site: "w42", hugo: true)
            == .init(file: "w42/static/images/n/n-1.png", link: "/images/n/n-1.png"))
        // A plain blog, relative.
        #expect(PostImages.placement(of: "stew-1.png", post: "notes/stew.md", rule: "images/<slug>", site: "notes", hugo: false)
            == .init(file: "notes/images/stew/stew-1.png", link: "images/stew/stew-1.png"))
        // A plain blog, site path, at the top of the granted folder.
        #expect(PostImages.placement(of: "a.png", post: "stew.md", rule: "/img", site: "", hugo: false)
            == .init(file: "img/a.png", link: "/img/a.png"))
        // A bundle on a site-path rule follows the site.
        #expect(PostImages.placement(of: "a.png", post: "content/p/s/index.md", rule: "/images/<slug>", site: "", hugo: true)
            == .init(file: "static/images/s/a.png", link: "/images/s/a.png"))
    }

    @Test func names() {
        #expect(PostImages.suggestedName(slug: "s", ext: "png", taken: ["s-1.png", "s-2.png"]) == "s-3")
        #expect(PostImages.fileName("My Shot.PNG", ext: "jpg") == "My-Shot.jpg")
        #expect(PostImages.fileName("../etc/x", ext: "png") == "-etc-x.png")
        #expect(PostImages.fileName("  ", ext: "png") == nil)
        #expect(PostImages.markdown(alt: "The [panel]", link: "a b.png") == "![The [panel\\]](<a b.png>)")
    }
}
