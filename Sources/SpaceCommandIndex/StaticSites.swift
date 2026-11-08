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
            case .draft:
                draft = true
                // A Jekyll draft in `food/_drafts/` is in the `food` category.
                if kind == .jekyll, let at = inside.split(separator: "/").firstIndex(of: "_drafts") {
                    categories = inside.split(separator: "/").prefix(at).map(String.init)
                }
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

/// Eleventy sites: found by their config, with their blogs in the input
/// folder (docs/design/posts.md › Other blogging systems, question 10).
enum EleventyIndex {
    struct Root {
        var ref: RootPath
        var dirs: Eleventy.Dirs
        var configFile: String
        var address: URL?
        /// The input folder, relative to the root.
        var input: String { [ref.path, dirs.input].filter { !$0.isEmpty }.joined(separator: "/") }
    }

    /// Each folder with an Eleventy config, its folders and address read as text.
    static func roots(markers: [String: [String]], root: RootID, read: (String) -> Data?) -> [Root] {
        markers.sorted { $0.key < $1.key }.compactMap { path, own in
            guard let config = Eleventy.configs.first(where: own.contains) else { return nil }
            let file = { (name: String) in path.isEmpty ? name : path + "/" + name }
            let text = read(file(config)).flatMap(FileText.decode) ?? ""
            let dirs = Eleventy.Dirs(config: text)
            let input = [path, dirs.input].filter { !$0.isEmpty }.joined(separator: "/")
            let data = [input, dirs.data, "metadata.json"].filter { !$0.isEmpty }.joined(separator: "/")
            return Root(ref: RootPath(root: root, path: path), dirs: dirs, configFile: config,
                        address: read(data).flatMap(Eleventy.address(metadata:)))
        }
    }

    /// The input folder's Markdown files, outside its output and packages.
    static func inputFiles(_ root: Root, files: [FileRecord]) -> [FileRecord] {
        let prefix = root.input.isEmpty ? "" : root.input + "/"
        let output = [root.ref.path, root.dirs.output].filter { !$0.isEmpty }.joined(separator: "/") + "/"
        return files.filter { $0.rootID == root.ref.root && $0.path.hasPrefix(prefix) && !$0.path.hasPrefix(output) }
    }

    /// The folders that are its blogs on their own: those whose data file
    /// tags them `posts`, first; else the one folder of mostly dated posts.
    /// Several dated folders are each offered instead, as a blog is.
    static func blogs(_ root: Root, files: [FileRecord], read: (String) -> Data?) -> [String] {
        let inside = inputFiles(root, files: files)
        let folders = Set(inside.compactMap { BlogIndex.folder(of: $0.path) }).filter { !BlogIndex.isLeftOut($0) }
        let tagged = folders.filter { folder in
            Eleventy.dataFiles(of: folder).contains { name in
                read(folder + "/" + name).flatMap(FileText.decode).map(Eleventy.tagsPosts) ?? false
            }
        }
        if !tagged.isEmpty { return tagged.sorted() }
        let dated = BlogIndex.candidates(inside, root: root.ref.root, sites: []).map(\.folder.path)
        return dated.count == 1 ? dated : []
    }

    /// A blog of an Eleventy site: a Markdown blog's posts, with Eleventy's
    /// drafts and page paths, previewed and built from the site's folder.
    static func site(_ ref: RootPath, in root: Root, name: String, nestedIn: RootPath?, chosen: Bool, files: [FileRecord]) -> HugoSite {
        var site = BlogIndex.site(ref, name: name, nestedIn: nestedIn, files: files)
        // Folder posts too (`blog/rye-week/index.md`), which a plain blog leaves out.
        let blogPrefix = ref.path.isEmpty ? "" : ref.path + "/"
        for file in files where file.rootID == ref.root && file.path.hasPrefix(blogPrefix) {
            let parts = file.path.dropFirst(blogPrefix.count).split(separator: "/")
            guard parts.count == 2, ["index.md", "index.markdown"].contains(parts[1].lowercased()) else { continue }
            let modified = Date(timeIntervalSince1970: file.mtime)
            let facts = file.post
            site.posts.append(Post(file: file.rootPath, title: facts?.title ?? BlogIndex.title(from: String(parts[0]) + ".md"),
                                   date: MarkdownBlog.day(file.path, post: facts).flatMap(HealthCheck.date) ?? Calendar.current.startOfDay(for: modified),
                                   isDraft: false, note: nil, section: nil, pagePath: "", modified: modified,
                                   titleFocus: facts?.titleFocus == true))
        }
        let byPath = Dictionary(files.filter { $0.rootID == ref.root }.map { ($0.path, $0) }, uniquingKeysWith: { a, _ in a })
        let prefix = root.input.isEmpty ? "" : root.input + "/"
        site.posts = site.posts.map { post in
            var post = post
            guard let file = byPath[post.file.path] else { return post }
            let draft = Eleventy.isDraft(post: file.post, note: file.note)
            post.isDraft = draft
            post.note = draft ? file.post?.note ?? file.note?.note : nil
            let inside = post.file.path.hasPrefix(prefix) ? String(post.file.path.dropFirst(prefix.count)) : post.file.path
            post.pagePath = Eleventy.pagePath(inside: inside, permalink: file.post?.fields?["permalink"])
            return post
        }
        .sorted(by: PostIndex.newestFirst)
        site.system = .eleventy
        site.chosenBlog = chosen
        site.configFile = root.configFile
        site.baseURL = root.address
        site.outputDir = root.dirs.output
        site.staticDir = ""
        site.buildRoot = root.ref == ref ? nil : root.ref
        return site
    }
}

