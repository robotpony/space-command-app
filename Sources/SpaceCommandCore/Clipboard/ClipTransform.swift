import Foundation

/// What the Clipboard tab can do to a copy (docs/architecture.md, Clipboard
/// tools). Markdown is the working format: plain text is treated as
/// Markdown, and rich text arrives converted to it.
public enum ClipTransform: String, CaseIterable, Hashable, Sendable {
    case stripPrompts, unwrap, markdown, plain, typography, verbatim

    public var title: String {
        switch self {
        case .stripPrompts: "Strip prompts"
        case .unwrap: "Unwrap"
        case .markdown: "Markdown"
        case .plain: "Plain"
        case .typography: "Typography"
        case .verbatim: "Verbatim"
        }
    }

    /// The ones turning this on turns off. Verbatim keeps every space and
    /// character, so it can't combine with transforms that change them;
    /// Markdown and Plain are either-or.
    public var clashes: Set<ClipTransform> {
        switch self {
        case .verbatim: [.unwrap, .plain, .typography]
        case .unwrap, .typography: [.verbatim]
        case .plain: [.verbatim, .markdown]
        case .markdown: [.plain]
        case .stripPrompts: []
        }
    }

    /// `set` with `transform` turned on or off, clashes resolved.
    public static func toggling(_ transform: ClipTransform, in set: Set<ClipTransform>) -> Set<ClipTransform> {
        if set.contains(transform) { return set.subtracting([transform]) }
        return set.subtracting(transform.clashes).union([transform])
    }

    /// The transforms in `set` applied in a fixed order: prompts, unwrap,
    /// then format, typography and verbatim last.
    public static func apply(_ set: Set<ClipTransform>, to text: String) -> String {
        var result = text
        for transform in allCases where set.contains(transform) {
            result = transform.apply(to: result)
        }
        return result
    }

    public func apply(to text: String) -> String {
        switch self {
        case .stripPrompts: Self.stripPrompts(text)
        case .unwrap: Self.unwrap(text)
        case .markdown: text
        case .plain: Self.plain(text)
        case .typography: Self.typography(text)
        case .verbatim: "```\n" + Self.trimTrailing(text) + "\n```"
        }
    }

    // MARK: The transforms

    /// `$ swift build` reads `swift build`.
    static func stripPrompts(_ text: String) -> String {
        lines(text).map { line in
            guard let match = line.prefixMatch(of: #/\s*[$%>] /#) else { return line }
            return String(line[match.range.upperBound...])
        }.joined(separator: "\n")
    }

    /// Terminal hard-wrapping undone: the common indent goes, the lines of
    /// each paragraph join, and trailing spaces go. List items, headings,
    /// quotes and fenced code keep their own lines.
    static func unwrap(_ text: String) -> String {
        let all = lines(text)
        let indent = all.filter { !$0.trimmingWhitespace().isEmpty }
            .map { $0.prefix { $0 == " " || $0 == "\t" }.count }.min() ?? 0
        var out: [String] = []
        var fence = false
        var joinable = false
        for raw in all {
            let line = trimTrailing(String(raw.dropFirst(min(indent, raw.prefix { $0 == " " || $0 == "\t" }.count))))
            let trimmed = line.trimmingWhitespace()
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                fence.toggle()
                out.append(line)
                joinable = false
                continue
            }
            if fence || trimmed.isEmpty {
                out.append(line)
                joinable = false
                continue
            }
            let starts = trimmed.prefixMatch(of: /([-*+] |\d+[.)] |#|>|\|)/) != nil
            if joinable, !starts {
                out[out.count - 1] += " " + trimmed
            } else {
                out.append(line)
            }
            joinable = true
        }
        return out.joined(separator: "\n")
    }

    /// Markdown's marks taken out: emphasis, code ticks, heading marks, and
    /// links reduced to their text.
    static func plain(_ text: String) -> String {
        var fence = false
        return lines(text).compactMap { line -> String? in
            let trimmed = line.trimmingWhitespace()
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                fence.toggle()
                return nil
            }
            if fence { return line }
            var result = line
            result.replace(/^(\s*)#{1,6}\s+/) { $0.output.1 + "" }
            result.replace(/!?\[([^\]]*)\]\([^)]*\)/) { String($0.output.1) }
            result.replace(/\*\*(.+?)\*\*|__(.+?)__/) { String($0.output.1 ?? $0.output.2 ?? "") }
            // Single marks need a non-word character (or the start) before them.
            result.replace(/(^|[^\w*])\*(?!\s)([^*]+?)\*(?![\w*])/) { $0.output.1 + $0.output.2 }
            result.replace(/(^|\W)_(?!\s)([^_]+?)_(?!\w)/) { $0.output.1 + $0.output.2 }
            result.replace(/`([^`]+)`/) { String($0.output.1) }
            return result
        }.joined(separator: "\n")
    }

    /// Curly quotes, dashes, arrows and an ellipsis, outside code.
    static func typography(_ text: String) -> String {
        var fence = false
        return lines(text).map { line -> String in
            let trimmed = line.trimmingWhitespace()
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                fence.toggle()
                return line
            }
            if fence { return line }
            // Inline code stays as written: only the parts between ticks change.
            return line.split(separator: "`", omittingEmptySubsequences: false).enumerated().map { index, part in
                index % 2 == 1 ? String(part) : typeset(String(part))
            }.joined(separator: "`")
        }.joined(separator: "\n")
    }

    private static func typeset(_ text: String) -> String {
        var result = text
        result.replace("--", with: "—")
        result.replace("->", with: "→")
        result.replace("<-", with: "←")
        result.replace("...", with: "…")
        var out = ""
        var previous: Character?
        for character in result {
            let opens = previous.map { $0.isWhitespace || "([{—".contains($0) } ?? true
            switch character {
            case "\"": out.append(opens ? "“" : "”")
            case "'": out.append(opens ? "‘" : "’")
            default: out.append(character)
            }
            previous = character
        }
        return out
    }

    static func lines(_ text: String) -> [String] {
        text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    static func trimTrailing(_ text: String) -> String {
        String(text.reversed().drop { $0 == " " || $0 == "\t" || $0 == "\n" }.reversed())
    }
}

