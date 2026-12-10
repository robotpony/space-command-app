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
    /// True when the title carries `#focus`, which Publish leaves in place
    /// (question 31); nil otherwise. Set by the scanner, from the file.
    public var titleFocus: Bool?
    /// `published:`, Jekyll's and Eleventy's draft flag (false is a draft),
    /// read for a plain Markdown blog (question 151); nil without one.
    public var published: Bool?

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
        guard ["title", "date", "draft", "published"].contains(where: { frontMatter[$0] != nil }) else { return nil }
        title = frontMatter.string("title").map(FileFocus.displayTitle)?.nilIfEmpty
        date = ["date", "publishDate"].lazy.compactMap { frontMatter.day($0) }.first.map { day in
            String(format: "%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0)
        }
        draft = frontMatter.bool("draft") ?? false
        published = frontMatter.bool("published")
        note = frontMatter.string("working_on")
        let own: Set<String> = ["title", "date", "publishDate", "draft", "published", "working_on"]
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
    /// The `theme` setting, a name or a list.
    public var theme: [String]?
    /// Where themes live, when not `themes`.
    public var themesDir: String?

    public init(contentDir: String? = nil, baseURL: String? = nil, ignoreFiles: [String]? = nil,
                theme: [String]? = nil, themesDir: String? = nil) {
        self.contentDir = contentDir
        self.baseURL = baseURL
        self.ignoreFiles = ignoreFiles
        self.theme = theme
        self.themesDir = themesDir
    }

    /// The local folders a config's `module.replacements` points at
    /// ("github.com/a/b -> b, github.com/c/d -> ../d"), relative to the
    /// themes folder unless absolute. Read from any line, so a table or a
    /// file of its own (`config/_default/module.toml`) is no matter.
    public static func replacementTargets(in text: String) -> [String] {
        text.split(whereSeparator: \.isNewline).flatMap { line -> [String] in
            guard let match = String(line).firstMatch(of: /^\s*"?(?:module\.)?replacements"?\s*[:=]\s*(.+)$/) else { return [] }
            return match.1.split(separator: ",").compactMap { pair -> String? in
                guard let arrow = pair.range(of: "->") else { return nil }
                let target = pair[arrow.upperBound...].trimmingCharacters(in: CharacterSet(charactersIn: " \"'[]"))
                return target.isEmpty ? nil : target
            }
        }
    }

    /// The other files that can hold `module.replacements`.
    public static let moduleFiles = ["toml", "yaml", "yml", "json"].map { "config/_default/module.\($0)" }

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
                      ignoreFiles: object?["ignoreFiles"] as? [String],
                      theme: object?["theme"] as? [String] ?? (object?["theme"] as? String).map { [$0] },
                      themesDir: object?["themesDir"] as? String)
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
        theme = lists["theme"] ?? values["theme"].map { [$0] }
        themesDir = values["themesDir"]
    }

    /// Fills what this config leaves out from `other`, read later.
    public func merged(with other: HugoConfig) -> HugoConfig {
        HugoConfig(contentDir: contentDir ?? other.contentDir, baseURL: baseURL ?? other.baseURL,
                   ignoreFiles: ignoreFiles ?? other.ignoreFiles, theme: theme ?? other.theme,
                   themesDir: themesDir ?? other.themesDir)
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
        var comment = false
        for index in start..<document.lines.count {
            let line = document[index].text.trimmingWhitespace()
            if line.hasPrefix("```") || line.hasPrefix("~~~") { fence.toggle(); continue }
            if fence { continue }
            // An HTML comment over several lines (the draft notes) is skipped whole.
            if comment {
                if line.contains("-->") { comment = false }
                continue
            }
            if line.hasPrefix("<!--"), !line.contains("-->") {
                if !lines.isEmpty { break }
                comment = true
                continue
            }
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

    /// What a post's detail card counts: the words of its prose, leaving out
    /// headings, code, HTML comments (the draft notes) and shortcodes, and
    /// its headings, each at its zero-based line, so a section's → can
    /// open the post there (docs/design/posts.md, A post's detail).
    public struct Outline: Sendable, Equatable {
        public var words: Int
        public var headings: [(text: String, level: Int, line: Int)]

        /// Its `##` sections.
        public var sections: Int { headings.count { $0.level == 2 } }

        /// The first heading with this text, at any level.
        public func line(of heading: String) -> Int? {
            headings.first { $0.text == heading }?.line
        }

        public static func == (a: Outline, b: Outline) -> Bool {
            a.words == b.words && a.headings.map(\.text) == b.headings.map(\.text)
                && a.headings.map(\.level) == b.headings.map(\.level) && a.headings.map(\.line) == b.headings.map(\.line)
        }
    }

    public static func outline(of text: String) -> Outline {
        let document = MarkdownDocument(text)
        var outline = Outline(words: 0, headings: [])
        var comment = false
        for line in document.lines where line.isBody {
            var text = Substring(line.text)
            if comment {
                guard let close = text.range(of: "-->") else { continue }
                comment = false
                text = text[close.upperBound...]
            }
            if let heading = line.heading {
                outline.headings.append((heading.text, heading.level, line.index))
                continue
            }
            // Comments within the line, and one left open to a later line.
            var prose = ""
            while let open = text.range(of: "<!--") {
                prose += text[..<open.lowerBound]
                guard let close = text[open.upperBound...].range(of: "-->") else {
                    comment = true
                    text = ""
                    break
                }
                text = text[close.upperBound...]
            }
            prose += text
            let trimmed = prose.trimmingWhitespace()
            if trimmed.hasPrefix("{{") { continue }
            outline.words += trimmed.split(whereSeparator: \.isWhitespace).count { word in
                word.contains { $0.isLetter || $0.isNumber }
            }
        }
        return outline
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

/// What Preview reads from `hugo server`'s output.
public enum HugoServer {
    /// The command Preview runs in a site's folder, unless Settings changes
    /// it: drafts (`-D`) and posts dated in the future (`-F`) too, so every
    /// post Posts lists has a page.
    /// `--renderToMemory`, since current Hugo serves from disk, writing
    /// drafts into the site's `public/` otherwise (T165).
    public static let defaultCommand = "hugo server -D -F --renderToMemory"

    /// Defaults before this one, read as the default, so a field that was
    /// only ever the default follows it.
    public static let oldDefaults = ["hugo server -D", "hugo server -D -F"]

    /// The server's address from `hugo`'s "Web Server is available at …"
    /// line: its scheme, host and port, without the site's path. `hugo`
    /// picks another port when 1313 is taken, so it's read, never assumed.
    /// Nil for any other line.
    ///
    /// The host is the bind address `hugo` prints, when it's a loopback
    /// one: `localhost` tries ::1 first, so with another server on the
    /// port over IPv6 it reached that one, not ours bound to 127.0.0.1. A
    /// wildcard bind reads as 127.0.0.1; any other keeps the printed host.
    public static func address(in line: String) -> URL? {
        let marker = "Web Server is available at "
        let line = plain(line)
        guard let start = line.range(of: marker)?.upperBound else { return nil }
        let rest = line[start...]
        var text = String(rest.prefix { !$0.isWhitespace })
        // Older versions print `//localhost:1313/` for a baseURL without a scheme.
        if text.hasPrefix("//") { text = "http:" + text }
        guard var parts = URLComponents(string: text), parts.host != nil, parts.port != nil else { return nil }
        if let bind = bindAddress(in: line) {
            if ["0.0.0.0", "::", ""].contains(bind) {
                parts.host = "127.0.0.1"
            } else if bind.hasPrefix("127.") || bind == "::1" {
                parts.host = bind.contains(":") ? "[\(bind)]" : bind
            }
        }
        parts.path = ""
        parts.query = nil
        parts.fragment = nil
        return parts.url
    }

    /// The X of a "(bind address X)", brackets taken off.
    private static func bindAddress(in line: String) -> String? {
        guard let start = line.range(of: "(bind address ")?.upperBound,
              let end = line[start...].firstIndex(of: ")") else { return nil }
        return line[start..<end].trimmingCharacters(in: CharacterSet(charactersIn: "[] "))
    }

    /// A page's local address: the server's, then `baseURL`'s path (as for
    /// View on Site), then the page path. An empty page path is the site's
    /// own local address.
    public static func pageURL(server: URL, baseURL: URL?, pagePath: String = "") -> URL {
        let sitePath = baseURL?.path(percentEncoded: false).trimmingCharacters(in: CharacterSet(charactersIn: "/")) ?? ""
        let root = sitePath.isEmpty ? server.appending(path: "") : server.appending(path: sitePath + "/")
        return pagePath.isEmpty ? root : root.appending(path: pagePath)
    }

    /// The line an error leaves: the last `ERROR` line that says something
    /// (with one error left, `hugo` ends on "logged 1 error(s)"), else the
    /// last line, without terminal colours or the prefix, and with the
    /// site's folder taken out of its paths.
    public static func errorLine(in output: String, folder: String? = nil) -> String? {
        let line = errorLines(in: output).last ?? output.split(whereSeparator: \.isNewline).map { plain(String($0)) }
            .last { !$0.isEmpty && !isSummary($0) }.map(withoutPrefix)
        return line.map { withoutFolder($0, folder) }
    }

    /// Why a server stopped on its own: the command itself was wrong (not
    /// found, or a flag `hugo` doesn't know, when it prints its usage), or it
    /// ran and the site failed to build (a config or template error).
    public enum Failure: Equatable, Sendable {
        case command, site
    }

    /// A failed run's kind, from its exit status (127 and 126: the shell
    /// couldn't find or run it) and its output.
    public static func failure(status: Int32, output: String) -> Failure {
        if status == 126 || status == 127 { return .command }
        if ["unknown flag", "unknown shorthand flag", "unknown command", "command not found"].contains(where: { output.contains($0) }) {
            return .command
        }
        // `hugo` prints its usage after a broken config, too.
        if output.contains("ERROR command error:") { return .site }
        return output.contains("\nUsage:\n") ? .command : .site
    }

    /// A line without its terminal colour codes, trimmed.
    public static func plain(_ line: String) -> String {
        line.replacing(/\u{1B}\[[0-9;]*[A-Za-z]/, with: "").trimmingWhitespace()
    }

    /// The command as Preview runs it: a `hugo server` (or `hugo serve`)
    /// command is given `--port` (from `freePort`) and `--baseURL` at
    /// 127.0.0.1 with the site's own path (`basePath`, "/blog/"), unless it
    /// names them, so its pages link the address Preview opens (T165). Any
    /// other command, a script say, runs as written.
    public static func prepared(_ command: String, basePath: String, freePort: () -> Int?) -> String {
        let words = command.split(whereSeparator: \.isWhitespace).map(String.init)
        guard words.count >= 2, words[0] == "hugo", words[1] == "server" || words[1] == "serve" else { return command }
        var command = command
        var port = Self.port(in: words)
        if port == nil, !setsPort(command), let free = freePort() {
            port = free
            command += " --port \(free)"
        }
        let setsBase = words.contains { $0 == "-b" || $0 == "--baseURL" || $0.hasPrefix("--baseURL=") || $0.hasPrefix("-b=") }
        if !setsBase, let port {
            let path = "/" + basePath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            // Quoted: the path comes from the site's own config.
            command += " --baseURL " + Shell.quoted("http://127.0.0.1:\(port)\(path == "/" ? "/" : path + "/")")
        }
        return command
    }

    /// The port a whole command names, if any.
    public static func port(in command: String) -> Int? {
        port(in: command.split(whereSeparator: \.isWhitespace).map(String.init))
    }

    /// The port a command names with `-p` (Jekyll's `-P`), `--port` or `--port=`.
    static func port(in words: [String]) -> Int? {
        for (at, word) in words.enumerated() {
            if word.hasPrefix("--port=") { return Int(word.dropFirst(7)) }
            // Jekyll's is `-P`.
            if word == "-p" || word == "-P" || word == "--port", at + 1 < words.count { return Int(words[at + 1]) }
        }
        return nil
    }

    /// A site's preview-only config, layered on its main one for Preview:
    /// `hugo.preview.toml`, or any `*.preview.toml`, `.yaml` or `.json`
    /// (docs/design/posts.md, Preview and a site's preview config).
    public static func isPreviewConfig(_ name: String) -> Bool {
        let parts = name.split(separator: ".")
        return parts.count >= 3 && parts[parts.count - 2] == "preview" && ["toml", "yaml", "yml", "json"].contains(parts.last!)
    }

    /// The folders a TOML config's module mounts read from (`source = "…"`),
    /// relative to the site or absolute, beyond Hugo's own (`content`,
    /// `static` and the rest, which may be missing): an offer to use it
    /// waits until each one is there (a submodule checked out, say).
    public static func mountSources(inTOML text: String) -> [String] {
        let own: Set = ["content", "data", "layouts", "i18n", "archetypes", "assets", "static"]
        return text.split(whereSeparator: \.isNewline).compactMap { line -> String? in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("source"), let equals = trimmed.firstIndex(of: "=") else { return nil }
            let value = trimmed[trimmed.index(after: equals)...].trimmingCharacters(in: .whitespaces)
            guard value.hasPrefix("\""), let end = value.dropFirst().firstIndex(of: "\"") else { return nil }
            return String(value[value.index(after: value.startIndex)..<end])
        }.filter { !own.contains($0) }
    }

    /// The command Preview runs with a site's preview config: the default,
    /// with the main config and the preview one, in that order.
    public static func command(config: String, preview: String) -> String {
        // Quoted: both are the site's own file names.
        "\(defaultCommand) --config " + Shell.quoted("\(config),\(preview)")
    }

    /// Whether `command` names its own port, which Preview then leaves alone.
    public static func setsPort(_ command: String) -> Bool {
        command.split(whereSeparator: \.isWhitespace).contains { $0 == "-p" || $0 == "--port" || $0.hasPrefix("--port=") }
    }
}
