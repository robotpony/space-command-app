import Foundation

/// Eleventy's own rules, read from its files and never by running them
/// (docs/design/posts.md › Other blogging systems): its config's folders,
/// read as text; which folders are posts; a post's page path; its drafts;
/// and Publish.
public enum Eleventy {
    /// The config files Eleventy reads, first found wins.
    public static let configs = ["eleventy.config.js", "eleventy.config.mjs", "eleventy.config.cjs", ".eleventy.js"]

    /// The folders a config names, as plain strings in its text: `dir: {
    /// input: "src", output: "dist" }`, or `dir.input = "src"`. What isn't
    /// a plain string (built at run time) is left to the default.
    public struct Dirs: Equatable, Sendable {
        public var input = ""
        public var output = "_site"
        public var data = "_data"

        public init() {}

        public init(config text: String) {
            func value(_ key: String) -> String? {
                let pattern = #"\b"# + key + #"\s*[:=]\s*["'`]([^"'`$]*)["'`]"#
                guard let range = text.range(of: pattern, options: .regularExpression) else { return nil }
                let match = String(text[range])
                guard let open = match.firstIndex(where: { "\"'`".contains($0) }) else { return nil }
                let inner = match[match.index(after: open)...].dropLast()
                return Self.clean(String(inner))
            }
            input = value("input") ?? ""
            output = value("output") ?? "_site"
            data = value("data") ?? "_data"
        }

        static func clean(_ path: String) -> String {
            var path = path.trimmingCharacters(in: .whitespaces)
            while path.hasPrefix("./") { path.removeFirst(2) }
            path = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return path == "." ? "" : path
        }
    }

    /// `"url"` in `_data/metadata.json`, the official starter's.
    public static func address(metadata data: Data) -> URL? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let url = object["url"] as? String, url.hasPrefix("http") else { return nil }
        return URL(string: url.hasSuffix("/") ? url : url + "/")
    }

    /// A folder's data file (`posts/posts.json`, `posts.11tydata.json` or
    /// `.11tydata.js`) that tags everything in it `posts`.
    public static func tagsPosts(_ text: String) -> Bool {
        text.range(of: #"["']?tags["']?\s*:\s*\[?\s*["']posts["']"#, options: .regularExpression) != nil
    }

    /// The data files that would tag a folder, relative to it.
    public static func dataFiles(of folder: String) -> [String] {
        let name = (folder as NSString).lastPathComponent
        return ["\(name).json", "\(name).11tydata.json", "\(name).11tydata.js", "\(name).11tydata.cjs", "\(name).11tydata.mjs"]
    }

    /// A post's page, relative to the site's address: its `permalink:` when
    /// that's a plain path, else its path in the input folder without the
    /// extension, as a folder (`blog/stew.md` is `blog/stew/`; an
    /// `index.md` is its folder's).
    public static func pagePath(inside path: String, permalink: String?) -> String {
        if let permalink, permalink != "false", !permalink.contains("{"), !permalink.isEmpty {
            let trimmed = permalink.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return trimmed.isEmpty ? "" : trimmed + ((trimmed as NSString).pathExtension.isEmpty ? "/" : "")
        }
        let stem = (path as NSString).deletingPathExtension
        if (stem as NSString).lastPathComponent == "index" {
            let folder = (stem as NSString).deletingLastPathComponent
            return folder.isEmpty ? "" : folder + "/"
        }
        return stem + "/"
    }

    /// A draft: `draft: true` (the official starter's), `permalink: false`,
    /// or what makes a Markdown blog post one.
    public static func isDraft(post: PostFacts?, note: NoteFacts?) -> Bool {
        MarkdownBlog.isDraft(post: post, note: note) || post?.fields?["permalink"] == "false"
    }

    /// Publish: the draft flag off, `permalink: false` taken out, and the
    /// day filled in when there's no `date:`.
    public static func publish(_ text: String, day: String) -> Result<String, Refusal> {
        let unhidden = removingFalsePermalink(text)
        switch MarkdownBlog.publish(unhidden ?? text, day: day) {
        case .success(let published): return .success(published)
        case .failure(let refusal):
            guard let unhidden else { return .failure(refusal) }
            if FrontMatter(MarkdownDocument(unhidden))?["date"] == nil,
               case .success(let dated) = FrontMatterEditor.set("date", to: day, in: unhidden) { return .success(dated) }
            return .success(unhidden)
        }
    }

    /// The text without its front matter's `permalink: false` line; nil when it has none.
    static func removingFalsePermalink(_ text: String) -> String? {
        var lines = TextLines(text)
        guard let frontMatter = FrontMatter(MarkdownDocument(lines: lines.contents)), let field = frontMatter["permalink"],
              field.value == "false" else { return nil }
        lines.lines.remove(at: field.line)
        return lines.text
    }

    // MARK: Preview

    public static let previewCommand = "npx @11ty/eleventy --serve"

    /// "[11ty] Server at http://localhost:8080/": scheme, host and port.
    public static func address(in line: String) -> URL? {
        guard let start = line.range(of: "Server at ")?.upperBound else { return nil }
        let text = String(line[start...].prefix { !$0.isWhitespace })
        guard var parts = URLComponents(string: text), parts.host != nil, parts.port != nil else { return nil }
        if parts.host == "localhost" || parts.host == "0.0.0.0" { parts.host = "127.0.0.1" }
        parts.path = ""
        return parts.url
    }
}
