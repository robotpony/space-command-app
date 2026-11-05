import Testing
@testable import SpaceCommandCore

/// A plain Markdown blog's rules (docs/design/posts.md › A plain Markdown blog).
struct MarkdownBlogTests {
    @Test func aFileNamesDayIsItsPrefix() {
        #expect(MarkdownBlog.namedDay("news/2026-11-05-a-good-stew.md") == "2026-11-05")
        #expect(MarkdownBlog.namedDay("2026-11-05.md") == nil)
        #expect(MarkdownBlog.namedDay("2026-13-05-no.md") == nil)
        #expect(MarkdownBlog.namedDay("stew-2026-11-05.md") == nil)
    }

    @Test func dateComesBeforeTheName() {
        #expect(MarkdownBlog.day("2026-11-05-stew.md", post: PostFacts(date: "2026-10-01")) == "2026-10-01")
        #expect(MarkdownBlog.day("2026-11-05-stew.md", post: nil) == "2026-11-05")
        #expect(MarkdownBlog.day("stew.md", post: PostFacts(title: "Stew")) == nil)
    }

    @Test func draftsAreDraftPublishedFalseOrTheTag() {
        #expect(MarkdownBlog.isDraft(post: PostFacts(draft: true), note: nil))
        var unpublished = PostFacts(title: "A")
        unpublished.published = false
        #expect(MarkdownBlog.isDraft(post: unpublished, note: nil))
        #expect(MarkdownBlog.isDraft(post: nil, note: NoteFacts(title: "A", draft: true, note: nil, draftTag: true)))
        // working_on: alone is a note, not a draft.
        #expect(!MarkdownBlog.isDraft(post: PostFacts(title: "A", note: "more"), note: NoteFacts(title: "A", draft: true, note: "more")))
    }

    @Test func mostlyDatedMeansThreeAndOverHalf() {
        #expect(MarkdownBlog.looksLikeBlog(files: 3, dated: 2))
        #expect(!MarkdownBlog.looksLikeBlog(files: 2, dated: 2))
        #expect(!MarkdownBlog.looksLikeBlog(files: 4, dated: 2))
    }

    func published(_ text: String) -> String? {
        if case .success(let out) = MarkdownBlog.publish(text, day: "2026-11-05") { return out }
        return nil
    }

    @Test func publishTakesEachDraftFlagOffAndFillsInTheDay() {
        #expect(published("---\ntitle: A\ndraft: true\n---\n\nBody.\n") == "---\ntitle: A\ndraft: false\ndate: 2026-11-05\n---\n\nBody.\n")
        #expect(published("---\ntitle: A\ndate: 2026-10-01\npublished: false\n---\n") == "---\ntitle: A\ndate: 2026-10-01\npublished: true\n---\n")
        // A file-level #draft, on the title or a tag line, comes out; with no
        // front matter, one is made for the day.
        #expect(published("# Sketch #draft\n\nIdeas.\n") == "---\ndate: 2026-11-05\n---\n\n# Sketch\n\nIdeas.\n")
        #expect(published("Ideas.\n\n#draft\n") == "---\ndate: 2026-11-05\n---\n\nIdeas.\n\n")
        // A list item's #draft isn't the file's.
        #expect(published("- [ ] Finish #draft\n") == nil)
        #expect(published("---\ntitle: A\n---\n") == nil)
    }

    @Test func unpublishWritesTheFormTheBlogUses() {
        func unpublished(_ text: String, _ usesPublished: Bool) -> String? {
            if case .success(let out) = MarkdownBlog.unpublish(text, usesPublished: usesPublished) { return out }
            return nil
        }
        #expect(unpublished("---\ntitle: A\ndraft: false\n---\n", false) == "---\ntitle: A\ndraft: true\n---\n")
        #expect(unpublished("---\ntitle: A\npublished: true\n---\n", true) == "---\ntitle: A\npublished: false\n---\n")
        #expect(unpublished("Plain.\n", false) == "---\ndraft: true\n---\n\nPlain.\n")
        #expect(unpublished("---\ndraft: true\n---\n", false) == nil)
    }

    @Test func aNewPostIsNamedAndFilledAsTheBlogsPostsAre() {
        #expect(MarkdownBlog.fileName(title: "A good stew!", day: "2026-11-05", namedDays: false) == "a-good-stew.md")
        #expect(MarkdownBlog.fileName(title: "A good stew!", day: "2026-11-05", namedDays: true) == "2026-11-05-a-good-stew.md")
        let newest = "---\ntitle: Old\ndate: 2026-10-01\nauthor: Bruce\ntags: [bread]\n---\n\nBody.\n"
        #expect(MarkdownBlog.draft(title: "New", newest: newest, usesPublished: false)
            == "---\ntitle: \"New\"\ndraft: true\nauthor: \"\"\ntags: []\n---\n\n")
        #expect(MarkdownBlog.draft(title: "New", newest: "+++\ntitle = \"Old\"\n+++\n", usesPublished: true)
            == "+++\ntitle = \"New\"\npublished = false\n+++\n\n")
        #expect(MarkdownBlog.draft(title: "New", newest: nil, usesPublished: false) == "---\ntitle: \"New\"\ndraft: true\n---\n\n")
    }
}
