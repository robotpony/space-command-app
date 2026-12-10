import Foundation

/// Jekyll's and Hexo's own rules, read from their files and never by
/// running them (docs/design/posts.md › Other blogging systems): their
/// config's plain values, which files are posts and drafts, how a post's
/// page path is made, and how Publish and Unpublish rename a post.
public enum StaticBlog {
    public enum Kind: String, Sendable, CaseIterable {
        case jekyll, hexo
    }

    /// The config files each reads.
    public static let jekyllConfigs = ["_config.yml", "_config.yaml", "_config.toml"]
    public static let hexoConfigs = ["_config.yml", "_config.yaml"]

    /// The plain top-level values of `_config.yml` (or Jekyll's
    /// `_config.toml`): `key: value` or `key = value` at the start of a line.
    /// Not a YAML parser; nested keys and lists are left alone.
    public struct Config: Sendable, Equatable {
        public var values: [String: String] = [:]

        public init(text: String = "") {
            for raw in text.split(whereSeparator: \.isNewline) {
                let line = String(raw)
                guard let first = line.first, !first.isWhitespace, first != "#", first != "-", first != "[" else { continue }
                guard let separator = line.firstIndex(where: { $0 == ":" || $0 == "=" }) else { continue }
                let key = line[..<separator].trimmingCharacters(in: .whitespaces)
                var value = String(line[line.index(after: separator)...])
                value = Self.withoutComment(value).trimmingCharacters(in: .whitespaces)
                if value.count >= 2, let q = value.first, q == "\"" || q == "'", value.last == q {
                    value = String(value.dropFirst().dropLast())
                }
                guard !key.isEmpty, !key.contains(" "), values[key] == nil else { continue }
                values[key] = value
            }
        }

        private static func withoutComment(_ value: String) -> String {
            var quote: Character?
            var previous: Character = " "
            for (at, c) in zip(value.indices, value) {
                if let q = quote { if c == q { quote = nil } }
                else if c == "\"" || c == "'" { quote = c }
                else if c == "#", previous.isWhitespace { return String(value[..<at]) }
                previous = c
            }
            return value
        }

        public subscript(_ key: String) -> String? {
            values[key].flatMap { $0.isEmpty || $0 == "~" || $0 == "null" ? nil : $0 }
        }

        public func flag(_ key: String) -> Bool { self[key]?.lowercased() == "true" }

        /// A folder setting, without its slashes.
        public func folder(_ key: String, default fallback: String) -> String {
            self[key]?.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")).nilIfBlank ?? fallback
        }

        /// The site's address: `url` plus Jekyll's `baseurl` (Hexo's `url`
        /// carries its path).
        public var address: URL? {
            guard let url = self["url"], url.hasPrefix("http") else { return nil }
            let base = (self["baseurl"] ?? self["root"] ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let joined = base.isEmpty || url.hasSuffix("/" + base) || url.hasSuffix("/" + base + "/")
                ? url : url.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/" + base
            return URL(string: joined.hasSuffix("/") ? joined : joined + "/")
        }
    }

    /// Whether `package.json`'s text names Hexo, as `hexo init` writes it.
    public static func isHexoPackage(_ text: String) -> Bool {
        text.contains("\"hexo\"")
    }

    // MARK: Posts and drafts

    /// `2026-11-05-a-good-stew.md`: the day Jekyll needs in a post's name.
    public static func namedDay(_ name: String) -> (year: Int, month: Int, day: Int)? {
        guard let match = name.wholeMatch(of: /(\d{4})-(\d{2})-(\d{2})-.+\.(md|markdown|mdown|mkd)/.ignoresCase()),
              let year = Int(match.1), let month = Int(match.2), let day = Int(match.3),
              (1...12).contains(month), (1...31).contains(day) else { return nil }
        return (year, month, day)
    }

    public static func isMarkdown(_ name: String) -> Bool {
        ["md", "markdown", "mdown", "mkd"].contains((name as NSString).pathExtension.lowercased())
    }

    /// Where a file sits in a site, by its path inside the site's folder:
    /// a post (with any category folders above `_posts/`), a draft, or neither.
    public enum Place: Equatable, Sendable {
        case post(categories: [String])
        case draft
    }

