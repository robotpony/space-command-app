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
}
