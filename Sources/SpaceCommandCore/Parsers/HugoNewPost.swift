import Foundation

/// New post: where a draft goes in a site's content folder, and what it
/// starts with (docs/design/posts.md, Finishing Phase 11). With `hugo` the
/// archetype makes the text and `adjusted` sets its title; without it,
/// `draft` writes the front-matter itself.
public enum HugoNewPost {
    /// A content folder that holds posts, relative to the content folder
    /// (`posts`, `essays/technique`; empty at the top), and whether most of
    /// its posts are bundles (`<slug>/index.md`).
    public struct Section: Equatable, Sendable {
        public var path: String
        public var bundles: Bool

        public init(path: String, bundles: Bool) {
            self.path = path
            self.bundles = bundles
        }
    }

    /// How a site lays out its new posts, from its Site Info.
    public enum Layout: String, CaseIterable, Sendable {
        case matchSection, folders, singleFiles
    }

    /// New posts' layout in a few words, naming only the sections that go
    /// against the site's habit: "Single files everywhere", or "Single
    /// files, except recipes/ (folders)". Match each section's habit is
    /// what most sections do, single files on a tie.
    public static func summary(_ sections: [Section], layout: Layout) -> String {
        switch layout {
        case .folders: return "Folders everywhere"
        case .singleFiles: return "Single files everywhere"
        case .matchSection:
            let folders = sections.filter(\.bundles).count * 2 > sections.count
            let rule = folders ? "Folders" : "Single files"
            let others = sections.filter { $0.bundles != folders }.map { $0.path.isEmpty ? "the top level" : $0.path + "/" }
            guard !others.isEmpty else { return "\(rule) everywhere" }
            let names = others.count == 1 ? others[0]
                : others.dropLast().joined(separator: ", ") + (others.count > 2 ? ", and " : " and ") + others.last!
            return "\(rule), except \(names) (\(folders ? "single files" : "folders"))"
        }
    }

    /// The slug for a title: lowercased, accents folded, and hyphens
    /// between words. "Crème Brûlée, Again!" gives `creme-brulee-again`.
    public static func slug(_ title: String) -> String {
        let folded = title.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en"))
            .lowercased()
        var slug = ""
        var gap = false
        for character in folded {
            if character.isLetter || character.isNumber {
                if gap, !slug.isEmpty { slug.append("-") }
                slug.append(character)
                gap = false
            } else if character != "'" && character != "’" {
                gap = true
            }
        }
        return slug
    }

    /// The sections posts sit in, from their paths inside the content
    /// folder, newest post first: the newest post's section leads, then
    /// each other in the order its newest post comes.
    public static func sections(of paths: [String]) -> [Section] {
        var order: [String] = []
        var counts: [String: (bundles: Int, all: Int)] = [:]
        for path in paths {
            let section = sectionPath(of: path)
            if counts[section] == nil { order.append(section) }
            let bundle = HugoContent.isBundle(path)
            counts[section, default: (0, 0)].all += 1
            if bundle { counts[section, default: (0, 0)].bundles += 1 }
        }
        return order.map { section in
            let count = counts[section] ?? (0, 0)
            return Section(path: section, bundles: count.bundles * 2 > count.all)
        }
    }

    /// A post's section: its folders, less a bundle's own.
    public static func sectionPath(of path: String) -> String {
        var folders = path.split(separator: "/").dropLast().map(String.init)
        if HugoContent.isBundle(path) { folders = Array(folders.dropLast()) }
        return folders.joined(separator: "/")
    }

    /// The new post's path inside the content folder.
    public static func path(section: String, slug: String, bundle: Bool) -> String {
        let name = bundle ? "\(slug)/index.md" : "\(slug).md"
        return section.isEmpty ? name : "\(section)/\(name)"
    }