/// Astro sites: found by their config, with a blog per content collection
/// of Markdown or MDX (docs/design/posts.md › Other blogging systems,
/// questions 9 and 10).
enum AstroIndex {
    struct Root {
        var ref: RootPath
        var config: Astro.Config
        var configFile: String
        /// Its collections' folders, relative to the root, and how many posts each holds.
        var collections: [(folder: String, posts: Int, dated: Int)]
    }

    static func roots(markers: [String: [String]], root: RootID, files: [FileRecord], read: (String) -> Data?) -> [Root] {
        markers.sorted { $0.key < $1.key }.compactMap { path, own in
            guard let configName = Astro.configs.first(where: own.contains) else { return nil }
            let join = { (parts: [String]) in parts.filter { !$0.isEmpty }.joined(separator: "/") }
            let text = read(join([path, configName])).flatMap(FileText.decode) ?? ""
            // glob() loaders' folders, else every folder of src/content.
            var defined: String?
            for name in Astro.collectionConfigs where defined == nil {
                defined = read(join([path, name])).flatMap(FileText.decode)
            }
            var folders = defined.map(Astro.globBases)?.map { join([path, $0]) } ?? []
            let content = join([path, "src/content"]) + "/"
            let posts = files.filter { $0.rootID == root && Astro.isPost($0.path) }
            if folders.isEmpty {
                folders = Array(Set(posts.compactMap { file -> String? in
                    guard file.path.hasPrefix(content) else { return nil }
                    let rest = file.path.dropFirst(content.count)
                    guard let name = rest.split(separator: "/").first, rest.contains("/") else { return nil }
                    return content + name
                })).sorted()
            }
            let collections = folders.compactMap { folder -> (String, Int, Int)? in
                let inside = posts.filter { $0.path.hasPrefix(folder + "/") }
                guard !inside.isEmpty else { return nil }
                return (folder, inside.count, inside.count { Astro.day(fields: $0.post?.fields, date: $0.post?.date) != nil })
            }
            return Root(ref: RootPath(root: root, path: path), config: Astro.Config(text: text), configFile: configName,
                        collections: collections)
        }
    }

    /// A collection's posts, newest first, as the official template keeps them.
    static func site(_ ref: RootPath, in root: Root, name: String, nestedIn: RootPath?, chosen: Bool, files: [FileRecord],
                     read: (String) -> Data?) -> HugoSite {
        let prefix = ref.path.isEmpty ? "" : ref.path + "/"
        let members = files.filter { $0.rootID == ref.root && $0.path.hasPrefix(prefix) && Astro.isPost($0.path) }
        // The fields the newest posts write, read from their front matter:
        // whether they keep `draft:`, and which date field.
        let keys = members.sorted { $0.mtime > $1.mtime }.prefix(30).map { file -> Set<String> in
            guard let data = read(file.path), let text = FileText.decode(data),
                  let frontMatter = FrontMatter(MarkdownDocument(text)) else { return [] }
            return Set(frontMatter.fields.map(\.key))
        }
        let usesDraft = keys.contains { $0.contains("draft") }
        let posts = members.map { file -> Post in
            let facts = file.post
            let modified = Date(timeIntervalSince1970: file.mtime)
            let day = Astro.day(fields: facts?.fields, date: facts?.date) ?? MarkdownBlog.namedDay(file.path)
            let draft = facts?.draft == true
            let inside = String(file.path.dropFirst(prefix.count))
            return Post(file: file.rootPath, title: facts?.title ?? BlogIndex.title(from: file.path),
                        date: day.flatMap(HealthCheck.date) ?? Calendar.current.startOfDay(for: modified),
                        isDraft: draft, note: draft ? facts?.note : nil, section: nil,
                        pagePath: Astro.pagePath(collection: ref.path, inside: inside, slug: facts?.fields?["slug"]),
                        modified: modified, titleFocus: facts?.titleFocus == true)
        }
        var site = HugoSite(ref: ref, name: name, nestedIn: nestedIn, contentDir: "", configFile: root.configFile,
                            baseURL: root.config.address, posts: posts.sorted(by: PostIndex.newestFirst), system: .astro)
        site.chosenBlog = chosen
        site.outputDir = root.config.outDir
        site.staticDir = "public"
        site.buildRoot = root.ref == ref ? nil : root.ref
        site.draftsFolder = ref.path
        site.usesDraft = usesDraft
        site.dateKey = Astro.dateKey(Array(keys))
        return site
    }
}
