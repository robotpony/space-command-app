import Foundation

/// Where Save to Post puts an image, and the Markdown that shows it
/// (docs/design/clipboard.md › Images, files and Save to Post). A site's
/// rule is learned from its own posts' images, shown on the card and
/// changeable in Settings › Sites; nothing is uploaded and no site script runs.
///
/// A rule is a folder, written as Settings shows it:
/// - `""`: beside the post, in its page bundle (`![alt](name.png)`).
/// - `images/<slug>`: a folder relative to the post's own folder.
/// - `/images/<slug>`: a site path; a Hugo site serves it from `static/`.
///   `<slug>` stands for the post's slug.
public enum PostImages {
    public static let slugToken = "<slug>"

    /// A Hugo site with nothing to learn from: a single-file post's images
    /// go under `static/images/<slug>/` (question 108).
    public static let hugoDefault = "/images/<slug>"
    /// A plain Markdown blog with nothing to learn from: `images/<slug>/`
    /// beside the post, linked relatively (question 5 of 2026-11-07, open).
    public static let markdownDefault = "images/<slug>"
    /// Jekyll with nothing to learn from: `assets/images/<slug>/`, served from the site's top.
    public static let jekyllDefault = "/assets/images/<slug>"
    /// Hexo without `post_asset_folder`: `source/images/<slug>/`.
    public static let hexoDefault = "/images/<slug>"

    /// A post as the rules see it: its path in its folder, whether it's a
    /// page bundle's `index.md`, and its body.
    public struct PostText: Sendable {
        public var path: String
        public var body: String
        public init(path: String, body: String) {
            self.path = path
            self.body = body
        }
    }

    /// A post's slug: a bundle's folder name, or a file's name without its extension.
    public static func slug(of path: String) -> String {
        let name = (path as NSString).lastPathComponent
        if isBundle(path) { return ((path as NSString).deletingLastPathComponent as NSString).lastPathComponent }
        // Jekyll's and a dated blog's `2026-11-05-stew.md` is `stew`.
        if StaticBlog.namedDay(name) != nil { return String((name as NSString).deletingPathExtension.dropFirst(11)) }
        return (name as NSString).deletingPathExtension
    }

    /// A leaf bundle's post: `…/<slug>/index.md`.
    public static func isBundle(_ path: String) -> Bool {
        let name = (path as NSString).lastPathComponent.lowercased()
        return ["index.md", "index.markdown"].contains(name) && path.contains("/")
    }

    /// Make it a folder post: `on-notebooks.md` becomes `on-notebooks/index.md`.
    public static func folderPost(_ path: String) -> String {
        let folder = (path as NSString).deletingPathExtension
        let ext = (path as NSString).pathExtension
        return folder + "/index." + (ext.isEmpty ? "md" : ext)
    }

    /// The images a post shows, as written: Markdown images, `<img src>`
    /// and a `figure` shortcode's `src`. Web addresses are left out.
    public static func references(in body: String) -> [String] {
        let patterns = [#"!\[[^\]]*\]\(\s*<?([^)\s>]+)>?(?:\s+"[^"]*")?\s*\)"#,
                        #"<img\b[^>]*\bsrc\s*=\s*["']([^"']+)["']"#,
                        #"\{\{<\s*figure\b[^>]*\bsrc\s*=\s*["']([^"']+)["']"#]
        var found: [String] = []
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            let range = NSRange(body.startIndex..., in: body)
            for match in regex.matches(in: body, range: range) {
                guard let r = Range(match.range(at: 1), in: body) else { continue }
                let target = String(body[r])
                if target.contains("://") || target.hasPrefix("data:") || target.hasPrefix("//") { continue }
                found.append(target)
            }
        }
        return found
    }

    /// The rule one image reference shows, for a post at `path`: its folder,
    /// with the post's slug made `<slug>`. Nil for one that climbs out (`../`).
    public static func rule(of reference: String, inPost path: String) -> String? {
        let clean = reference.split(separator: "?").first.map(String.init) ?? reference
        guard !clean.contains("../"), !clean.hasPrefix("./..") else { return nil }
        var folder = (clean as NSString).deletingLastPathComponent
        if folder.hasPrefix("./") { folder.removeFirst(2) }
        if folder == "." { folder = "" }
        let slug = slug(of: path)
        let parts = folder.split(separator: "/", omittingEmptySubsequences: false).map { $0 == slug ? Substring(slugToken) : $0 }
        return parts.joined(separator: "/")
    }

    /// The rule a site's posts follow most, newest posts first, from their
    /// image references; nil when none shows an image.
    public static func learn(from posts: [PostText]) -> String? {
        var counts: [String: Int] = [:]
        var order: [String] = []
        for post in posts {
            for rule in Set(references(in: post.body).compactMap({ rule(of: $0, inPost: post.path) })) {
                if counts[rule] == nil { order.append(rule) }
                counts[rule, default: 0] += 1
            }
        }
        // The most used; a tie goes to the one seen first, in the newer post.
        var best: String?
        for rule in order where best == nil || counts[rule, default: 0] > counts[best!, default: 0] { best = rule }
        return best
    }

    /// Whether a site lays posts out as page bundles: most of its posts are.
    public static func usesBundles(_ paths: [String]) -> Bool {
        let bundles = paths.count(where: isBundle)
        return bundles > 0 && bundles * 2 >= paths.count
    }

