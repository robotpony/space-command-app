import Foundation

/// What a Hugo post's front-matter says: enough to list it. Read from any
/// file whose front-matter has a `title`, `date` or `draft`; whether it's a
/// post depends on where it sits, which the index decides.
public struct PostFacts: Codable, Sendable, Equatable {
    public var title: String?
    /// The calendar day, `YYYY-MM-DD`, from `date` (or `publishDate`).
    public var date: String?
    public var draft: Bool
    /// `working_on:`, a note on where a draft stands. Our habit, not Hugo's.
    public var note: String?
    /// The front-matter's other one-line values, by key, so a site can name
    /// its own note field (its ⓘ's "Draft note").
    public var fields: [String: String]?

    public init(title: String? = nil, date: String? = nil, draft: Bool = false, note: String? = nil,
                fields: [String: String]? = nil) {
        self.title = title
        self.date = date
        self.draft = draft
        self.note = note
        self.fields = fields
    }

    /// The draft's note from `field`, `working_on` unless the site says otherwise.
    public func note(field: String) -> String? {
        field == Self.defaultNoteField ? note : fields?[field]
    }

    public static let defaultNoteField = "working_on"

    public init?(_ frontMatter: FrontMatter) {
        guard ["title", "date", "draft"].contains(where: { frontMatter[$0] != nil }) else { return nil }
        title = frontMatter.string("title")
        date = ["date", "publishDate"].lazy.compactMap { frontMatter.day($0) }.first.map { day in
            String(format: "%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0)
        }
        draft = frontMatter.bool("draft") ?? false
        note = frontMatter.string("working_on")
        let own: Set<String> = ["title", "date", "publishDate", "draft", "working_on"]
        let values = frontMatter.fields.filter { !own.contains($0.key) && $0.list == nil }
            .compactMap { field in frontMatter.string(field.key).map { (field.key, $0) } }
        fields = values.isEmpty ? nil : Dictionary(values, uniquingKeysWith: { first, _ in first })
    }
}

/// Where a Hugo site keeps things, from the top of its config: `contentDir`,
/// `baseURL` and `ignoreFiles`. Not a config parser: top-level scalars and
/// lists only, which is where Hugo reads these.
public struct HugoConfig: Sendable, Equatable {
    public var contentDir: String?
    /// Where the site is published.
    public var baseURL: String?
    /// Regular expressions, matched against a file's full path.
    public var ignoreFiles: [String]?

    public init(contentDir: String? = nil, baseURL: String? = nil, ignoreFiles: [String]? = nil) {
        self.contentDir = contentDir
        self.baseURL = baseURL
        self.ignoreFiles = ignoreFiles
    }

    /// The files that can configure a site, relative to it, in the order
    /// Hugo reads them: a top-level file, then the config folder's.
    public static let candidates: [String] = ["", "config/_default/"].flatMap { folder in
        ["hugo", "config"].flatMap { base in ["toml", "yaml", "yml", "json"].map { "\(folder)\(base).\($0)" } }
    }

    /// Reads `text`, a config in the format its file `name` says.
    public init(text: String, name: String) {
        switch (name as NSString).pathExtension.lowercased() {
        case "json":
            let object = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any]
            self.init(contentDir: object?["contentDir"] as? String, baseURL: object?["baseURL"] as? String,
                      ignoreFiles: object?["ignoreFiles"] as? [String])
        case "yaml", "yml":
            self.init(lines: text, separator: ":", stopsAtTable: false)
        default:
            self.init(lines: text, separator: "=", stopsAtTable: true)
        }
    }

    private init(lines text: String, separator: Character, stopsAtTable: Bool) {
        var values: [String: String] = [:]
        var lists: [String: [String]] = [:]
        var open: (key: String, text: String)?
        var blockList: String?
        for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init) {
            let trimmed = line.trimmingWhitespace()
            // A TOML list that runs over several lines.
            if let pending = open {
                open = (pending.key, pending.text + " " + trimmed)
                if trimmed.hasSuffix("]") {
                    lists[pending.key] = Self.list(open!.text)
                    open = nil
                }
                continue
            }
            // A YAML block list (`- item` lines under the key).
            if let key = blockList {
                if trimmed.hasPrefix("- ") {
                    lists[key, default: []].append(Self.scalar(String(trimmed.dropFirst(2))))
                    continue
                }
                if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
                blockList = nil
            }
            if stopsAtTable, trimmed.hasPrefix("[") { break }
            guard let first = line.first, !first.isWhitespace, first != "#",
                  let split = line.firstIndex(of: separator) else { continue }
            let key = line[..<split].trimmingWhitespace()
            let raw = line[line.index(after: split)...].trimmingWhitespace()
            if raw.isEmpty {
                blockList = key
            } else if raw.hasPrefix("[") {
                if Self.closes(raw) { lists[key] = Self.list(raw) } else { open = (key, raw) }
            } else {
                values[key] = Self.scalar(raw)
            }
        }
        contentDir = values["contentDir"]
        baseURL = values["baseURL"]
        ignoreFiles = lists["ignoreFiles"]
    }

    /// Fills what this config leaves out from `other`, read later.
    public func merged(with other: HugoConfig) -> HugoConfig {
        HugoConfig(contentDir: contentDir ?? other.contentDir, baseURL: baseURL ?? other.baseURL,
                   ignoreFiles: ignoreFiles ?? other.ignoreFiles)
    }

    private static func closes(_ raw: String) -> Bool {
        var quote: Character?
        for character in raw {
            if let open = quote { if character == open { quote = nil } }
            else if character == "\"" || character == "'" { quote = character }
            else if character == "]" { return true }
        }
        return false
    }

    /// The items of `[a, 'b', "c"]`, quotes kept apart from commas.
    static func list(_ raw: String) -> [String] {
        var items: [String] = []
        var current = ""
        var quote: Character?
        var escaped = false
        for character in raw.dropFirst() {
            if let open = quote {
                current.append(character)
                if open == "\"", character == "\\", !escaped { escaped = true; continue }
                if character == open, !escaped { quote = nil }
                escaped = false
            } else if character == "\"" || character == "'" {
                quote = character
                current.append(character)
            } else if character == "," || character == "]" {
                let item = current.trimmingWhitespace()
                if !item.isEmpty { items.append(scalar(item)) }
                current = ""
                if character == "]" { break }
            } else {
                current.append(character)
            }
        }
        return items
    }

    /// A quoted or bare value. Double quotes take `\\` and `\"` escapes;
    /// single quotes are literal, as in TOML and YAML.
    static func scalar(_ raw: String) -> String {
        guard let first = raw.first, first == "\"" || first == "'" else {
            if let comment = raw.range(of: " #") { return raw[..<comment.lowerBound].trimmingWhitespace() }
            return raw
        }
        // Up to the closing quote; a comment may follow it.
        var result = ""
        var escaped = false
        for character in raw.dropFirst() {
            if escaped {
                result.append(character == "n" ? "\n" : character == "t" ? "\t" : character)
                escaped = false
            } else if character == "\\", first == "\"" {
                escaped = true
            } else if character == first {
                return result
            } else {
                result.append(character)
            }
        }
        return raw
    }
}

