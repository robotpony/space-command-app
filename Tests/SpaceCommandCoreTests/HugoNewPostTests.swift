import Foundation
import Testing
@testable import SpaceCommandCore

@Suite struct HugoNewPostTests {
    @Test func slugsFoldAccentsAndJoinWords() {
        #expect(HugoNewPost.slug("Crème Brûlée, Again!") == "creme-brulee-again")
        #expect(HugoNewPost.slug("  Sidebars,   revisited ") == "sidebars-revisited")
        #expect(HugoNewPost.slug("Bruce's 2nd post") == "bruces-2nd-post")
        #expect(HugoNewPost.slug("—") == "")
    }

    @Test func sectionsLeadWithTheNewestAndFollowTheirHabit() {
        let paths = ["notes/quick.md", "posts/stew/index.md", "posts/bread/index.md", "notes/older.md",
                     "posts/single.md", "essays/technique/braise.md", "about.md"]
        #expect(HugoNewPost.sections(of: paths) == [
            .init(path: "notes", bundles: false), .init(path: "posts", bundles: true),
            .init(path: "essays/technique", bundles: false), .init(path: "", bundles: false),
        ])
        #expect(HugoNewPost.path(section: "posts", slug: "stew", bundle: true) == "posts/stew/index.md")
        #expect(HugoNewPost.path(section: "", slug: "stew", bundle: false) == "stew.md")
        #expect(HugoNewPost.archetypeCandidates(section: "essays/technique")
            == ["archetypes/essays/index.md", "archetypes/essays.md", "archetypes/default.md"])
    }

    @Test func formatFollowsTheArchetypeThenThePosts() {
        #expect(HugoNewPost.format(archetype: "+++\ntitle = ''\n+++\n", post: "---\n") == .toml)
        #expect(HugoNewPost.format(archetype: nil, post: "+++\ntitle = 'x'\n+++\n") == .toml)
        #expect(HugoNewPost.format(archetype: "No front-matter", post: nil) == .yaml)
    }

    @Test func aDraftWithoutHugoKeepsWhatHasNoTemplate() throws {
        let date = try #require(ISO8601DateFormatter().date(from: "2026-10-21T19:45:00Z"))
        let zone = try #require(TimeZone(identifier: "America/Vancouver"))
        let archetype = "---\ntitle: \"{{ replace .File.ContentBaseName \"-\" \" \" | title }}\"\ndate: {{ .Date }}\ndraft: true\ncategories:\n  - food\nsummary: \"{{ .Name }}\"\nworking_on: Outline\n---\n\nIntro here.\n{{< figure src=\"x\" >}}\n"
        #expect(HugoNewPost.draft(title: "Stew \"night\"", date: date, timeZone: zone, format: .yaml, archetype: archetype) == """
            ---
            title: "Stew \\"night\\""
            date: 2026-10-21T12:45:00-07:00
            draft: true
            categories:
              - food
            working_on: Outline
            ---

            Intro here.

            """)
        #expect(HugoNewPost.draft(title: "Stew", date: date, timeZone: zone, format: .toml) == """
            +++
            title = "Stew"
            date = 2026-10-21T12:45:00-07:00
            draft = true
            +++

            """)
    }

    @Test func hugosTextGetsTheTitleAsTyped() {
        #expect(HugoNewPost.adjusted("+++\ntitle = 'Creme Brulee'\ndate = '2026-10-21'\n+++\n", title: "Crème brûlée")
            == "+++\ntitle = \"Crème brûlée\"\ndate = '2026-10-21'\ndraft = true\n+++\n")
        #expect(HugoNewPost.adjusted("---\ndraft: true\n---\nBody\n", title: "Stew")
            == "---\ntitle: \"Stew\"\ndraft: true\n---\nBody\n")
    }

    @Test func summaryNamesOnlyTheSectionsThatDiffer() {
        let files = [HugoNewPost.Section(path: "drinks", bundles: false), .init(path: "methods", bundles: false)]
        #expect(HugoNewPost.summary(files, layout: .matchSection) == "Single files everywhere")
        #expect(HugoNewPost.summary(files + [.init(path: "recipes", bundles: true)], layout: .matchSection)
            == "Single files, except recipes/ (folders)")
        #expect(HugoNewPost.summary([.init(path: "posts", bundles: true), .init(path: "essays", bundles: true),
                                     .init(path: "notes", bundles: false), .init(path: "", bundles: false),
                                     .init(path: "links", bundles: true), .init(path: "talks", bundles: true)], layout: .matchSection)
            == "Folders, except notes/ and the top level (single files)")
        #expect(HugoNewPost.summary(files, layout: .folders) == "Folders everywhere")
        #expect(HugoNewPost.summary(files + [.init(path: "recipes", bundles: true)], layout: .singleFiles) == "Single files everywhere")
    }
}