    public static func place(of inside: String, kind: Kind, sourceDir: String = "source") -> Place? {
        let name = (inside as NSString).lastPathComponent
        guard isMarkdown(name) else { return nil }
        let parts = inside.split(separator: "/").map(String.init)
        switch kind {
        case .jekyll:
            // `food/_posts/` holds the `food` category's posts, and Jekyll reads
            // `food/_drafts/` the same way; folders starting `_` are its own.
            if let at = parts.firstIndex(of: "_drafts") {
                let above = parts[..<at]
                guard !above.contains(where: { $0.hasPrefix("_") || $0.hasPrefix(".") }) else { return nil }
                return .draft
            }
            guard let at = parts.firstIndex(of: "_posts"), namedDay(name) != nil else { return nil }
            let above = parts[..<at]
            guard !above.contains(where: { $0.hasPrefix("_") || $0.hasPrefix(".") }) else { return nil }
            return .post(categories: Array(above))
        case .hexo:
            let source = sourceDir.split(separator: "/").map(String.init)
            guard parts.count > source.count + 1, Array(parts.prefix(source.count)) == source else { return nil }
            switch parts[source.count] {
            case "_posts": return .post(categories: [])
            case "_drafts": return .draft
            default: return nil
            }
        }
    }

    /// The same file's place in the other folder of its pair: a Jekyll
    /// post's `_posts` becomes `_drafts` and back, its category folders
    /// kept (`food/_posts/` and `food/_drafts/`, question 18). Nil when it's
    /// in neither.
    public static func swappedFolder(of path: String) -> String? {
        var parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard let at = parts.dropLast().lastIndex(where: { $0 == "_posts" || $0 == "_drafts" }) else { return nil }
        parts[at] = parts[at] == "_posts" ? "_drafts" : "_posts"
        return parts.dropLast().joined(separator: "/")
    }

    /// A post's slug: its name without the extension or Jekyll's date.
    public static func slug(of path: String, kind: Kind) -> String {
        let name = (path as NSString).lastPathComponent
        let stem = (name as NSString).deletingPathExtension
        if kind == .jekyll, namedDay(name) != nil { return String(stem.dropFirst(11)) }
        return stem
    }

    /// The day in a post's name, `YYYY-MM-DD`, for either system.
    public static func day(inName name: String) -> String? {
        guard let day = namedDay(name) else { return nil }
        return String(format: "%04d-%02d-%02d", day.year, day.month, day.day)
    }

    // MARK: Page paths

    /// A post's page, relative to the site's address, from its permalink.
    /// Jekyll's default is `date` (`/:categories/:year/:month/:day/:title.html`),
    /// Hexo's `:year/:month/:day/:title/`. `title` is the slug (Hexo's is
    /// its path inside `_posts/`, without the extension).
    public static func pagePath(kind: Kind, permalink: String?, title: String, day: String?, categories: [String]) -> String {
        let styles = ["date": "/:categories/:year/:month/:day/:title:output_ext",
                      "pretty": "/:categories/:year/:month/:day/:title/",
                      "ordinal": "/:categories/:year/:y_day/:title:output_ext",
                      "weekdate": "/:categories/:year/W:week/:short_day/:title:output_ext",
                      "none": "/:categories/:title:output_ext"]
        var pattern = permalink ?? (kind == .jekyll ? "date" : ":year/:month/:day/:title/")
        if kind == .jekyll, let style = styles[pattern] { pattern = style }
        let parts = (day ?? "").split(separator: "-").map(String.init)
        let (year, month, dayOfMonth) = parts.count == 3 ? (parts[0], parts[1], parts[2]) : ("", "", "")
        let tokens: [(String, String)] = [
            (":categories", categories.map { $0.lowercased().replacingOccurrences(of: " ", with: "-") }.joined(separator: "/")),
            (":output_ext", ".html"), (":year", year), (":i_month", String(Int(month) ?? 0)), (":month", month),
            (":i_day", String(Int(dayOfMonth) ?? 0)), (":day", dayOfMonth), (":title", title), (":slug", title),
            (":name", (title as NSString).lastPathComponent), (":post_title", title),
        ]
        var path = pattern
        for (token, value) in tokens { path = path.replacingOccurrences(of: token, with: value) }
        // Empty parts (no categories) leave no double slashes, and the path is relative.
        let pieces = path.split(separator: "/", omittingEmptySubsequences: true)
        var result = pieces.joined(separator: "/")
        if path.hasSuffix("/"), !result.isEmpty { result += "/" }
        return result
    }

