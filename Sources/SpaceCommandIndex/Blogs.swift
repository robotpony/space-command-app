import Foundation
import SpaceCommandCore

/// Which system a site's posts are read for: what its rows offer, and how
/// New post and Publish write (docs/design/posts.md › A plain Markdown blog).
public enum SiteSystem: String, Hashable, Sendable, CaseIterable {
    case hugo
    /// A folder of dated Markdown posts, with no build to read.
    case markdown
    /// Jekyll and Hexo: their own folders for posts and drafts, and a build
    /// (docs/design/posts.md › Other blogging systems).
    case jekyll
    case hexo
    /// A blog folder in an Eleventy site, with its build.
    case eleventy
    /// A content collection of an Astro site, with its build.
    case astro

    public var title: String {
        switch self {
        case .hugo: "Hugo"
        case .markdown: "Markdown"
        case .jekyll: "Jekyll"
        case .hexo: "Hexo"
        case .eleventy: "Eleventy"
        case .astro: "Astro"
        }
    }

    /// "a blog", "a Hugo site", "an Eleventy site", for the cards that offer one.
    public var kindPhrase: String {
        switch self {
        case .markdown: "a blog"
        case .eleventy: "an Eleventy site"
        case .astro: "an Astro site"
        default: "a \(title) site"
        }
    }

    /// Whether the site has an address and a build: View on site and Preview.
    public var builds: Bool { self != .markdown }

    /// Jekyll's and Hexo's rules, for the systems that have them.
    public var staticKind: StaticBlog.Kind? {
        switch self {
        case .jekyll: .jekyll
        case .hexo: .hexo
        default: nil
        }
    }
}

/// "**notes** looks like a blog": a folder whose Markdown files are mostly
/// dated, offered and never assumed (question 150).
public struct BlogSuggestion: Hashable, Sendable {
    public var folder: RootPath
    /// Its Markdown files, as a blog would list them, and how many are dated.
    public var posts: Int
    public var dated: Int
    /// An Astro site's content collection, offered as one of several.
    public var astro = false

    static let dismissalKind = "treatAsBlog"
}

public extension RootPath {
    /// The folder this file would be a blog post of, for Treat as Blog on
    /// a note; nil for a file that's never a post.
    var blogFolder: RootPath? {
        BlogIndex.folder(of: path).map { RootPath(root: root, path: $0) }
    }
}

/// Finding plain Markdown blogs and reading their posts.
enum BlogIndex {
    /// The folder a file would be a post of: the one it's in, or the one
    /// above a year folder (`news/2024/stew.md` is `news`'s). Nil for a file
    /// that's never a post: the task files, the changelog, a README or an
    /// index page.
    static func folder(of path: String) -> String? {
        guard Writing.isMarkdown(path), !Writing.isLeftOut(path) else { return nil }
        let name = (path as NSString).lastPathComponent.lowercased()
        guard !["readme.md", "index.md", "_index.md", "readme.markdown"].contains(name) else { return nil }
        let parent = (path as NSString).deletingLastPathComponent
        let last = (parent as NSString).lastPathComponent
        if last.count == 4, last.allSatisfy(\.isASCII), last.allSatisfy(\.isNumber) {
            return (parent as NSString).deletingLastPathComponent
        }
        return parent
    }

    /// Folders never offered: fixtures and tests, where dated files are samples.
    static let leftOut: Set<String> = ["test", "tests", "testdata", "fixtures", "node_modules", "exampleSite"]

    static func isLeftOut(_ folder: String) -> Bool {
        folder.split(separator: "/").contains { leftOut.contains($0.lowercased()) || leftOut.contains(String($0)) }
    }

    /// Every folder whose Markdown files are mostly dated, outside Hugo
    /// sites, with its counts.
    static func candidates(_ files: [FileRecord], root: RootID, sites: [RootPath]) -> [BlogSuggestion] {
        var counts: [String: (posts: Int, dated: Int)] = [:]
        for file in files where file.rootID == root {
            guard let folder = folder(of: file.path), !isLeftOut(folder) else { continue }
            guard !sites.contains(where: { $0.contains(file.rootPath) }) else { continue }
            var count = counts[folder, default: (0, 0)]
            count.posts += 1
            if MarkdownBlog.day(file.path, post: file.post) != nil { count.dated += 1 }
            counts[folder] = count
        }
        return counts.compactMap { folder, count in
            MarkdownBlog.looksLikeBlog(files: count.posts, dated: count.dated)
                ? BlogSuggestion(folder: RootPath(root: root, path: folder), posts: count.posts, dated: count.dated) : nil
        }
        .sorted { $0.folder < $1.folder }
    }

    /// A blog's posts: its Markdown files and its year folders', newest
    /// first by their own day, else their last change (question 152).
    static func site(_ ref: RootPath, name: String, nestedIn: RootPath?, files: [FileRecord]) -> HugoSite {
        let posts = files.compactMap { file -> Post? in
            guard file.rootID == ref.root, folder(of: file.path) == ref.path else { return nil }
            let facts = file.post
            let modified = Date(timeIntervalSince1970: file.mtime)
            let draft = MarkdownBlog.isDraft(post: facts, note: file.note)
            let date = MarkdownBlog.day(file.path, post: facts).flatMap(HealthCheck.date) ?? Calendar.current.startOfDay(for: modified)
            return Post(file: file.rootPath, title: facts?.title ?? file.note?.title ?? title(from: file.path),
                        date: date, isDraft: draft, note: draft ? facts?.note ?? file.note?.note : nil,
                        section: nil, pagePath: "", modified: modified, titleFocus: facts?.titleFocus == true)
        }
        let members = files.filter { $0.rootID == ref.root && folder(of: $0.path) == ref.path }
        var site = HugoSite(ref: ref, name: name, nestedIn: nestedIn, contentDir: "", configFile: nil,
                            baseURL: nil, posts: posts.sorted(by: PostIndex.newestFirst), system: .markdown)
        site.usesPublished = members.count { $0.post?.published != nil } * 2 > members.count { $0.post != nil }
        site.namedDays = MarkdownBlog.usesNamedDays(members.map(\.path))
        return site
    }

    /// `2026-11-05-a-good-stew.md` reads "A good stew".
    static func title(from path: String) -> String {
        var name = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
        if MarkdownBlog.namedDay(name + ".md") != nil { name = String(name.dropFirst(11)) }
        let words = name.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ")
            .trimmingCharacters(in: .whitespaces)
        guard let first = words.first else { return name }
        return first.uppercased() + words.dropFirst()
    }
}
