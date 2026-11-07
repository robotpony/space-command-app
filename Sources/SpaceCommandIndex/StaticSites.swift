import Foundation
import SpaceCommandCore

/// Finding Jekyll and Hexo sites, by their own files, and reading their
/// posts and drafts (docs/design/posts.md › Other blogging systems). A
/// site's config is read as text for plain values; nothing of it runs.
enum StaticSiteIndex {
    /// The folders that are a Jekyll or Hexo site, by what's recorded about
    /// each: a Hexo site's `_config.yml` beside a `package.json` naming
    /// Hexo; a Jekyll site's `_config.*` with a `_posts/` in it, or in a
    /// folder of it. `read` gives a file's text, relative to the root.
    static func find(markers: [String: [String]], read: (String) -> String?) -> [(path: String, system: SiteSystem)] {
        var found: [(String, SiteSystem)] = []
        for (path, own) in markers.sorted(by: { $0.key < $1.key }) {
            let file = { (name: String) in path.isEmpty ? name : path + "/" + name }
            let configs = StaticBlog.jekyllConfigs.filter(own.contains)
            guard !configs.isEmpty else { continue }
            if own.contains("package.json"), let package = read(file("package.json")), StaticBlog.isHexoPackage(package),
               configs.contains(where: StaticBlog.hexoConfigs.contains) {
                found.append((path, .hexo))
                continue
            }
            let prefix = path.isEmpty ? "" : path + "/"
            let posts = own.contains("_posts") || markers.contains { key, value in
                key.hasPrefix(prefix) && !key.dropFirst(prefix.count).contains("/") && !key.dropFirst(prefix.count).hasPrefix("_")
                    && value.contains("_posts")
            }
            if posts { found.append((path, .jekyll)) }
        }
        // A site inside another's folder (a theme's demo) is left to its outer one.
        return found.filter { site in
            !found.contains { other in other.0 != site.0 && (other.0.isEmpty || site.0.hasPrefix(other.0 + "/")) }
        }
    }

    static func day(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// The site's config, from its first config file there.
    static func config(at url: URL, system: SiteSystem) -> (config: StaticBlog.Config, file: String?) {
        let names = system == .hexo ? StaticBlog.hexoConfigs : StaticBlog.jekyllConfigs
        for name in names {
            guard let data = try? Data(contentsOf: url.appending(path: name)), let text = FileText.decode(data) else { continue }
            return (StaticBlog.Config(text: text), name)
        }
        return (StaticBlog.Config(), nil)
    }

    /// A Jekyll or Hexo site with its posts and drafts, newest first.
    static func site(_ ref: RootPath, name: String, nestedIn: RootPath?, system: SiteSystem,
                     config: StaticBlog.Config, configFile: String?, noteField: String, files: [FileRecord]) -> HugoSite {
        let kind = system.staticKind ?? .jekyll
        let sourceDir = kind == .hexo ? config.folder("source_dir", default: "source") : ""
        let prefix = ref.path.isEmpty ? "" : ref.path + "/"
        let permalink = config["permalink"]
        let posts = files.compactMap { file -> Post? in
            guard file.rootID == ref.root, file.path.hasPrefix(prefix) else { return nil }
            let inside = String(file.path.dropFirst(prefix.count))
            guard let place = StaticBlog.place(of: inside, kind: kind, sourceDir: sourceDir) else { return nil }
            let facts = file.post
            let modified = Date(timeIntervalSince1970: file.mtime)
            let name = (file.path as NSString).lastPathComponent
            let day = facts?.date ?? StaticBlog.day(inName: name)
            // A draft with no date has its file's last change, as `--drafts` builds it.
            let pageDay = day ?? Self.day(modified)
            var draft = facts?.published == false || facts?.draft == true
            var categories: [String] = []
            switch place {
            case .draft: draft = true
            case .post(let found): categories = found
            }
            // Hexo's title is its path inside `_posts/`; Jekyll's its slug.
            let title = kind == .hexo
                ? (inside.components(separatedBy: "/_posts/").last.map { ($0 as NSString).deletingPathExtension } ?? "")
                : StaticBlog.slug(of: name, kind: kind)
            let slug = facts?.fields?["slug"] ?? title
            let page = facts?.fields?["permalink"].map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + ($0.hasSuffix("/") ? "/" : "") }
                ?? StaticBlog.pagePath(kind: kind, permalink: permalink, title: slug, day: pageDay,
                                       categories: categories + [facts?.fields?["category"], facts?.fields?["categories"]].compactMap(\.self))
            return Post(file: file.rootPath, title: facts?.title ?? BlogIndex.title(from: file.path),
                        date: day.flatMap(HealthCheck.date) ?? Calendar.current.startOfDay(for: modified),
                        isDraft: draft, note: draft ? facts?.note(field: noteField) : nil,
                        section: categories.first, pagePath: page, modified: modified, titleFocus: facts?.titleFocus == true)
        }
        var site = HugoSite(ref: ref, name: name, nestedIn: nestedIn, contentDir: sourceDir, configFile: configFile,
                            noteField: noteField, baseURL: config.address,
                            posts: posts.sorted(by: PostIndex.newestFirst), system: system)
        site.outputDir = config.folder(kind == .jekyll ? "destination" : "public_dir", default: kind == .jekyll ? "_site" : "public")
        site.staticDir = sourceDir
        site.postAssets = kind == .hexo && config.flag("post_asset_folder")
        site.newPostName = kind == .hexo ? config["new_post_name"] : nil
        let top = prefix + (sourceDir.isEmpty ? "" : sourceDir + "/")
        site.draftsFolder = top + "_drafts"
        site.postsFolder = top + "_posts"
        site.permalink = permalink
        return site
    }
}