    /// The file a built page is in, inside the output folder.
    public static func builtFile(of pagePath: String) -> String {
        if pagePath.isEmpty { return "index.html" }
        if pagePath.hasSuffix("/") { return pagePath + "index.html" }
        if (pagePath as NSString).pathExtension.isEmpty { return pagePath + "/index.html" }
        return pagePath
    }

    // MARK: Publish, Unpublish and New post

    /// A file name made from a title, as `jekyll draft` and `hexo new` do:
    /// lower case, words joined by hyphens.
    public static func fileStem(fromTitle title: String) -> String {
        let folded = title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
        let words = folded.split { !($0.isLetter || $0.isNumber) }
        return words.joined(separator: "-")
    }

    /// Publish's new name in `_posts/`: Jekyll's draft gets today's date in
    /// front, as `jekyll publish` does; Hexo's is named by `new_post_name`
    /// (`:title.md` by default), as `hexo publish` does.
    public static func publishedName(of draft: String, kind: Kind, day: String, newPostName: String? = nil) -> String {
        let name = (draft as NSString).lastPathComponent
        let ext = (name as NSString).pathExtension.isEmpty ? "md" : (name as NSString).pathExtension
        let stem = (name as NSString).deletingPathExtension
        switch kind {
        case .jekyll:
            return namedDay(name) != nil ? name : "\(day)-\(stem).\(ext)"
        case .hexo:
            let parts = day.split(separator: "-").map(String.init)
            guard parts.count == 3 else { return name }
            var pattern = newPostName ?? ":title.md"
            for (token, value) in [(":year", parts[0]), (":i_month", String(Int(parts[1]) ?? 0)), (":month", parts[1]),
                                   (":i_day", String(Int(parts[2]) ?? 0)), (":day", parts[2]), (":title", stem)] {
                pattern = pattern.replacingOccurrences(of: token, with: value)
            }
            return pattern
        }
    }

    /// Unpublish's name in `_drafts/`: Jekyll's drops its date, as
    /// jekyll-compose's `unpublish` does; Hexo's keeps its name.
    public static func draftName(of post: String, kind: Kind) -> String {
        let name = (post as NSString).lastPathComponent
        guard kind == .jekyll, namedDay(name) != nil else { return name }
        return String(name.dropFirst(11))
    }

    /// A post's text on Publish, which also moves it: `draft:` and
    /// `published: false` turned over, and `date:` filled in when it's missing.
    public static func publishText(_ text: String, day: String) -> String {
        if case .success(let published) = MarkdownBlog.publish(text, day: day) { return published }
        if FrontMatter(MarkdownDocument(text))?["date"] == nil,
           case .success(let dated) = FrontMatterEditor.set("date", to: day, in: text) { return dated }
        return text
    }