    /// The rule a site uses: Settings' own, else what its posts show, else
    /// its system's default (`hugo` false for a plain Markdown blog).
    public static func siteRule(setting: String?, learned: String?, hugo: Bool) -> String {
        siteRule(setting: setting, learned: learned, fallback: hugo ? hugoDefault : markdownDefault)
    }

    /// The same, with the system's own default.
    /// A setting that climbs out with `..` is passed over, as a learned rule
    /// that would is never learned: an image never lands outside the site.
    public static func siteRule(setting: String?, learned: String?, fallback: String) -> String {
        if let setting = setting?.trimmingCharacters(in: .whitespaces), !setting.isEmpty, !climbsOut(setting) {
            return normalised(setting)
        }
        return learned ?? fallback
    }

    /// Whether a rule has a `..` part, which would reach above the post or site.
    public static func climbsOut(_ rule: String) -> Bool {
        rule.split(separator: "/").contains { $0.trimmingCharacters(in: .whitespaces) == ".." }
    }

    /// A rule as typed in Settings: no trailing slash; `.` or `./` is beside the post.
    public static func normalised(_ rule: String) -> String {
        var rule = rule.trimmingCharacters(in: .whitespaces)
        while rule.count > 1, rule.hasSuffix("/") { rule.removeLast() }
        if rule == "." || rule == "./" { return "" }
        if rule.hasPrefix("./") { rule.removeFirst(2) }
        return rule
    }

    /// Where an image goes and the link that shows it.
    public struct Placement: Equatable, Sendable {
        /// Relative to the granted folder.
        public var file: String
        /// What the Markdown links: relative to the post, or a site path.
        public var link: String
        public var folder: String { (file as NSString).deletingLastPathComponent }
    }

    /// Where `name` goes for the post at `post` (granted-folder relative),
    /// on a site at `site` (granted-folder relative, `""` at the top).
    /// A bundle's images go beside it whatever the rule; a site path goes
    /// under `static/` on a Hugo site, or under the blog's folder.
    public static func placement(of name: String, post: String, rule: String, site: String, hugo: Bool) -> Placement {
        placement(of: name, post: post, rule: rule, site: site, staticDir: hugo ? "static" : "")
    }

    /// The same, with the folder a site path is served from (`static` on
    /// Hugo, `source` on Hexo, the site's top on Jekyll or a blog).
    public static func placement(of name: String, post: String, rule: String, site: String, staticDir: String) -> Placement {
        let postFolder = (post as NSString).deletingLastPathComponent
        func joined(_ parts: String...) -> String { parts.filter { !$0.isEmpty }.joined(separator: "/") }
        let slug = slug(of: post)
        // A rule that climbs out goes nowhere outside: the image goes beside the post.
        let folder = climbsOut(rule) ? "" : rule.replacingOccurrences(of: slugToken, with: slug)
        if isBundle(post) && !folder.hasPrefix("/") || folder.isEmpty {
            // Beside the post. A bundle with a relative rule keeps it inside the bundle.
            let inside = isBundle(post) && !folder.isEmpty ? folder : ""
            return Placement(file: joined(postFolder, inside, name), link: joined(inside, name))
        }
        if folder.hasPrefix("/") {
            let path = String(folder.dropFirst())
            return Placement(file: joined(site, staticDir, path, name), link: folder + "/" + name)
        }
        return Placement(file: joined(postFolder, folder, name), link: joined(folder, name))
    }

    /// Hexo's post asset folder (`post_asset_folder: true`): the image in a
    /// folder named for the post, beside it, linked by its name alone.
    public static func assetFolderPlacement(of name: String, post: String) -> Placement {
        let folder = (post as NSString).deletingPathExtension
        return Placement(file: folder + "/" + name, link: name)
    }

    /// The first free file name: the slug and a number (`sidebars-revisited-1`),
    /// past any already in `taken` (names with their extension).
    public static func suggestedName(slug: String, ext: String, taken: Set<String>) -> String {
        var number = 1
        while taken.contains("\(slug)-\(number).\(ext)".lowercased()) { number += 1 }
        return "\(slug)-\(number)"
    }

    /// A typed file name made safe: no folders, no leading dots, spaces as
    /// hyphens, and the extension Save writes. Nil when nothing's left.
    public static func fileName(_ typed: String, ext: String) -> String? {
        var stem = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = stem.lowercased()
        for known in ["png", "jpg", "jpeg", "gif", "heic", "tiff", "webp"] where lower.hasSuffix("." + known) {
            stem = String(stem.dropLast(known.count + 1))
        }
        stem = stem.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            .replacing(/\s+/, with: "-")
        while stem.hasPrefix(".") { stem.removeFirst() }
        guard !stem.isEmpty else { return nil }
        return stem + "." + ext
    }

    /// The Markdown Save to Post copies.
    public static func markdown(alt: String, link: String) -> String {
        let alt = alt.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "]", with: "\\]")
        let link = link.contains(" ") ? "<\(link)>" : link
        return "![\(alt)](\(link))"
    }

    /// How a rule reads on the card and in Settings.
    public static func describe(_ rule: String) -> String {
        rule.isEmpty ? "beside the post" : rule + "/"
    }
}
