import Foundation

/// A plain Markdown blog: any folder of dated posts, with no build system
/// to read (docs/design/posts.md › A plain Markdown blog, questions
/// 150–154). These are its rules, apart from where the files are found.
public enum MarkdownBlog {
    /// A folder needs at least this many Markdown files, over half of them
    /// dated, to be offered as a blog (question 150).
    public static let fewestPosts = 3

    /// The day a `YYYY-MM-DD-` file-name prefix gives, as `YYYY-MM-DD`
    /// (`2026-11-05-stew.md`); nil without one, or for a day that isn't one.
    /// A name that is only a date (`2026-11-05.md`) has no prefix.
    public static func namedDay(_ path: String) -> String? {
        let name = Array((path as NSString).lastPathComponent.utf8)
        guard name.count > 11, name[4] == UInt8(ascii: "-"), name[7] == UInt8(ascii: "-"), name[10] == UInt8(ascii: "-") else {
            return nil
        }
        func number(_ range: Range<Int>) -> Int? {
            var value = 0
            for byte in name[range] {
                guard (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte) else { return nil }
                value = value * 10 + Int(byte - UInt8(ascii: "0"))
            }
            return value
        }
        guard let year = number(0..<4), let month = number(5..<7), let day = number(8..<10),
              (1...12).contains(month), (1...31).contains(day) else { return nil }
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// A post's own day: `date:` in its front matter, then its file name's
    /// prefix (question 152). Nil when it has neither; the list then falls
    /// back on the file's last change, which doesn't make it dated.
    public static func day(_ path: String, post: PostFacts?) -> String? {
        post?.date ?? namedDay(path)
    }

    /// A blog's drafts: `draft: true`, `published: false`, or `#draft` at
    /// file level (question 151). `working_on:` is the draft's note, as on
    /// a Hugo site, not a draft flag on its own.
    public static func isDraft(post: PostFacts?, note: NoteFacts?) -> Bool {
        post?.draft == true || post?.published == false || note?.draftTag == true
    }

    /// Mostly dated: at least `fewestPosts` files, and more than half with
    /// a day of their own.
    public static func looksLikeBlog(files: Int, dated: Int) -> Bool {
        files >= fewestPosts && dated * 2 > files
    }

    /// A post's file name prefix, when the blog names its posts by day.
    public static func usesNamedDays(_ paths: [String]) -> Bool {
        let named = paths.filter { namedDay($0) != nil }.count
        return !paths.isEmpty && named * 2 > paths.count
    }
}

/// Publish and Unpublish on a plain Markdown blog's post (question 153):
/// the draft flags as the post keeps them, and the day it's published.
/// Nothing is built or deployed.
public extension MarkdownBlog {
    /// The draft flags off: `draft: false` (as a Hugo site's Publish
    /// writes), `published: true`, and a file-level `#draft` taken out;
    /// `date:` filled in with `day` when the post has none, in a front
    /// matter of its own when it has none either.
    static func publish(_ text: String, day: String) -> Result<String, Refusal> {
        var text = text
        var changed = false
        let frontMatter = FrontMatter(MarkdownDocument(text))
        if frontMatter?.bool("draft") == true, case .success(let set) = FrontMatterEditor.set("draft", to: "false", in: text) {
            text = set
            changed = true
        }
        if FrontMatter(MarkdownDocument(text))?.bool("published") == false,
           case .success(let set) = FrontMatterEditor.set("published", to: "true", in: text) {
            text = set
            changed = true
        }
        if let untagged = removingDraftTag(text) {
            text = untagged
            changed = true
        }
        guard changed else { return .failure(.notApplicable("Already published.")) }
        if FrontMatter(MarkdownDocument(text))?["date"] == nil {
            text = setting("date", to: day, in: text)
        }
        return .success(text)
    }