/// What the app noticed about a copy, and what it suggests. Suggest, never
/// apply: nothing changes until Copy.
public struct ClipAnalysis: Equatable, Sendable {
    /// "Hard-wrapped text", "Shell prompts": shown in Sage under the copy.
    public var hint: String?
    /// The chips offered for this copy, in order.
    public var offered: [ClipTransform]
    /// Already on when the copy opens.
    public var suggested: Set<ClipTransform>
    /// Shown in mono: code or terminal output.
    public var looksLikeCode: Bool

    public init(hint: String?, offered: [ClipTransform], suggested: Set<ClipTransform>, looksLikeCode: Bool) {
        self.hint = hint
        self.offered = offered
        self.suggested = suggested
        self.looksLikeCode = looksLikeCode
    }

    /// `rich` is a copy that came as rich text or HTML, already turned into
    /// Markdown; `links` whether it held any.
    public static func of(_ text: String, rich: Bool = false, links: Bool = false) -> ClipAnalysis {
        let code = text.firstMatch(of: #/(?m)^( {2,}|\t)\S|[{};]\s*$|^\s*\$ /#) != nil
        if rich {
            return ClipAnalysis(hint: links ? "Rich text with a link" : "Rich text",
                                offered: [.markdown, .plain, .typography], suggested: [.markdown], looksLikeCode: false)
        }
        let lines = ClipTransform.lines(text.trimmingCharacters(in: .newlines))
        if lines.contains(where: { $0.prefixMatch(of: #/\s*\$ /#) != nil }) {
            return ClipAnalysis(hint: "Shell prompts", offered: [.stripPrompts, .verbatim],
                                suggested: [.stripPrompts], looksLikeCode: true)
        }
        if lines.count > 1, text.firstMatch(of: /(?m)-{2,}[>+|]|[<+|]-{2,}|^\s*[|+^]\s|\S {3,}\S/) != nil {
            return ClipAnalysis(hint: "Line art or aligned text", offered: [.verbatim, .unwrap, .typography],
                                suggested: [.verbatim], looksLikeCode: true)
        }
        if isHardWrapped(lines) {
            let markdown = text.firstMatch(of: /\*\*|\[[^\]]+\]\(|(?m)^#{1,6} |`/) != nil
            return ClipAnalysis(hint: markdown ? "Hard-wrapped Markdown" : "Hard-wrapped text",
                                offered: [.unwrap, .plain, .typography], suggested: [.unwrap], looksLikeCode: code)
        }
        if text.firstMatch(of: /--|->|\.\.\.|"|'/) != nil {
            return ClipAnalysis(hint: "Straight quotes and dashes", offered: [.typography], suggested: [.typography],
                                looksLikeCode: code)
        }
        return ClipAnalysis(hint: nil, offered: [], suggested: [], looksLikeCode: code)
    }

    /// Two prose lines in a row, neither a list item, heading or fence:
    /// one paragraph broken across lines.
    static func isHardWrapped(_ lines: [String]) -> Bool {
        var previousProse = false
        for line in lines {
            let trimmed = line.trimmingWhitespace()
            let prose = !trimmed.isEmpty && trimmed.prefixMatch(of: /([-*+] |\d+[.)] |#|>|\||```)/) == nil
            if prose, previousProse { return true }
            previousProse = prose
        }
        return false
    }
}