    /// A new draft's text: Hexo's `scaffolds/draft.md` with its title and
    /// date filled in, when there's one; otherwise a title in front matter.
    public static func newDraft(title: String, kind: Kind, scaffold: String?, date: String) -> String {
        let quoted = "\"" + title.replacingOccurrences(of: "\"", with: "\\\"") + "\""
        if let scaffold, !scaffold.isEmpty {
            var text = scaffold
            for (pattern, value) in [(#"\{\{\s*title\s*\}\}"#, title), (#"\{\{\s*date\s*\}\}"#, date)] {
                text = text.replacingOccurrences(of: pattern, with: value, options: .regularExpression)
            }
            return text.hasSuffix("\n") ? text : text + "\n"
        }
        switch kind {
        case .jekyll: return "---\nlayout: post\ntitle: \(quoted)\n---\n\n"
        case .hexo: return "---\ntitle: \(quoted)\ntags:\n---\n\n"
        }
    }

    // MARK: Preview

    /// The command Preview runs, unless Settings › Sites changes it.
    public static func previewCommand(kind: Kind, hasGemfile: Bool) -> String {
        switch kind {
        case .jekyll: hasGemfile ? "bundle exec jekyll serve --drafts --future" : "jekyll serve --drafts --future"
        case .hexo: "npx hexo server --draft"
        }
    }

    /// The server's address from "Server address: http://127.0.0.1:4000/"
    /// (Jekyll) or "Hexo is running at http://localhost:4000/" (Hexo), as
    /// scheme, host and port.
    public static func address(in line: String) -> URL? {
        for marker in ["Server address: ", "Hexo is running at "] {
            guard let start = line.range(of: marker)?.upperBound else { continue }
            let text = String(line[start...].prefix { !$0.isWhitespace })
            guard var parts = URLComponents(string: text), parts.host != nil, parts.port != nil else { continue }
            if parts.host == "0.0.0.0" || parts.host == "localhost" { parts.host = "127.0.0.1" }
            parts.path = ""
            return parts.url
        }
        return nil
    }

    /// A command with a free port named, when it names none (`--port` for
    /// Jekyll, `-p` for Hexo), so two sites never share one.
    /// Hexo listens on every interface unless told otherwise, which would
    /// serve drafts to the local network, so it's given `-i 127.0.0.1`
    /// unless the command names an address.
    public static func prepared(_ command: String, freePort: () -> Int?) -> String {
        let words = command.split(whereSeparator: \.isWhitespace).map(String.init)
        var command = command
        if words.contains("hexo"), !words.contains(where: { $0 == "-i" || $0 == "--ip" || $0.hasPrefix("--ip=") }) {
            command += " -i 127.0.0.1"
        }
        guard !words.contains(where: { $0 == "-P" || $0 == "-p" || $0 == "--port" || $0.hasPrefix("--port=") }),
              let port = freePort() else { return command }
        if words.contains("jekyll") { return command + " --port \(port)" }
        if words.contains("hexo") { return command + " -p \(port)" }
        if words.contains("astro") { return command + " --port \(port)" }
        if runsEleventy(command) { return command + " --port=\(port)" }
        return command
    }

    /// Whether a Preview command runs Eleventy (`eleventy`, `npx @11ty/eleventy`).
    public static func runsEleventy(_ command: String) -> Bool {
        command.split(whereSeparator: \.isWhitespace).contains { $0 == "@11ty/eleventy" || $0 == "eleventy" || $0.hasPrefix("@11ty/eleventy@") }
    }

    /// Eleventy's dev server names no address when it listens, and it takes
    /// none on the command line or in its options, so Node would serve drafts
    /// to the local network. Preview loads this into Node for an Eleventy
    /// command (`loopbackNodeOptions`): a server that names no address listens
    /// on 127.0.0.1; one that names its own keeps it.
    public static let loopbackPreload = """
    // Space Command's Preview: a server that names no address listens on 127.0.0.1 only.
    "use strict";
    const net = require("net");
    const listen = net.Server.prototype.listen;
    net.Server.prototype.listen = function (...args) {
      const first = args[0];
      if (typeof first === "number" || (typeof first === "string" && /^\\d+$/.test(first))) {
        if (typeof args[1] !== "string") args.splice(1, 0, "127.0.0.1");
      } else if (first && typeof first === "object" && first.host === undefined && first.path === undefined &&
                 first.handle === undefined && first.fd === undefined && first._handle === undefined) {
        args[0] = Object.assign({}, first, { host: "127.0.0.1" });
      } else if (args.length === 0 || typeof first === "function") {
        args.unshift(0, "127.0.0.1");
      }
      return listen.apply(this, args);
    };

    """

    /// `NODE_OPTIONS` with `--require` for the preload at `path` added to
    /// what was there, the path quoted as Node reads it, so a space is safe.
    public static func loopbackNodeOptions(preload path: String, existing: String?) -> String {
        let quoted = "\"" + path.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
        let added = "--require " + quoted
        guard let existing, !existing.trimmingCharacters(in: .whitespaces).isEmpty else { return added }
        return existing + " " + added
    }
}

private extension String {
    var nilIfBlank: String? { isEmpty ? nil : self }
}
