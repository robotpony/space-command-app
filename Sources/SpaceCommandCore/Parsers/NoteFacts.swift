import Foundation

/// What Posts reads from a vault's note or a repo's doc: its title, and
/// whether it's a draft (docs/design/panel.md, A project picker, and
/// Projects as a tab, questions 65–66).
public struct NoteFacts: Codable, Sendable, Hashable {
    /// The front matter's `title`, else the `#` title heading, without its tags.
    public var title: String?
    /// `working_on:` or `draft: true` in the front matter, or `#draft` at
    /// file level (the title heading or a bare tag line).
    public var draft: Bool
    /// `working_on:`, shown under a draft's title.
    public var note: String?
    /// `#draft` at file level, on its own: a blog's draft rule reads it
    /// apart from `working_on:` (question 151). Nil when it isn't there.
    public var draftTag: Bool?

    public init(title: String? = nil, draft: Bool = false, note: String? = nil, draftTag: Bool? = nil) {
        self.title = title
        self.draft = draft
        self.note = note
        self.draftTag = draftTag
    }

    /// Nil when the file says nothing: no title, and not a draft.
    public init?(_ document: MarkdownDocument, frontMatter: FrontMatter?, fileTags: [Tag]) {
        let note = frontMatter?.string("working_on")
        let tagged = fileTags.contains { $0.name == "draft" }
        draft = note != nil || frontMatter?.bool("draft") == true || tagged
        draftTag = tagged ? true : nil
        self.note = note
        title = frontMatter?.string("title").map(FileFocus.displayTitle)?.nilIfEmpty ?? Self.heading(in: document)
        guard title != nil || draft else { return nil }
    }

    /// The first `#` heading's text, its tags cut out.
    static func heading(in document: MarkdownDocument) -> String? {
        guard let line = document.lines.first(where: { $0.isBody && $0.heading?.level == 1 }), let heading = line.heading else {
            return nil
        }
        var text = heading.text
        for tag in TagExtractor.tags(in: text).sorted(by: { $0.range.lowerBound > $1.range.lowerBound }) {
            text = FileFocus.cutting(tag.range, from: text)
        }
        return text.trimmingCharacters(in: .whitespaces).nilIfEmpty
    }
}
