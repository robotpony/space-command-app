import Foundation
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

    @Test func previewReadsTheServersAddress() {
        let line = "Web Server is available at http://localhost:1313/blog/ (bind address 127.0.0.1) "
        #expect(HugoServer.address(in: line)?.absoluteString == "http://127.0.0.1:1313")
        #expect(HugoServer.address(in: "\u{1B}[1mWeb Server is available at //localhost:56512/ (bind address 127.0.0.1)")?.absoluteString
            == "http://127.0.0.1:56512")
        // Without a bind address, the printed host.
        #expect(HugoServer.address(in: "Web Server is available at http://localhost:1313/")?.absoluteString == "http://localhost:1313")
    }

    /// Another server on the port over IPv6 answered `localhost`, since it
    /// tries ::1 first: the bind address is what reaches ours.
    @Test func previewUsesTheBindAddress() {
        func address(_ bind: String) -> String? {
            HugoServer.address(in: "Web Server is available at http://localhost:1313/ (bind address \(bind))")?.absoluteString
        }
        #expect(address("127.0.0.1") == "http://127.0.0.1:1313")
        #expect(address("::1") == "http://[::1]:1313")
        #expect(address("0.0.0.0") == "http://127.0.0.1:1313")
        #expect(address("::") == "http://127.0.0.1:1313")
        #expect(address("192.168.1.20") == "http://localhost:1313")
        #expect(HugoServer.address(in: "Press Ctrl+C to stop") == nil)
        #expect(HugoServer.address(in: "Web Server is available at soon") == nil)
    }

    @Test func previewPagesFollowViewOnSite() {
        let server = URL(string: "http://localhost:1314")!
        #expect(HugoServer.pageURL(server: server, baseURL: URL(string: "https://example.org/blog/"), pagePath: "posts/stew/").absoluteString
            == "http://localhost:1314/blog/posts/stew/")
        #expect(HugoServer.pageURL(server: server, baseURL: URL(string: "https://example.org/"), pagePath: "posts/stew/").absoluteString
            == "http://localhost:1314/posts/stew/")
        #expect(HugoServer.pageURL(server: server, baseURL: nil).absoluteString == "http://localhost:1314/")
        #expect(HugoServer.pageURL(server: server, baseURL: URL(string: "https://example.org/blog")).absoluteString
            == "http://localhost:1314/blog/")
    }

    @Test func previewKeepsTheLastErrorLine() {
        let output = "Start building sites …\n\u{1B}[31mERROR command error: failed to load config: \"/tmp/site/hugo.toml:2:14\": unmarshal failed\u{1B}[0m\n\n"
        #expect(HugoServer.errorLine(in: output, folder: "/tmp/site")
            == "command error: failed to load config: \"hugo.toml:2:14\": unmarshal failed")
        #expect(HugoServer.errorLine(in: "ERROR \"/private/tmp/site/layouts/single.html:2:1\": parse failed", folder: "/tmp/site")
            == "\"layouts/single.html:2:1\": parse failed")
        #expect(HugoServer.errorLine(in: "Error: unknown flag: --nope", folder: nil) == "unknown flag: --nope")
        #expect(HugoServer.errorLine(in: "\n  \n") == nil)
    }

    @Test func previewTellsACommandFromASiteFailure() {
        #expect(HugoServer.failure(status: 127, output: "sh: hugoo: command not found") == .command)
        #expect(HugoServer.failure(status: 1, output: "Error: unknown flag: --nope\nUsage:\n  hugo server [flags]") == .command)
        #expect(HugoServer.failure(status: 1, output: "ERROR command error: failed to load config") == .site)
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
        #expect(HugoContent.intro(of: "---\ntitle: x\n---\n\n<!--\nDRAFT NOTES\nKeep it short.\n-->\n\nStew is good.\n") == "Stew is good.")
    }

    @Test func anOutlineCountsProseAndFindsHeadings() {
        let text = "---\ntitle: \"Stew\"\n---\n\n<!--\nDraft notes, not counted\n-->\n\nStew is good (#todo find a photo).\n\n"
            + "## Brown the beef\n\nDry it <!-- skip --> first — then brown.\n\n```\nnot counted\n```\n\n{{< figure src=\"x\" >}}\n\n### Tip\n\nSalt.\n"
        let outline = HugoContent.outline(of: text)
        #expect(outline.words == 13)
        #expect(outline.sections == 1)
        #expect(outline.line(of: "Brown the beef") == 10)
        #expect(outline.line(of: "Tip") == 20)
        #expect(outline.line(of: "Gone") == nil)
    }

    /// Servers already running, as lsof lists them (T161): w42's own preview
    /// on *:1314, ours on 127.0.0.1:1313, and a leftover on *:1313.
    @Test func listenersFromLsof() {
        let sockets = "p78992\nf3\nn*:1314\np79319\nf3\nn127.0.0.1:1313\np93221\nf3\nn*:1313\np500\nf3\nn192.168.1.4:1400\n"
        let folders = "p78992\nfcwd\nn/Users/me/sites/w42\np79319\nfcwd\nn/Users/me/sites/w42\np93221\nfcwd\nn/Users/me/writing/not-a-chef\n"
            + "p500\nfcwd\nn/tmp\n"
        let found = HugoServer.listeners(sockets: sockets, folders: folders)
        #expect(found.map(\.pid) == [78992, 79319, 93221])
        #expect(found[0].folder == "/Users/me/sites/w42")
        #expect(found[0].address.absoluteString == "http://127.0.0.1:1314")
        #expect(found[1].address.absoluteString == "http://127.0.0.1:1313")
        #expect(HugoServer.listeners(sockets: "p1\nf3\nn[::1]:1316\n", folders: "p1\nfcwd\nn/x\n").first?.address.absoluteString
            == "http://[::1]:1316")
        // A process with no folder listed is left out.
        #expect(HugoServer.listeners(sockets: "p2\nf3\nn*:1317\n", folders: "").isEmpty)
    }

    @Test func aCommandThatSetsItsPort() {
        #expect(!HugoServer.setsPort("hugo server -D -F"))
        #expect(HugoServer.setsPort("hugo server -p 1400"))
        #expect(HugoServer.setsPort("hugo server --port 1400 -D"))
        #expect(HugoServer.setsPort("hugo server --port=1400"))
    }
}
