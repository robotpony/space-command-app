import Foundation

/// Astro's own rules, read from its files and never by running them
/// (docs/design/posts.md › Other blogging systems): its config's plain
/// values, its content collections, a post's date and page path, Publish
/// and a new post's front matter.
public enum Astro {
    public static let configs = ["astro.config.mjs", "astro.config.ts", "astro.config.js", "astro.config.mts"]
    /// Where collections are defined: Astro 5's, then the older place.
    public static let collectionConfigs = ["src/content.config.ts", "src/content.config.js", "src/content.config.mjs",
                                           "src/content.config.mts", "src/content/config.ts", "src/content/config.js",
                                           "src/content/config.mjs", "src/content/config.mts"]

    public static func isPost(_ path: String) -> Bool {
        ["md", "mdx", "markdown"].contains((path as NSString).pathExtension.lowercased())
    }

    /// `site:`, `base:` and `outDir:` where they're plain strings in the config.
    public struct Config: Equatable, Sendable {
        public var site: String?
        public var base = ""
        public var outDir = "dist"

        public init() {}

        public init(text: String) {
            func value(_ key: String) -> String? {
                let pattern = #"\b"# + key + #"\s*:\s*["'`]([^"'`$]*)["'`]"#
                guard let range = text.range(of: pattern, options: .regularExpression) else { return nil }
                let match = String(text[range])
                guard let open = match.firstIndex(where: { "\"'`".contains($0) }) else { return nil }
                return String(match[match.index(after: open)...].dropLast())
            }
            site = value("site")
            base = (value("base") ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            outDir = Eleventy.Dirs.clean(value("outDir") ?? "dist").nilIfEmpty ?? "dist"
        }

        public var address: URL? {
            guard let site, site.hasPrefix("http") else { return nil }
            let top = site.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return URL(string: base.isEmpty ? top + "/" : top + "/" + base + "/")
        }
    }

    /// The folders a collections config's `glob()` loaders read
    /// (`base: "./src/data/blog"`), relative to the site.
    public static func globBases(_ text: String) -> [String] {
        text.matches(of: /base\s*:\s*["'`]([^"'`$]+)["'`]/).map { Eleventy.Dirs.clean(String($0.1)) }.filter { !$0.isEmpty }
    }

    /// A post's day, `YYYY-MM-DD`: `pubDate` (the official template's,
    /// often written "Jul 08 2022"), then `date`, then `publishDate`.
    public static func day(fields: [String: String]?, date: String?) -> String? {
        if let pub = fields?["pubDate"].flatMap(Self.day(of:)) { return pub }
        return date ?? fields?["publishDate"].flatMap(Self.day(of:))
    }

    /// "2026-11-07", a timestamp, "Jul 08 2022" or "July 8, 2022".
    public static func day(of value: String) -> String? {
        if let match = value.prefixMatch(of: /(\d{4})-(\d{2})-(\d{2})/) { return "\(match.1)-\(match.2)-\(match.3)" }
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.timeZone = TimeZone(identifier: "UTC")
        for format in ["MMM dd yyyy", "MMM d yyyy", "MMMM d, yyyy", "MMM d, yyyy", "MMMM d yyyy"] {
            parser.dateFormat = format
            if let date = parser.date(from: value.trimmingCharacters(in: .whitespaces)) {
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = TimeZone(identifier: "UTC")!
                let p = calendar.dateComponents([.year, .month, .day], from: date)
                return String(format: "%04d-%02d-%02d", p.year ?? 0, p.month ?? 0, p.day ?? 0)
            }
        }
        return nil
    }

    /// The date field a collection's posts use, for Publish to fill in.
    public static func dateKey(_ keys: [Set<String>]) -> String {
        for key in ["pubDate", "date", "publishDate"] where keys.contains(where: { $0.contains(key) }) { return key }
        return "pubDate"
    }

    /// A post's page, relative to the site's address, as the official
    /// template routes it: `<collection>/<id>/`, the id its path in the
    /// collection without the extension (`index` its folder), or its `slug:`.
    public static func pagePath(collection: String, inside path: String, slug: String?) -> String {
        let name = (collection as NSString).lastPathComponent
        var id = slug ?? (path as NSString).deletingPathExtension
        if slug == nil, (id as NSString).lastPathComponent == "index" { id = (id as NSString).deletingLastPathComponent }
        id = id.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
        return id.isEmpty ? name + "/" : name + "/" + id + "/"
    }

    /// Publish: `draft: false`, and the date filled in under the key the
    /// collection's posts use when the post has none.
    public static func publish(_ text: String, day: String, dateKey: String) -> Result<String, Refusal> {
        let published = FrontMatterEditor.publish(text)
        guard case .success(var out) = published else { return published }
        let frontMatter = FrontMatter(MarkdownDocument(out))
        if ["pubDate", "date", "publishDate"].allSatisfy({ frontMatter?[$0] == nil }),
           case .success(let dated) = FrontMatterEditor.set(dateKey, to: day, in: out) { out = dated }
        return .success(out)
    }

    /// A new post's text, with every field its collection's newest post has
    /// (question 9): the title filled in, the date field today, `draft:
    /// true` when the collection keeps drafts, a list empty, a yes-or-no
    /// false, and the rest `""`, so a strict schema still finds each field.
    public static func newPost(title: String, newest: String?, day: String, dateKey: String, usesDraft: Bool) -> String {
        let quoted = "\"" + title.replacingOccurrences(of: "\"", with: "\\\"") + "\""
        var lines: [String] = []
        var seen: Set<String> = []
        if let newest, let frontMatter = FrontMatter(MarkdownDocument(newest)), frontMatter.format != .toml {
            for field in frontMatter.fields where !seen.contains(field.key) {
                seen.insert(field.key)
                let value: String
                switch field.key {
                case "title": value = quoted
                case dateKey: value = day
                case "draft": value = usesDraft ? "true" : "false"
                default:
                    if field.list != nil || field.value.hasPrefix("[") { value = "[]" }
                    else if ["true", "false"].contains(field.value.lowercased()) { value = "false" }
                    else { value = "\"\"" }
                }
                lines.append("\(field.key): \(value)")
            }
        }
        if !seen.contains("title") { lines.insert("title: \(quoted)", at: 0) }
        if !seen.contains(dateKey) { lines.append("\(dateKey): \(day)") }
        if usesDraft, !seen.contains("draft") { lines.append("draft: true") }
        return "---\n" + lines.joined(separator: "\n") + "\n---\n\n"
    }

    public static let previewCommand = "npx astro dev"

    /// "┃ Local    http://localhost:4321/": scheme, host and port.
    public static func address(in line: String) -> URL? {
        guard line.contains("Local") else { return nil }
        guard let start = line.range(of: "http://")?.lowerBound else { return nil }
        let text = String(line[start...].prefix { !$0.isWhitespace })
        guard var parts = URLComponents(string: text), parts.host != nil, parts.port != nil else { return nil }
        if parts.host == "localhost" || parts.host == "0.0.0.0" { parts.host = "127.0.0.1" }
        parts.path = ""
        return parts.url
    }
}
