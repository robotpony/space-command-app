import Testing
@testable import SpaceCommandCore

@Suite struct HugoTests {
    private func facts(_ text: String) -> PostFacts? {
        FrontMatter(MarkdownDocument(text)).flatMap(PostFacts.init)
    }

    @Test func postFactsFromYAMLAndTOML() {
        #expect(facts("---\ntitle: \"Stew\"\ndate: 2026-10-17T09:30:00-07:00\ndraft: true\nworking_on: \"Needs a pass\"\n---\nBody\n")
            == PostFacts(title: "Stew", date: "2026-10-17", draft: true, note: "Needs a pass"))
        #expect(facts("+++\ntitle = 'Relish'\npublishDate = 2025-03-18\n+++\n")
            == PostFacts(title: "Relish", date: "2025-03-18", draft: false))
    }

    @Test func frontMatterWithoutPostKeysIsntAPost() {
        #expect(facts("---\nreviewed: 2026-10-01\n---\n") == nil)
        #expect(facts("# No front-matter\n") == nil)
    }

    @Test func configReadsTOMLTopLevelOnly() {
        let config = HugoConfig(text: """
            baseURL = "https://example.com/"
            baseURL = "https://example.com/"
            contentDir = "posts" # where they live
            ignoreFiles = ['/[A-Z][A-Z0-9_-]*\\.md$', "\\\\.draft$"]

            [params]
              contentDir = "nope"
            """, name: "hugo.toml")
        #expect(config.contentDir == "posts")
        #expect(config.baseURL == "https://example.com/")
        #expect(config.ignoreFiles == ["/[A-Z][A-Z0-9_-]*\\.md$", "\\.draft$"])
    }

    @Test func configReadsMultiLineListsYAMLAndJSON() {
        #expect(HugoConfig(text: "ignoreFiles = [\n  'a',\n  'b, c',\n]\n", name: "config.toml").ignoreFiles == ["a", "b, c"])
        let yaml = HugoConfig(text: "contentDir: writing\nignoreFiles:\n  - '\\.tmp$'\n  - notes\ntitle: x\n", name: "hugo.yaml")
        #expect(yaml == HugoConfig(contentDir: "writing", ignoreFiles: ["\\.tmp$", "notes"]))
        #expect(HugoConfig(text: #"{"contentDir": "src", "ignoreFiles": ["x"]}"#, name: "hugo.json")
            == HugoConfig(contentDir: "src", ignoreFiles: ["x"]))
    }

    @Test func aTopLevelConfigWinsKeyByKey() {
        let merged = HugoConfig(contentDir: "top").merged(with: HugoConfig(contentDir: "folder", ignoreFiles: ["x"]))
        #expect(merged == HugoConfig(contentDir: "top", ignoreFiles: ["x"]))
        #expect(HugoConfig.candidates.first == "hugo.toml")
        #expect(HugoConfig.candidates.contains("config/_default/hugo.toml"))
    }

    @Test func contentPaths() {
        #expect(HugoContent.isPost("essays/technique-essays/stew.md"))
        #expect(HugoContent.isPost("posts/stew/index.md"))
        #expect(!HugoContent.isPost("essays/_index.md"))
        #expect(!HugoContent.isPost("posts/stew/photo.jpg"))
        #expect(HugoContent.section(of: "essays/technique-essays/stew.md") == "technique-essays")
        #expect(HugoContent.section(of: "posts/stew/index.md") == "posts")
        #expect(HugoContent.section(of: "about.md") == nil)
        #expect(HugoContent.fallbackTitle(of: "recipes/quick-relish.md") == "Quick relish")
        #expect(HugoContent.fallbackTitle(of: "posts/plain_text/index.md") == "Plain text")
    }

    @Test func pagePathsFollowHugo() {
        #expect(HugoContent.pagePath(of: "essays/food-memories/the-dutch-deli.md") == "essays/food-memories/the-dutch-deli/")
        #expect(HugoContent.pagePath(of: "posts/Stew Night/index.md") == "posts/stew-night/")
        #expect(HugoContent.pagePath(of: "about.md") == "about/")
        // slug replaces the last part (w42's renamed posts), url the whole path.
        #expect(HugoContent.pagePath(of: "blog/2022/warped-evolution-40.md", slug: "warped-v40") == "blog/2022/warped-v40/")
        #expect(HugoContent.pagePath(of: "posts/stew/index.md", slug: "soup") == "posts/soup/")
        #expect(HugoContent.pagePath(of: "posts/stew.md", slug: " ", url: "/recipes/stew") == "recipes/stew/")
        #expect(HugoContent.pagePath(of: "posts/stew.md", url: "/feed.xml") == "feed.xml")
        #expect(HugoContent.pagePath(of: "index.md") == "")
        #expect(HugoContent.publishedFile(of: "essays/stew/") == "essays/stew/index.html")
        #expect(HugoContent.publishedFile(of: "feed.xml") == "feed.xml")
        #expect(HugoContent.publishedFile(of: "") == "index.html")
    }

    @Test func introIsTheFirstParagraphOfProse() {
        let text = """
            ---
            title: Stew
            ---

            # Stew

            ![A pot](pot.jpg)
            {{< figure src="x" >}}

            I like to tell people that I'm
            proactively lazy.

            Second paragraph.
            """
        #expect(HugoContent.intro(of: text) == "I like to tell people that I'm proactively lazy.")
        #expect(HugoContent.intro(of: "---\ntitle: x\n---\n## Only a heading\n") == nil)
        #expect(HugoContent.intro(of: "```\ncode\n```\nAfter the code.\n") == "After the code.")
    }
}