    /// Back to a draft, in the form the blog's posts use: `published:
    /// false` where they keep `published:`, else `draft: true`.
    static func unpublish(_ text: String, usesPublished: Bool) -> Result<String, Refusal> {
        guard !isDraft(post: FrontMatter(MarkdownDocument(text)).flatMap(PostFacts.init), note: nil),
              !hasDraftTag(text) else { return .failure(.notApplicable("Already a draft.")) }
        return .success(usesPublished ? setting("published", to: "false", in: text) : setting("draft", to: "true", in: text))
    }

    /// `key` set in the front matter, or a front matter made for it.
    private static func setting(_ key: String, to value: String, in text: String) -> String {
        if case .success(let set) = FrontMatterEditor.set(key, to: value, in: text) { return set }
        guard FrontMatter(MarkdownDocument(text)) == nil else { return text }
        let lines = TextLines(text)
        let newline = lines.newline
        return "---\(newline)\(key): \(value)\(newline)---\(newline)" + (text.isEmpty ? "" : newline) + text
    }

    /// Lines holding the file's `#draft`: its title heading and bare tag lines.
    private static func draftTagLines(_ document: MarkdownDocument) -> [(line: Int, tag: Tag)] {
        var found: [(Int, Tag)] = []
        var title = false
        for line in document.lines where line.isBody {
            let fileLevel: Bool
            if let heading = line.heading {
                guard heading.level == 1, !title else { continue }
                title = true
                fileLevel = true
            } else {
                fileLevel = line.listItem == nil && TagLevels.isBare(line)
            }
            if fileLevel, let tag = line.tags.first(where: { $0.name == "draft" }) { found.append((line.index, tag)) }
        }
        return found
    }

    private static func hasDraftTag(_ text: String) -> Bool {
        !draftTagLines(MarkdownDocument(text)).isEmpty
    }

    /// `text` with its file-level `#draft` cut out, and a tag line left
    /// with nothing on it taken out too; nil when it has none.
    private static func removingDraftTag(_ text: String) -> String? {
        let found = draftTagLines(MarkdownDocument(text))
        guard !found.isEmpty else { return nil }
        var lines = TextLines(text)
        for (line, tag) in found.reversed() {
            let cut = FileFocus.cutting(tag.range, from: lines[line])
            if cut.allSatisfy(\.isWhitespace) {
                lines.lines.remove(at: line)
            } else {
                lines[line] = cut
            }
        }
        return lines.text
    }
}

/// New post on a plain Markdown blog (question 154): one file beside the
/// newest post, named from the title, with the fields its posts use.
public extension MarkdownBlog {
    /// `stew.md`, or `2026-11-05-stew.md` for a blog that names its posts by day.
    static func fileName(title: String, day: String, namedDays: Bool) -> String {
        let slug = HugoNewPost.slug(title)
        return (namedDays ? day + "-" : "") + (slug.isEmpty ? "untitled" : slug) + ".md"
    }

    /// A draft in the newest post's format: its title, the blog's draft
    /// flag (`published: false` or `draft: true`), then the newest post's
    /// other fields, empty. `date:` waits for Publish (question 153).
    static func draft(title: String, newest: String?, usesPublished: Bool) -> String {
        let format = HugoNewPost.format(archetype: nil, post: newest)
        let delimiter = format == .toml ? "+++" : "---"
        let assign = format == .toml ? " = " : ": "
        var lines = [delimiter, "title\(assign)\(HugoNewPost.quoted(title))",
                     usesPublished ? "published\(assign)false" : "draft\(assign)true"]
        let own: Set<String> = ["title", "date", "publishDate", "draft", "published", "working_on"]
        if let newest, let frontMatter = FrontMatter(MarkdownDocument(newest)) {
            for field in frontMatter.fields where !own.contains(field.key) {
                lines.append(field.key + assign + (field.list != nil ? "[]" : "\"\""))
            }
        }
        lines.append(delimiter)
        return lines.joined(separator: "\n") + "\n\n"
    }
}