    /// The archetype `hugo` would pick for a section, by its first folder,
    /// relative to the site: a bundle archetype's `index.md`, the
    /// section's file, then `default.md`.
    public static func archetypeCandidates(section: String) -> [String] {
        let kind = section.split(separator: "/").first.map(String.init)
        return (kind.map { ["archetypes/\($0)/index.md", "archetypes/\($0).md"] } ?? []) + ["archetypes/default.md"]
    }

    /// The front-matter format for a new post: the archetype's, else the
    /// site's newest post's, else YAML.
    public static func format(archetype: String?, post: String?) -> FrontMatter.Format {
        for text in [archetype, post].compactMap(\.self) {
            switch text.split(whereSeparator: \.isNewline).first?.trimmingWhitespace() {
            case "+++": return .toml
            case "---": return .yaml
            default: continue
            }
        }
        return .yaml
    }

    /// A draft written without `hugo`: the title, the date (now, with its
    /// offset) and `draft: true`, then any archetype field and body line
    /// with no template action (`{{`) in it.
    public static func draft(title: String, date: Date, timeZone: TimeZone = .current,
                             format: FrontMatter.Format, archetype: String? = nil) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = timeZone
        formatter.formatOptions = [.withInternetDateTime]
        let stamp = formatter.string(from: date)
        let delimiter = format == .toml ? "+++" : "---"
        let assign = format == .toml ? " = " : ": "
        var lines = [delimiter, "title\(assign)\(quoted(title))", "date\(assign)\(stamp)", "draft\(assign)true"]
        let kept = archetype.map(Self.kept) ?? (fields: [], body: [])
        lines += kept.fields
        lines.append(delimiter)
        if !kept.body.isEmpty { lines += [""] + kept.body }
        return lines.joined(separator: "\n") + "\n"
    }

    /// What `hugo new content` made, with the title as typed, and
    /// `draft: true` if the archetype left it out.
    public static func adjusted(_ text: String, title: String) -> String {
        var lines = TextLines(text)
        guard let frontMatter = FrontMatter(MarkdownDocument(lines: lines.contents)) else { return text }
        let assign = frontMatter.format == .toml ? " = " : ": "
        let titleLine = "title\(assign)\(quoted(title))"
        if let field = frontMatter["title"] {
            lines[field.line] = titleLine
        } else {
            lines.lines.insert(TextLines.Line(titleLine, terminator: lines.newline), at: frontMatter.range.lowerBound + 1)
        }
        let adjusted = lines.text
        guard frontMatter["draft"] == nil, case .success(let drafted) = FrontMatterEditor.set("draft", to: "true", in: adjusted) else {
            return adjusted
        }
        return drafted
    }

    /// A double-quoted string, which YAML and TOML both read.
    public static func quoted(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    /// An archetype's fields and body lines with no template action:
    /// a field is its key line and the indented lines under it, and goes
    /// whole. Title, date and draft are written anyway.
    static func kept(from archetype: String) -> (fields: [String], body: [String]) {
        let document = MarkdownDocument(archetype)
        let lines = document.lines.map(\.text)
        guard let range = document.frontMatterRange else {
            return ([], body(lines))
        }
        var entries: [[String]] = []
        for line in lines[(range.lowerBound + 1)..<(range.upperBound - 1)] {
            if let first = line.first, !first.isWhitespace, first != "-" || entries.isEmpty {
                entries.append([line])
            } else if !entries.isEmpty {
                entries[entries.count - 1].append(line)
            }
        }
        let fields = entries.filter { entry in
            let key = entry[0].split(whereSeparator: { $0 == ":" || $0 == "=" }).first?.trimmingWhitespace() ?? ""
            return !["title", "date", "draft"].contains(key) && !entry.contains { $0.contains("{{") }
        }
        return (fields.flatMap(\.self), body(Array(lines[range.upperBound...])))
    }

    private static func body(_ lines: [String]) -> [String] {
        var kept = lines.filter { !$0.contains("{{") }
        while kept.first?.trimmingWhitespace().isEmpty == true { kept.removeFirst() }
        while kept.last?.trimmingWhitespace().isEmpty == true { kept.removeLast() }
        return kept
    }
}
