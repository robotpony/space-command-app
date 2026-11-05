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
