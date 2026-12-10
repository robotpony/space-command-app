import Testing
@testable import SpaceCommandCore

@Suite struct ClipboardTests {
    @Test func detectionSuggestsOneTransform() {
        let wrapped = "  The scanner keeps the **last FSEvents ID** per root, so a\n  restart replays only what changed."
        #expect(ClipAnalysis.of(wrapped).hint == "Hard-wrapped Markdown")
        #expect(ClipAnalysis.of(wrapped).suggested == [.unwrap, .unindent])
        #expect(ClipAnalysis.of(wrapped, unindentByDefault: false).suggested == [.unwrap])
        #expect(ClipAnalysis.of("$ swift build\n$ swift test").suggested == [.stripPrompts])
        #expect(ClipAnalysis.of("scan --> cache --> render\n  ^           |").suggested == [.verbatim])
        #expect(ClipAnalysis.of("Ship 0.2 first -- it's close").suggested == [.typography])
        #expect(ClipAnalysis.of("Check the privacy prompt").offered.isEmpty)
        #expect(ClipAnalysis.of("- one\n- two").hint == nil)
        #expect(ClipAnalysis.of("Docs", rich: true, links: true) == ClipAnalysis(
            hint: "Rich text with a link", offered: [.markdown, .plain, .typography], suggested: [.markdown], looksLikeCode: false))
    }

    @Test func unwrapJoinsParagraphsButNotListsOrCode() {
        let text = "  One line\n  goes on.\n\n  - item\n  - item two\n  ```\n  keep\n  this\n  ```"
        // The list and the fence are blocks of their own, so a blank line comes between them.
        #expect(ClipTransform.unwrap(text) == "One line goes on.\n\n- item\n- item two\n\n```\nkeep\nthis\n```")
    }

    @Test func unwrapStartsEachParagraphAtTheMargin() {
        // An indented paragraph beside one at the margin, as a terminal or a
        // first-line indent leaves them.
        let text = "At the margin,\nwrapped.\n\n  Indented by two,\n  wrapped too.\n\n    First-line indent,\nthen the margin."
        #expect(ClipTransform.unwrap(text)
                == "At the margin, wrapped.\n\nIndented by two, wrapped too.\n\nFirst-line indent, then the margin.")
    }

    @Test func unwrapKeepsIndentedCode() {
        let text = "Run this:\n\n    let a = 1\n    let b = 2\n\nThen it\nworks."
        #expect(ClipTransform.unwrap(text) == "Run this:\n\n    let a = 1\n    let b = 2\n\nThen it works.")
    }

    @Test func plainDropsMarks() {
        #expect(ClipTransform.plain("# Title\nSee **this** and *that*, [docs](https://x.y), `code`, snake_case_name.")
            == "Title\nSee this and that, docs, code, snake_case_name.")
    }

    @Test func typographyLeavesCodeAlone() {
        #expect(ClipTransform.typography("Ship it -- it's \"close\"... then -> `a -- b`")
            == "Ship it — it’s “close”… then → `a -- b`")
        #expect(ClipTransform.typography("```\nx -- y\n```") == "```\nx -- y\n```")
    }

    @Test func clashesAndOrder() {
        let on = ClipTransform.toggling(.verbatim, in: [.unwrap, .typography])
        #expect(on == [.verbatim])
        #expect(ClipTransform.toggling(.plain, in: [.markdown]) == [.plain])
        #expect(ClipTransform.apply([.stripPrompts, .verbatim], to: "$ ls  \n") == "```\nls\n```")
    }

    @Test func richRunsBecomeMarkdown() {
        let runs = [ClipFormats.Run("Bookmarks", link: "https://a.b"), ClipFormats.Run(" keep "), ClipFormats.Run("access", bold: true),
                    ClipFormats.Run(".\n•\tOne\n")]
        #expect(ClipFormats.markdown(runs) == "[Bookmarks](https://a.b) keep **access**.\n- One")
    }

    @Test func markdownBecomesHTML() {
        #expect(ClipFormats.html("Hi **there** [a](https://a.b)\nnext\n\n- one\n- two\n\n```\nx < y\n```")
            == "<p>Hi <strong>there</strong> <a href=\"https://a.b\">a</a><br>next</p>\n<ul><li>one</li><li>two</li></ul>\n"
               + "<pre style=\"font-family: Menlo, monospace\">x &lt; y</pre>")
    }

    @Test func slackFormat() {
        #expect(ClipTransform.slack("## Plan\n**Ship** it, *soon*, ~~not~~ [docs](https://a.b) `**x**`")
            == "*Plan*\n*Ship* it, _soon_, ~not~ [docs](https://a.b) `**x**`")
        #expect(ClipTransform.slack("***both*** here") == "_*both*_ here")
        #expect(ClipTransform.slack("```\n**kept**\n```") == "```\n**kept**\n```")
    }

    @Test func notionCleanUp() {
        #expect(ClipTransform.notion("See [[My Page]] and [[B|beta]] here: ![[diagram.svg]] above")
            == "See My Page and beta here:  above")
        #expect(ClipTransform.notion("> [!note] Important thing") == "> **Note:** Important thing")
        #expect(ClipTransform.notion("> [!warning]") == "> **Warning**")
        #expect(ClipTransform.notion("- [ ] Fix API #todo #p1 #backend") == "- [ ] Fix API #backend")
        #expect(ClipTransform.notion("Later #idea") == "Later")
        // Only real tags go: a URL's fragment, inline code and a longer word stay (review 2026-12-08).
        #expect(ClipTransform.notion("See https://x.org/a#todo and `#p1` #todo") == "See https://x.org/a#todo and `#p1`")
        #expect(ClipTransform.notion("[the docs](https://x.org/#focus) #ideas-board") == "[the docs](https://x.org/#focus) #ideas-board")
        #expect(ClipTransform.notion("Soon #snooze/2026-12-20 #p2") == "Soon")
        #expect(ClipTransform.notion("## My Section\n**bold** and *italic*") == "## My Section\n**bold** and *italic*")
    }

    @Test func slackAndNotionAreOffered() {
        #expect(ClipAnalysis.of("Fix the bug #todo, see [[Notes]]").suggested == [.notion])
        #expect(ClipAnalysis.of("Ship **this** today").offered == [.markdown, .slack, .plain, .typography])
        #expect(ClipTransform.toggling(.slack, in: [.markdown, .notion]) == [.slack, .notion])
        #expect(ClipTransform.apply([.notion, .slack], to: "**Do** [[it]] #todo") == "*Do* it")
    }

    @Test func markdownStyles() {
        let text = "## Plan\n* one *now*\n+ two __big__\nSee [docs](https://a.b) and `**code**`.\n```\n## kept\n```"
        #expect(MarkdownStyle.standard.apply(to: text)
            == "## Plan\n- one *now*\n- two **big**\nSee [docs](https://a.b) and `**code**`.\n```\n## kept\n```")
        #expect(MarkdownStyle.boldHeadings.apply(to: "### Plan\n- x") == "**Plan**\n- x")
        #expect(MarkdownStyle.stars.apply(to: "- one\n  - two") == "* one\n  * two")
        #expect(MarkdownStyle.plainLinks.apply(to: "# Plan\n**Ship** *it*: [docs](https://a.b), [https://c.d](https://c.d)")
            == "Plan\n__Ship__ _it_: docs (https://a.b), https://c.d")
        #expect(ClipTransform.apply([.markdown], to: "# A", style: .boldHeadings) == "**A**")
    }
}

