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

    @Test func aCommandThatSetsItsPort() {
        #expect(!HugoServer.setsPort("hugo server -D -F"))
        #expect(HugoServer.setsPort("hugo server -p 1400"))
        #expect(HugoServer.setsPort("hugo server --port 1400 -D"))
        #expect(HugoServer.setsPort("hugo server --port=1400"))
    }

    @Test func previewReadsTheCommandsPort() {
        #expect(HugoServer.port(in: "hugo server -D --port 1313 --baseURL http://127.0.0.1:1313/") == 1313)
        #expect(HugoServer.port(in: "hugo server -p 1400") == 1400)
        #expect(HugoServer.port(in: "hugo server --port=1500 -D") == 1500)
        #expect(HugoServer.port(in: "hugo server -D") == nil)
        #expect(HugoServer.port(in: "hugo server --port") == nil)
        #expect(HugoServer.port(in: "tools/preview.sh") == nil)
    }

    @Test func previewAddsItsPortAndBaseURL() {
        let free = { 1316 }
        #expect(HugoServer.prepared("hugo server -D -F --renderToMemory", basePath: "/", freePort: free)
            == "hugo server -D -F --renderToMemory --port 1316 --baseURL http://127.0.0.1:1316/")
        #expect(HugoServer.prepared("hugo server -D", basePath: "/blog/", freePort: free)
            == "hugo server -D --port 1316 --baseURL http://127.0.0.1:1316/blog/")
        // Its own port is kept, and given the baseURL.
        #expect(HugoServer.prepared("hugo server -p 1400", basePath: "", freePort: free)
            == "hugo server -p 1400 --baseURL http://127.0.0.1:1400/")
        #expect(HugoServer.prepared("hugo server --baseURL http://x/", basePath: "", freePort: free)
            == "hugo server --baseURL http://x/ --port 1316")
        // Anything else runs as written.
        #expect(HugoServer.prepared("tools/preview.sh", basePath: "", freePort: free) == "tools/preview.sh")
        #expect(HugoServer.oldDefaults.contains("hugo server -D -F"))
    }

    @Test func previewQuotesTheSitesOwnValues() {
        let free = { 1316 }
        // A baseURL path or a config name is one word, never shell syntax.
        #expect(HugoServer.prepared("hugo server", basePath: "/$(touch x)/", freePort: free)
            == "hugo server --port 1316 --baseURL 'http://127.0.0.1:1316/$(touch x)/'")
        #expect(HugoServer.prepared("hugo server", basePath: "/my blog/", freePort: free)
            == "hugo server --port 1316 --baseURL 'http://127.0.0.1:1316/my blog/'")
        #expect(HugoServer.command(config: "hugo.toml", preview: "a;b'c.preview.toml")
            == #"hugo server -D -F --renderToMemory --config 'hugo.toml,a;b'\''c.preview.toml'"#)
        #expect(Shell.quoted("hugo") == "hugo")
        #expect(Shell.quoted("") == "''")
        #expect(HugoLookup.script(for: "x;y") == "printenv PATH; command -v 'x;y'")
    }

    @Test func aSitesPreviewConfig() {
        #expect(HugoServer.isPreviewConfig("hugo.preview.toml"))
        #expect(HugoServer.isPreviewConfig("site.preview.yaml"))
        #expect(!HugoServer.isPreviewConfig("hugo.toml"))
        #expect(!HugoServer.isPreviewConfig("preview.toml"))
        let toml = "[params]\nx = 1\n[[module.mounts]]\nsource = \"content\"\ntarget = \"content\"\n\n[[module.mounts]]\n  source = \"/abs/images\"\n"
        #expect(HugoServer.mountSources(inTOML: toml) == ["/abs/images"])
        #expect(HugoServer.command(config: "hugo.toml", preview: "tools/hugo.preview.toml")
            == "hugo server -D -F --renderToMemory --config hugo.toml,tools/hugo.preview.toml")
    }

    // MARK: Preview's log (T177)

    @Test func lookupFindsHugoAroundWhatAProfilePrints() {
        let path = "/usr/bin:/opt/homebrew/bin"
        let plain = HugoLookup(shell: "/bin/zsh", output: "\(path)\n/opt/homebrew/bin/hugo\n")
        #expect(plain.found == .init(path: path, hugo: "/opt/homebrew/bin/hugo"))
        let chatty = HugoLookup(shell: "/bin/zsh", output: "Welcome back\n\(path)\n/opt/homebrew/bin/hugo\nGoodbye\n")
        #expect(chatty.found == .init(path: path, hugo: "/opt/homebrew/bin/hugo"))
    }

    @Test func lookupWithoutHugoFindsNothing() {
        // The PATH line isn't hugo's path, nor is the greeting before it a PATH.
        #expect(HugoLookup(shell: "/bin/zsh", output: "Welcome back\n/usr/bin:/bin\n").found == nil)
        #expect(HugoLookup(shell: "/bin/zsh", output: "/usr/bin:/opt/hugo\n").found == nil)
        #expect(HugoLookup(shell: "/bin/zsh", output: "").found == nil)
        // An alias isn't a path.
        #expect(HugoLookup(shell: "/bin/zsh", output: "/usr/bin\nalias hugo=hugo-extended\n").found == nil)
    }

    @Test func lookupReportSaysWhatHappened() {
        let found = HugoLookup(shell: "/bin/fish", seconds: 0.25, output: "/usr/bin\n/usr/bin/hugo\n").report
        #expect(found == ["The login shell /bin/fish exited with status 0 after 0.2 s.",
                          "hugo: /usr/bin/hugo", "PATH: /usr/bin", "Its errors: none"])
        let missing = HugoLookup(shell: "/bin/fish", status: 1, output: "/usr/bin\n", errors: "config.fish: oops\n").report
        #expect(missing == ["The login shell /bin/fish exited with status 1 after 0.0 s.", "hugo wasn't found.",
                            "Its output:", "  /usr/bin", "Its errors:", "  config.fish: oops"])
        let slow = HugoLookup(shell: "/bin/fish", status: 15, signalled: true, timedOut: true, seconds: 10).report
        #expect(slow == ["The login shell /bin/fish hadn't finished after 10 s, and was stopped.", "hugo wasn't found.",
                         "Its output: none", "Its errors: none"])
        let broken = HugoLookup(shell: "/bin/nope", launchError: "No such file").report
        #expect(broken == ["The login shell /bin/nope couldn't run: No such file"])
    }

    @Test func endingNamesAStatusOrASignal() {
        #expect(HugoLog.ending(status: 1, signalled: false) == "exited with status 1")
        #expect(HugoLog.ending(status: 15, signalled: true) == "ended on signal 15 (Terminated: 15)")
    }

    @Test func logWithinItsLimitIsLeftAlone() {
        #expect(HugoLog.trimmed(Data("=== one\nout\n".utf8), limit: 100) == nil)
    }

    @Test func logOverItsLimitKeepsItsNewestWholeEntries() throws {
        let old = String(repeating: "old line\n", count: 20)
        let log = "=== first\n\(old)=== second\nnew line\n=== third\nnewest\n"
        let kept = try #require(HugoLog.trimmed(Data(log.utf8), limit: 100))
        #expect(String(decoding: kept, as: UTF8.self) == "(Older entries were trimmed.)\n=== second\nnew line\n=== third\nnewest\n")
    }

    @Test func logWithOneHugeEntryKeepsItsLastWholeLines() throws {
        let log = "=== only\n" + (1...50).map { "line \($0)\n" }.joined()
        let kept = String(decoding: try #require(HugoLog.trimmed(Data(log.utf8), limit: 40)), as: UTF8.self)
        #expect(kept.hasPrefix("(Older entries were trimmed.)\nline "))
        #expect(kept.hasSuffix("line 50\n"))
        #expect(!kept.contains("=== only"))
    }

    // MARK: Preview's error report

    private static let kind = "ERROR deprecated: kind in front matter was deprecated in Hugo v0.144.0 and subsequently removed."
    private static let partial = "ERROR error building site: render: [en v1.0.0 guest] failed to render pages: render of \"/\" failed: \"/tmp/site/layouts/index.html:45:18\": execute of template failed: template: index.html:45:18: executing \"main\" at <partial \"method/is.html\" .>: error calling partial: partial \"method/is.html\" not found"
    private static let summary = "ERROR error building site: logged 1 error(s)"

    @Test func everyErrorWithItsPlace() {
        let problems = HugoServer.problems(in: "Start building\n\(Self.kind)\nBuilt in 243 ms\n\(Self.partial)\n", folder: "/tmp/site")
        #expect(problems.map(\.place) == ["Front matter", "layouts/index.html, line 45"])
        #expect(problems[1].text == "Partial `method/is.html` not found")
        #expect(problems[0].text == "`kind` was removed in Hugo 0.144.")
    }

    @Test func theClosingCountIsNeverTheError() {
        let output = "\(Self.kind)\n\(Self.summary)\n"
        #expect(HugoServer.errorLine(in: output) == "deprecated: kind in front matter was deprecated in Hugo v0.144.0 and subsequently removed.")
        #expect(HugoServer.problems(in: output).count == 1)
        #expect(HugoServer.errorLine(in: Self.summary) == nil)
        #expect(HugoServer.errorLine(in: "Built in 2 ms\nERROR boom\nTotal in 3 ms\n") == "boom")
    }

    @Test func aCauseWithoutAPlaceKeepsItsWords() {
        #expect(HugoServer.problems(in: "Error: unknown flag: --nope\nUsage:\n  hugo\n") == [.init(text: "Unknown flag: --nope")])
        #expect(HugoServer.problems(in: "sh: hugoo: command not found\n") == [.init(text: "Sh: hugoo: command not found")])
        #expect(HugoServer.problems(in: "ERROR command error: failed to load config: \"/tmp/site/hugo.toml:1:13\": unmarshal failed: toml: basic strings cannot have new lines", folder: "/tmp/site")
            == [.init(place: "hugo.toml, line 1", text: "Basic strings cannot have new lines")])
    }

    @Test func aBrokenConfigIsTheSitesFailureThoughUsagePrints() {
        #expect(HugoServer.failure(status: 1, output: "ERROR command error: failed to load config\nUsage:\n  hugo\n") == .site)
        #expect(HugoServer.failure(status: 1, output: "Error: unknown flag: --nope\nUsage:\n  hugo\n") == .command)
    }

    @Test func versionComesFromTheBanner() {
        #expect(HugoServer.version(in: "Start\nhugo v0.163.0+extended+withdeploy darwin/arm64 BuildDate=2026-06-08\n") == "v0.163.0+extended+withdeploy darwin/arm64")
        #expect(HugoServer.version(in: "Start\n") == nil)
    }

    private func report(_ output: String, hint: HugoReport.Hint? = nil) -> HugoReport {
        .failed(.preview, site: "site", folder: "/tmp/site", command: "hugo server", output: output, status: 1, signalled: false,
                date: .now, log: "/tmp/Preview site.log", hints: [hint].compactMap(\.self))
    }

    @Test func theCardLineNamesTheCauseOrTheHint() {
        let both = report("\(Self.kind)\n\(Self.partial)\n")
        #expect(both.line == "Partial `method/is.html` not found")
        #expect(both.plainLine == "Partial method/is.html not found")
        #expect(both.meta(clock: "11:38") == "2 errors · hugo exited with status 1 · 11:38")
        #expect(report("\(Self.kind)\n\(Self.summary)\n").line == "`kind` in front matter was removed in Hugo 0.144")
        let hinted = report(Self.partial, hint: .emptyThemes([("fugu", "themes/fugu", true)]))
        #expect(hinted.line == "Theme “fugu” isn’t checked out")
        #expect(hinted.meta(clock: "11:38") == "1 error · hugo exited with status 1 · 11:38")
    }

    @Test func copyTakesTheWholeReport() {
        let hint = HugoReport.Hint.emptyThemes([("fugu", "themes/fugu", true)])
        let text = report("hugo v0.163.0 darwin/arm64 BuildDate=x\n\(Self.kind)\n\(Self.summary)\nUsage:\n", hint: hint).copyText(clock: "11:38")
        #expect(text == """
        Space Command couldn't start Preview for site
        Folder: /tmp/site
        Command: hugo server
        Hugo: v0.163.0 darwin/arm64
        Ended: exit status 1, 11:38
        Log: /tmp/Preview site.log

        Hint: themes/fugu is empty. It’s a git submodule, and this fetches it: git submodule update --init

        \(Self.kind)
        \(Self.summary)
        """)
    }

    @Test func notFindingHugoSaysWhy() {
        func notFound(_ lookup: HugoLookup) -> HugoReport {
            .notFound(lookup, site: "site", folder: "/tmp/site", date: .now, log: "/tmp/l")
        }
        let missing = notFound(HugoLookup(shell: "/bin/zsh", output: "/usr/bin\n"))
        #expect(missing.line == "Preview needs Hugo")
        #expect(missing.hints.first?.command == "brew install hugo")
        #expect(missing.meta(clock: "11:38") == "hugo wasn't found · 11:38")
        let slow = notFound(HugoLookup(shell: "/bin/zsh", timedOut: true))
        #expect(slow.line == "Your login shell took over 10 s, so Hugo wasn't found")
        #expect(slow.hints.isEmpty)
    }

    @Test func hugoSaysWhatItRemoved() {
        let output = "\(Self.kind)\nERROR deprecated: .Site.Foo was deprecated in Hugo v0.120.1 and subsequently removed. Use bar.\n\(Self.kind)\nERROR other\nWARN deprecated: x was deprecated in Hugo v0.1.0 and subsequently removed\n"
        #expect(HugoServer.removed(in: output) == [
            .init(name: "kind", isFrontMatter: true, version: "0.144"),
            .init(name: ".Site.Foo", isFrontMatter: false, version: "0.120"),
        ])
    }

    @Test func aRemovedFieldNamesTheVersionsAndPages() {
        var both = report("hugo v0.163.0+extended darwin/arm64 BuildDate=x\n\(Self.kind)\n\(Self.summary)\n",
                          hint: .emptyThemes([("fugu", "themes/fugu", false)]))
        both.addRemovedHints { removed in
            #expect(removed.name == "kind")
            return [.init(path: "content/a.md", line: 3), .init(path: "content/b.md", line: 2)]
        }
        // The theme's hint stays, and leads.
        #expect(both.hints.count == 2)
        #expect(both.line == "Theme “fugu” has an empty folder")
        #expect(both.hints[1].text == "`kind` in front matter was removed in Hugo 0.144, and this Mac has Hugo 0.163.0. 2 pages use it:")
        #expect(both.hints[1].line == nil)
        let copy = both.copyText(clock: "11:38")
        #expect(copy.contains("Hint: kind in front matter was removed in Hugo 0.144, and this Mac has Hugo 0.163.0. 2 pages use it:\n  content/a.md\n  content/b.md\n"))
    }

    @Test func aRemovedFieldWithoutPagesOrAFieldSaysSo() {
        var none = report(Self.kind)
        none.addRemovedHints { _ in [] }
        #expect(none.hints[0].text == "`kind` in front matter was removed in Hugo 0.144. No page in the site's content sets it, so it may come from a theme.")
        var other = report("hugo v0.163.0 darwin/arm64 BuildDate=x\nERROR deprecated: .Site.Foo was deprecated in Hugo v0.120.1 and subsequently removed.")
        other.addRemovedHints { _ in
            Issue.record("Only a front matter field lists pages")
            return []
        }
        #expect(other.hints[0] == .init(text: "`.Site.Foo` was removed in Hugo 0.120, and this Mac has Hugo 0.163.0."))
        // Nothing removed: no hint.
        var plain = report(Self.partial)
        plain.addRemovedHints { _ in [] }
        #expect(plain.hints.isEmpty)
    }

    @Test func emptyThemeHints() {
        let plain = HugoReport.Hint.emptyThemes([("fugu", "themes/fugu", false)])
        #expect(plain == .init(line: "Theme “fugu” has an empty folder", text: "`themes/fugu` is empty."))
        let two = HugoReport.Hint.emptyThemes([("a", "themes/a", true), ("b", "themes/b", true)])
        #expect(two?.line == "Themes “a” and “b” aren’t checked out")
        #expect(two?.command == "git submodule update --init")
        #expect(HugoReport.Hint.emptyThemes([]) == nil)
    }

    @Test func configReadsThemeAsANameOrAList() {
        #expect(HugoConfig(text: "theme = \"fugu\"\n", name: "hugo.toml").theme == ["fugu"])
        #expect(HugoConfig(text: "theme = [\"fugu\", \"blowfish\"]\n[module]\ntheme = \"no\"\n", name: "hugo.toml").theme == ["fugu", "blowfish"])
        #expect(HugoConfig(text: "theme:\n  - a\n  - b\n", name: "hugo.yaml").theme == ["a", "b"])
        #expect(HugoConfig(text: "{\"theme\": \"a\"}", name: "hugo.json").theme == ["a"])
    }

    @Test func replacementsReadFromATable() {
        #expect(HugoConfig.replacementTargets(in: "[module]\n  replacements = \"github.com/a/b -> b, github.com/c/d -> ../d\"\n# replacements = \"x -> y\"\n") == ["b", "../d"])
        #expect(HugoConfig.replacementTargets(in: "module:\n  replacements: github.com/a/b -> b\n") == ["b"])
    }
}
