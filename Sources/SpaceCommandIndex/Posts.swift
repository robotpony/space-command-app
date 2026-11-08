import Foundation
import SpaceCommandCore

/// A Hugo site the index found, with every post in its content folder. A
/// site that's a project shows its posts unless hidden; one nested inside
/// another project waits for the user's Show Posts. Both are kept app-side.
public struct HugoSite: Hashable, Sendable {
    public var ref: RootPath
    public var name: String
    /// The project it sits inside, for a nested site (a theme's `exampleSite`).
    public var nestedIn: RootPath?
    /// Relative to the site: `contentDir`, or `content`.
    public var contentDir: String
    /// The config file read first, relative to the site.
    public var configFile: String?
    /// Where it's published, from `baseURL`.
    /// The front-matter key its drafts' notes come from.
    public var noteField = PostFacts.defaultNoteField
    public var baseURL: URL?
    /// Newest first; undated posts last, by title.
    public var posts: [Post]
    /// Hugo, or a plain Markdown blog (question 150).
    public var system: SiteSystem = .hugo
    /// A blog whose posts mostly keep `published:` rather than `draft:`,
    /// so Unpublish writes `published: false` (question 153).
    public var usesPublished = false
    /// A blog whose posts are mostly named by day (`2026-11-05-stew.md`).
    public var namedDays = false
    /// Where its build goes, relative to the site: Hugo's `public`,
    /// Jekyll's `_site` (`destination`), Hexo's `public` (`public_dir`).
    public var outputDir = "public"
    /// Where files served as they are live, for an image at a site path:
    /// Hugo's `static`, Hexo's `source` (`source_dir`), Jekyll's top.
    public var staticDir = "static"
    /// Hexo's `post_asset_folder: true`: each post's images in a folder by its name.
    public var postAssets = false
    /// Hexo's `new_post_name`, which Publish names a post by.
    public var newPostName: String?
    /// Where New post writes a draft, relative to the root: Jekyll's and
    /// Hexo's `_drafts`; nil beside the newest post (a blog) or by section (Hugo).
    public var draftsFolder: String?
    /// Where Publish moves a draft to, relative to the root: `_posts`.
    public var postsFolder: String?
    /// Jekyll's `permalink`, to make a post's page path again when it moves.
    public var permalink: String?
    /// The folder the site builds from, when it isn't `ref`: an Eleventy
    /// blog's site, which Preview runs in and Live looks under.
    public var buildRoot: RootPath?
    /// A blog you made one with Treat as Blog (or `.spacecommand.toml`),
    /// rather than one found: it shows unless hidden, and Stop Treating as
    /// Blog takes it back.
    public var chosenBlog = false

    /// An Astro collection whose posts keep `draft:`; one that doesn't has
    /// no drafts, so every post goes live on the next build (question 9).
    public var usesDraft = true
    /// The date field Publish fills in: Astro's `pubDate`, or what the posts use.
    public var dateKey = "date"

    public var buildRef: RootPath { buildRoot ?? ref }
    /// Shown unless hidden, as a blog you chose or a plain one is.
    public var isChosen: Bool { system == .markdown || chosenBlog }

    public var drafts: [Post] { posts.filter(\.isDraft) }
    public var published: [Post] { posts.filter { !$0.isDraft } }
}

public struct Post: Hashable, Sendable {
    public var file: RootPath
    public var title: String
    /// The start of its `date:` day; nil when it has none.
    public var date: Date?
    public var isDraft: Bool
    /// `working_on:`, shown in place of the section and date.
    public var note: String?
    /// The post's last folder (`technique-essays`); nil at the top.
    public var section: String?
    /// Its page, relative to the site's `baseURL` (`essays/stew/`), from
    /// its path and its `slug:` or `url:`.
    public var pagePath = ""
    /// When its file last changed, so a view of its body (the expanded
    /// row's intro) reads it again after an edit.
    public var modified: Date?
    /// Its title carries `#focus` (the shown title doesn't).
    public var titleFocus = false
}

enum PostIndex {
    /// The site's config, from the files Hugo reads: a top-level file wins
    /// over the config folder's, key by key. Also returns the first file read.
    static func config(site: URL) -> (config: HugoConfig, file: String?) {
        HugoConfig.candidates.reduce((HugoConfig(), nil)) { found, name in
            guard let data = try? Data(contentsOf: site.appending(path: name)), let text = FileText.decode(data) else {
                return found
            }
            return (found.config.merged(with: HugoConfig(text: text, name: name)), found.file ?? name)
        }
    }

    /// The site's posts, from the indexed files under its content folder.
    /// `absolute` gives a file's full path, which `ignoreFiles` is matched
    /// against, as Hugo does.
    /// `noteField` names the front-matter key a draft's note comes from.
    static func site(_ ref: RootPath, name: String, nestedIn: RootPath? = nil, config: HugoConfig,
                     configFile: String? = nil, noteField: String = PostFacts.defaultNoteField,
                     files: [FileRecord], absolute: (String) -> String) -> HugoSite {
        let configured = config.contentDir?.trimmingCharacters(in: CharacterSet(charactersIn: "/")) ?? ""
        let contentDir = configured.isEmpty ? "content" : configured
        let prefix = (ref.path.isEmpty ? "" : ref.path + "/") + contentDir + "/"
        let ignores = (config.ignoreFiles ?? []).compactMap { try? Regex($0) }
        let posts = files.compactMap { file -> Post? in
            guard file.rootID == ref.root, file.path.hasPrefix(prefix) else { return nil }
            let inside = String(file.path.dropFirst(prefix.count))
            guard HugoContent.isPost(inside) else { return nil }
            if !ignores.isEmpty {
                let full = absolute(file.path)
                if ignores.contains(where: { full.contains($0) }) { return nil }
            }
            let facts = file.post ?? PostFacts()
            return Post(file: file.rootPath, title: facts.title ?? HugoContent.fallbackTitle(of: inside),
                        date: facts.date.flatMap(HealthCheck.date), isDraft: facts.draft,
                        note: facts.draft ? facts.note(field: noteField) : nil, section: HugoContent.section(of: inside),
                        pagePath: HugoContent.pagePath(of: inside, slug: facts.fields?["slug"], url: facts.fields?["url"]),
                        modified: Date(timeIntervalSince1970: file.mtime), titleFocus: facts.titleFocus == true)
        }
        let baseURL = config.baseURL.flatMap(URL.init(string:)).flatMap { $0.scheme?.hasPrefix("http") == true ? $0 : nil }
        return HugoSite(ref: ref, name: name, nestedIn: nestedIn, contentDir: contentDir, configFile: configFile,
                        noteField: noteField,
                        baseURL: baseURL, posts: posts.sorted(by: newestFirst))
    }

    static func newestFirst(_ a: Post, _ b: Post) -> Bool {
        switch (a.date, b.date) {
        case let (a?, b?) where a != b: a > b
        case (_?, nil): true
        case (nil, _?): false
        default: a.title.localizedStandardCompare(b.title) == .orderedAscending
        }
    }
}