/// Where a file sits in a site's content folder, and what that makes it.
public enum HugoContent {
    /// A post: Markdown that isn't a section page (`_index.md`). A leaf
    /// bundle's `index.md` is its post.
    public static func isPost(_ path: String) -> Bool {
        let name = (path as NSString).lastPathComponent.lowercased()
        let ext = (name as NSString).pathExtension
        guard ext == "md" || ext == "markdown" else { return false }
        return (name as NSString).deletingPathExtension != "_index"
    }

    /// True for a leaf bundle's page: `<slug>/index.md`.
    public static func isBundle(_ path: String) -> Bool {
        ((path as NSString).lastPathComponent.lowercased() as NSString).deletingPathExtension == "index"
    }

    /// The post's last folder, from its path inside the content folder:
    /// `technique-essays` for `essays/technique-essays/stew.md`, and `posts`
    /// for the bundle `posts/stew/index.md`. Nil at the top.
    public static func section(of path: String) -> String? {
        var folders = path.split(separator: "/").dropLast().map(String.init)
        if isBundle(path) { folders = Array(folders.dropLast()) }
        return folders.last
    }

    /// The post's page, relative to the site's `baseURL`, from its path
    /// inside the content folder, as Hugo builds it without permalinks: the
    /// folders, then the file or bundle name, which `slug` replaces. A `url`
    /// replaces the whole path. Lowercased, with spaces as dashes, as Hugo
    /// does by default. `essays/stew.md` gives `essays/stew/`.
    public static func pagePath(of path: String, slug: String? = nil, url: String? = nil) -> String {
        if let url = url?.trimmingWhitespace(), !url.isEmpty {
            let trimmed = String(url.drop(while: { $0 == "/" }))
            return trimmed.isEmpty || trimmed.hasSuffix("/") || isFile(trimmed) ? trimmed : trimmed + "/"
        }
        var parts = path.split(separator: "/").map(String.init)
        guard let last = parts.popLast() else { return "" }
        var name = (last as NSString).deletingPathExtension
        if isBundle(path) { name = parts.popLast() ?? "" }
        if let slug = slug?.trimmingWhitespace(), !slug.isEmpty { name = slug }
        if !name.isEmpty { parts.append(name) }
        let page = parts.map { $0.lowercased().replacingOccurrences(of: " ", with: "-") }.joined(separator: "/")
        return page.isEmpty ? "" : page + "/"
    }

    /// Where a page's built file sits under the site's `public/`: its
    /// `index.html`, or the file itself for a `url` that names one.
    public static func publishedFile(of pagePath: String) -> String {
        isFile(pagePath) ? pagePath : pagePath + "index.html"
    }

    private static func isFile(_ path: String) -> Bool {
        !path.hasSuffix("/") && !(path as NSString).pathExtension.isEmpty
    }

    /// The post's opening paragraph: the first run of text lines after the
    /// front-matter, past headings, images, shortcodes and comments, joined
    /// into one line. Nil when the post has none.
    public static func intro(of text: String) -> String? {
        let document = MarkdownDocument(text)
        let start = document.frontMatterRange?.upperBound ?? 0
        var lines: [String] = []
        var fence = false
        for index in start..<document.lines.count {
            let line = document[index].text.trimmingWhitespace()
            if line.hasPrefix("```") || line.hasPrefix("~~~") { fence.toggle(); continue }
            if fence { continue }
            if line.isEmpty {
                if !lines.isEmpty { break }
                continue
            }
            let skipped = line.hasPrefix("#") || line.hasPrefix("![") || line.hasPrefix("{{") || line.hasPrefix("<")
                || line.hasPrefix("|") || line.hasPrefix("---")
            if skipped {
                if !lines.isEmpty { break }
                continue
            }
            lines.append(line)
        }
        return lines.isEmpty ? nil : lines.joined(separator: " ")
    }

    /// A title for a post without one, from its file or bundle name:
    /// `frying-ground-beef.md` reads "Frying ground beef".
    public static func fallbackTitle(of path: String) -> String {
        let parts = path.split(separator: "/").map(String.init)
        let name = isBundle(path) && parts.count > 1 ? parts[parts.count - 2] : parts.last ?? path
        let words = (name as NSString).deletingPathExtension
            .replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }
}