@Suite struct LinkCleanerTests {
    @Test func aCopyThatsOneLink() {
        #expect(LinkCleaner.link(in: "  https://example.com/a?b=1\n") != nil)
        #expect(LinkCleaner.link(in: "mailto:me@example.com") != nil)
        #expect(LinkCleaner.link(in: "see https://example.com") == nil)
        #expect(LinkCleaner.link(in: "ftp://example.com") == nil)
        #expect(LinkCleaner.link(in: "https://") == nil)
        #expect(LinkCleaner.link(in: "/Users/me/notes.md") == nil)
    }

    @Test func trackingComesOutAndTheRestStays() {
        #expect(LinkCleaner.clean("https://a.com/p?id=7&utm_source=x&UTM_Medium=y&fbclid=z#top") == "https://a.com/p?id=7#top")
        #expect(LinkCleaner.clean("https://a.com/p?utm_source=x") == "https://a.com/p")
        #expect(LinkCleaner.clean("https://a.com/p?q=a%20b&gclid=1") == "https://a.com/p?q=a%20b")
        #expect(LinkCleaner.clean("https://a.com/p?id=7") == "https://a.com/p?id=7")
        #expect(LinkCleaner.clean("https://a.com/p?id=7&ref=me", removing: ["ref"]) == "https://a.com/p?id=7")
        #expect(LinkCleaner.clean("not a link?utm_source=x") == "not a link?utm_source=x")
    }

    @Test func aLinkWithTrackingOpensWithCleanLinkOn() {
        let tracked = ClipAnalysis.of("https://a.com/p?utm_source=x")
        #expect(tracked.offered == [.cleanLink])
        #expect(tracked.suggested == [.cleanLink])
        #expect(tracked.hint == "Link with tracking")
        let plain = ClipAnalysis.of("https://a.com/p")
        #expect(plain.offered.isEmpty)
        #expect(plain.hint == "Link")
        #expect(ClipTransform.apply(tracked.suggested, to: "https://a.com/p?utm_source=x") == "https://a.com/p")
    }
}
