/// Changes to front-matter keys, for Publish and Unpublish (`draft:`) and
/// Mark Reviewed (`reviewed:`). Only the value changes; the key, its
/// spacing and the rest of the block stay as written.
public enum FrontMatterEditor {
    /// Sets `key` to `value`, written bare (`true`, `2026-10-16`). A key that
    /// isn't there is added at the end of the front-matter.
    public static func set(_ key: String, to value: String, in text: String) -> Result<String, Refusal> {
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        guard let frontMatter = FrontMatter(document) else {
            return .failure(.notApplicable("It has no front-matter."))
        }

        if let field = frontMatter[key] {
            if field.value == value, field.list == nil { return .failure(.notApplicable("Already \(value).")) }
            let line = lines[field.line]
            let separator: Character = frontMatter.format == .toml ? "=" : ":"
            guard let split = line.firstIndex(of: separator) else {
                return .failure(.notApplicable("Couldn't read \(key)."))
            }
            let afterSeparator = line[line.index(after: split)...]
            let spacing = afterSeparator.prefix(while: { $0 == " " || $0 == "\t" })
            // A trailing comment stays.
            let comment = FrontMatter.withoutComment(afterSeparator.dropFirst(spacing.count)).comment
            let quote = afterSeparator.dropFirst(spacing.count).first.flatMap { $0 == "\"" || $0 == "'" ? $0 : nil }
            let isString = Int(value) == nil && !["true", "false"].contains(value)
            let written = quote.map { "\($0)\(value)\($0)" } ?? (frontMatter.format == .toml && isString ? "\"\(value)\"" : value)
            lines[field.line] = String(line[...split]) + (spacing.isEmpty ? " " : String(spacing)) + written + comment
            // A YAML block list or map under the key goes with the old value.
            if frontMatter.format == .yaml, field.value.isEmpty {
                var end = field.line + 1
                while end < frontMatter.keysEnd, let first = lines[end].first, first == " " || first == "\t" || first == "-" { end += 1 }
                if end > field.line + 1 { lines.lines.removeSubrange((field.line + 1)..<end) }
            }
            return .success(lines.text)
        }

        let written = frontMatter.format == .toml
            ? "\(key) = \(Int(value) == nil && !["true", "false"].contains(value) ? "\"\(value)\"" : value)"
            : "\(key): \(value)"
        // Before a TOML table, and the blank lines above it.
        var at = frontMatter.keysEnd
        while at > frontMatter.range.lowerBound + 1, at < frontMatter.range.upperBound - 1,
              lines[at - 1].trimmingWhitespace().isEmpty { at -= 1 }
        lines.lines.insert(TextLines.Line(written, terminator: lines.newline), at: at)
        return .success(lines.text)
    }

    /// Mark Reviewed: today's date in the doc's `reviewed:`, or in its
    /// `updated:` when that's the one it keeps, as the drift check reads
    /// them. A doc with neither gets `reviewed:`.
    public static func markReviewed(_ text: String, day: String) -> Result<String, Refusal> {
        let frontMatter = FrontMatter(MarkdownDocument(text))
        let key = frontMatter?["reviewed"] == nil && frontMatter?["updated"] != nil ? "updated" : "reviewed"
        return set(key, to: day, in: text)
    }

    /// Publish: `draft: false`. A post without `draft` is already published.
    public static func publish(_ text: String) -> Result<String, Refusal> {
        let document = MarkdownDocument(text)
        guard let frontMatter = FrontMatter(document) else { return .failure(.notApplicable("It has no front-matter.")) }
        guard frontMatter.bool("draft") == true else { return .failure(.notApplicable("Already published.")) }
        return set("draft", to: "false", in: text)
    }

    /// Unpublish: `draft: true`.
    public static func unpublish(_ text: String) -> Result<String, Refusal> {
        set("draft", to: "true", in: text)
    }
}
