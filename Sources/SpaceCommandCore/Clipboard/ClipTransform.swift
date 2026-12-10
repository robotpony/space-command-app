import Foundation

/// What the Clipboard tab can do to a copy (docs/architecture.md, Clipboard
/// tools). Markdown is the working format: plain text is treated as
/// Markdown, and rich text arrives converted to it.
public enum ClipTransform: String, CaseIterable, Hashable, Sendable {
    // In the order they apply.
    case cleanLink, stripPrompts, unindent, unwrap, notion, markdown, plain, slack, typography, verbatim

    public var title: String {
        switch self {
        case .cleanLink: "Clean Link"
        case .stripPrompts: "Strip prompts"
        case .unindent: "Unindent"
        // Its stored key stays `unwrap`, so hotkeys and the Services selector survive (0.79.0).
        case .unwrap: "Reflow"
        case .markdown: "Markdown"
        case .plain: "Plain"
        case .slack: "Slack"
        case .notion: "Notion"
        // Its stored key stays `typography`, so hotkeys set before 0.56.2 survive.
        case .typography: "Smart Quotes"
        case .verbatim: "Verbatim"
        }
    }

    /// The formats, either-or, which the Clipboard tab shows as one chip
    /// when more than one is offered (docs/design/clipboard.md, the naming
    /// pass).
    public static let formats: [ClipTransform] = [.markdown, .plain, .slack]

    /// The ones turning this on turns off. Verbatim keeps every space and
    /// character, so it can't combine with transforms that change them;
    /// Markdown and Plain are either-or.
    public var clashes: Set<ClipTransform> {
        switch self {
        case .verbatim: [.unindent, .unwrap, .plain, .slack, .notion, .typography]
        case .unindent, .unwrap, .typography, .notion: [.verbatim]
        case .plain: [.verbatim, .markdown, .slack]
        case .markdown: [.plain, .slack]
        case .slack: [.verbatim, .markdown, .plain]
        case .stripPrompts, .cleanLink: []
        }
    }

    /// `set` with `transform` turned on or off, clashes resolved.
    public static func toggling(_ transform: ClipTransform, in set: Set<ClipTransform>) -> Set<ClipTransform> {
        if set.contains(transform) { return set.subtracting([transform]) }
        return set.subtracting(transform.clashes).union([transform])
    }

    /// The transforms in `set` applied in a fixed order: Clean Link,
    /// prompts, unindent, unwrap, the Notion clean-up, then format,
    /// typography and verbatim last. `style` is how Markdown writes
    /// headings, bullets, emphasis and links, `unindent` which indent
    /// Unindent takes out, and `linkParameters` what Clean Link removes.
    /// A lone trailing newline goes quietly, whatever's on, except with
    /// Verbatim.
    public static func apply(_ set: Set<ClipTransform>, to text: String, style: MarkdownStyle = .standard,
                             unindent: UnindentMode = .common, linkParameters: [String] = LinkCleaner.defaults) -> String {
        var result = set.contains(.verbatim) ? text : droppingLoneNewline(text)
        for transform in allCases where set.contains(transform) {
            result = transform.apply(to: result, style: style, unindent: unindent, linkParameters: linkParameters)
        }
        return result
    }

    public func apply(to text: String, style: MarkdownStyle = .standard, unindent: UnindentMode = .common,
                      linkParameters: [String] = LinkCleaner.defaults) -> String {
        switch self {
        case .cleanLink: LinkCleaner.clean(text, removing: linkParameters)
        case .stripPrompts: Self.stripPrompts(text)
        case .unindent: unindent.apply(to: text)
        case .unwrap: Self.unwrap(text)
        case .markdown: style.apply(to: text)
        case .plain: Self.plain(text)
        case .slack: Self.slack(text)
        case .notion: Self.notion(text)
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
    /// A paragraph starts at the margin, whatever its own indent was (a
    /// first-line indent, or a terminal's): its lines join, trimmed. List
    /// items, quotes, headings and tables keep their lines and indents, and
    /// so does code: fenced, or a block whose every line is indented four
    /// spaces past the rest, as Markdown reads it.
    static func unwrap(_ text: String) -> String {
        let all = lines(text)
        func indentOf(_ line: String) -> Int { line.prefix { $0 == " " || $0 == "\t" }.count }
        let indent = all.filter { !$0.trimmingWhitespace().isEmpty }.map(indentOf).min() ?? 0
        let shifted = all.map { trimTrailing(String($0.dropFirst(min(indent, indentOf($0))))) }
        var out: [String] = []
        // Each output line's block (nil for a blank line), so blocks that
        // touch can be spaced apart: a paragraph, a heading, a whole list,
        // a quote, a table, a fence, or indented code.
        enum Kind { case paragraph, heading, list, quote, table, fence, code }
        var blocks: [(kind: Kind, id: Int)?] = []
        var nextID = 0
        func append(_ line: String, _ kind: Kind, continuing: Bool = false) {
            if continuing, let last = blocks.last, let last { blocks.append(last) } else {
                nextID += 1
                blocks.append((kind, nextID))
            }
            out.append(line)
        }
        /// The block just before, when it's of `kind` and nothing blank came between.
        func follows(_ kind: Kind) -> Bool { blocks.last.flatMap { $0 }?.kind == kind }
        var fence = false
        var joinable = false
        var code = false
        for (at, line) in shifted.enumerated() {
            let trimmed = line.trimmingWhitespace()
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                // The opening line starts a block; its contents and closing line belong to it.
                append(line, .fence, continuing: fence)
                fence.toggle()
                joinable = false
                continue
            }
            if fence {
                append(line, .fence, continuing: true)
                continue
            }
            if trimmed.isEmpty {
                out.append(line)
                blocks.append(nil)
                (joinable, code) = (false, false)
                continue
            }
            let starts = trimmed.prefixMatch(of: /([-*+] |\d+[.)] |#|>|\|)/) != nil
            if code {
                append(line, .code, continuing: true)
            } else if joinable, !starts {
                out[out.count - 1] += " " + trimmed
            } else if starts {
                let item = trimmed.prefixMatch(of: #/[-*+] |\d+[.)] /#) != nil
                let heading = trimmed.prefixMatch(of: #/#{1,6} /#) != nil
                let kind: Kind = item ? .list : heading ? .heading
                    : trimmed.hasPrefix(">") ? .quote : trimmed.hasPrefix("|") ? .table : .paragraph
                // A list's items, a quote's lines and a table's rows stay together.
                append(line, kind, continuing: [.list, .quote, .table].contains(kind) && follows(kind))
                // A heading is one line: the prose after it is a paragraph of its own.
                if kind == .heading {
                    joinable = false
                    continue
                }
            } else {
                // A new paragraph: indented code if every line to the next
                // blank sits four or more in; otherwise it starts at the margin.
                let block = shifted[at...].prefix { !$0.trimmingWhitespace().isEmpty }
                if block.allSatisfy({ indentOf($0) >= 4 }) {
                    code = true
                    append(line, .code)
                } else {
                    append(trimmed, .paragraph)
                }
            }
            joinable = !code
        }
        // One blank line between blocks that touch, unless the copy is
        // line art or aligned text, which has no blocks to space.
        guard !Self.looksLikeLineArt(text) else { return out.joined(separator: "\n") }
        var spaced: [String] = []
        for (index, line) in out.enumerated() {
            if index > 0, let block = blocks[index], let before = blocks[index - 1], block.id != before.id {
                spaced.append("")
            }
            spaced.append(line)
        }
        return spaced.joined(separator: "\n")
    }

    /// Line art, a diagram or aligned columns: arrows and box edges drawn
    /// with dashes, pipes or pluses, or runs of spaces lining words up.
    static func looksLikeLineArt(_ text: String) -> Bool {
        lines(text).count > 1 && text.firstMatch(of: /(?m)-{2,}[>+|]|[<+|]-{2,}|^\s*[|+^]\s|\S {3,}\S/) != nil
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

    /// Slack's own format (mrkdwn): headings become bold, `**bold**` is
    /// `*bold*`, `*italic*` is `_italic_`, and `~~struck~~` is `~struck~`.
    /// Links stay `[text](url)`, which Slack's message box turns into links
    /// when pasted (as warped-command's Copy as Slack Markdown did). Code is
    /// left as written.
    static func slack(_ text: String) -> String {
        outsideCode(text) { line in
            if let match = line.wholeMatch(of: /#{1,6}\s+(.+?)\s*/) { return "*\(match.output.1)*" }
            return line.split(separator: "`", omittingEmptySubsequences: false).enumerated().map { index, part in
                index % 2 == 1 ? String(part) : slackInline(String(part))
            }.joined(separator: "`")
        }
    }

    private static func slackInline(_ text: String) -> String {
        // Markers stand in for converted bold, so the italic pass leaves it alone.
        let open = "\u{1}", close = "\u{2}"
        var result = text
        result.replace(/\*\*\*(.+?)\*\*\*|___(.+?)___/) { "_" + open + ($0.output.1 ?? $0.output.2 ?? "") + close + "_" }
        result.replace(/\*\*(.+?)\*\*/) { open + $0.output.1 + close }
        result.replace(/\*([^*\u{1}\u{2}]+?)\*/) { "_" + $0.output.1 + "_" }
        result.replace(/~~(.+?)~~/) { "~" + $0.output.1 + "~" }
        return result.replacingOccurrences(of: open, with: "*").replacingOccurrences(of: close, with: "*")
    }

    /// Lifecycle and priority tags, which mean nothing outside Space Command.
    /// Made once (CR-30); only read, so safe to share.
    nonisolated(unsafe) static let appTags = /\s*#(?:todos?|todones?|ideas?|ideation|principle|p[0-4]|focus|(?:snoozed?|future)(?:\/[\w-]+)?|moved)\b/

    /// The line without its lifecycle, priority, focus and snooze tags,
    /// read as the app reads tags, so a URL's `#fragment`, inline code and
    /// words like `#ideas-board` stay.
    static func withoutAppTags(_ line: String) -> String {
        var result = line
        for tag in TagExtractor.tags(in: line).reversed() where isAppTag(tag) {
            result = LineEdit.removing(result, tag: tag)
        }
        return result
    }

    private static func isAppTag(_ tag: Tag) -> Bool {
        switch tag.role {
        case .todo, .todone, .idea, .principle, .focus, .priority, .snooze: true
        default: tag.name == "moved"
        }
    }

    /// Obsidian's syntax, for pasting into Notion (from warped-command's
    /// Notion converter): wiki links become their text, embeds go, callouts
    /// become a bold label, and the app's own tags go.
    static func notion(_ text: String) -> String {
        outsideCode(text) { line in
            var result = line
            if let match = result.wholeMatch(of: /(>\s*)\[!(\w+)\][-+]?\s*(.*)/) {
                let label = match.output.2.prefix(1).uppercased() + match.output.2.dropFirst().lowercased()
                result = match.output.3.isEmpty ? "\(match.output.1)**\(label)**" : "\(match.output.1)**\(label):** \(match.output.3)"
            }
            result.replace(/!\[\[[^\]]+\]\]/, with: "")
            result.replace(/\[\[[^\]|]+\|([^\]]+)\]\]/) { String($0.output.1) }
            result.replace(/\[\[([^\]|]+)\]\]/) { String($0.output.1) }
            result = withoutAppTags(result)
            return trimTrailing(result)
        }
    }

    /// `transform` on each line outside fenced code.
    private static func outsideCode(_ text: String, _ transform: (String) -> String) -> String {
        var fence = false
        return lines(text).map { line in
            let trimmed = line.trimmingWhitespace()
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                fence.toggle()
                return line
            }
            return fence ? line : transform(line)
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

    /// `text` without its last newline when it's the only one at the end
    /// (`\n` or `\r\n`): a copied line's own ending, not a blank line.
    static func droppingLoneNewline(_ text: String) -> String {
        // `\r\n` is one Character, so one `removeLast` takes either.
        guard text.last?.isNewline == true else { return text }
        let rest = text.dropLast()
        return rest.last?.isNewline == true ? text : String(rest)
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
    /// The Unindent chip's first mode for this copy.
    public var unindent: UnindentMode

    public init(hint: String?, offered: [ClipTransform], suggested: Set<ClipTransform>, looksLikeCode: Bool,
                unindent: UnindentMode = .common) {
        self.hint = hint
        self.offered = offered
        self.suggested = suggested
        self.looksLikeCode = looksLikeCode
        self.unindent = unindent
    }

    /// `rich` is a copy that came as rich text or HTML, already turned into
    /// Markdown; `links` whether it held any. Rich text that's hard-wrapped,
    /// as a terminal's is, is offered Reflow, and Unindent as plain text is;
    /// other rich text gets neither. A copy with an indent to take out is
    /// offered Unindent, after Reflow, in Unindent ↳ (after the first line)
    /// when only the first line sits at the margin (a copy started
    /// mid-line), otherwise in Unindent. With `unindentByDefault` (Settings ›
    /// Clipboard, on) it's on whenever one of those two takes something out,
    /// since a block indented throughout is rarely wanted; Flush alone is
    /// only offered, as it flattens lists. Off, only Unindent ↳ is
    /// suggested.
    public static func of(_ text: String, rich: Bool = false, links: Bool = false,
                          unindentByDefault: Bool = true, unindentMode: UnindentMode = .common,
                          linkParameters: [String] = LinkCleaner.defaults) -> ClipAnalysis {
        // One link: Clean Link, on when there's tracking to take out, and
        // nothing else (the app offers Open).
        if !rich, LinkCleaner.link(in: text) != nil {
            let cleans = LinkCleaner.cleans(text, removing: linkParameters)
            return ClipAnalysis(hint: cleans ? "Link with tracking" : "Link", offered: cleans ? [.cleanLink] : [],
                                suggested: cleans ? [.cleanLink] : [], looksLikeCode: false)
        }
        var analysis = noticing(text, rich: rich, links: links)
        guard !analysis.offered.contains(.verbatim) || !analysis.suggested.contains(.verbatim) else { return analysis }
        let lines = ClipTransform.lines(text.trimmingCharacters(in: .newlines))
        let untidy = UnindentMode.untidy(text)
        // Rich text wrapped by a terminal (Claude Code's bold, say) unwraps
        // and unindents as plain text does, ahead of Markdown. Other rich
        // text (a web page's) never gets Unindent.
        if rich {
            guard isHardWrapped(lines) else { return analysis }
            analysis.offered.insert(.unwrap, at: 0)
            analysis.suggested.insert(.unwrap)
            analysis.hint = "Hard-wrapped rich text"
        }
        guard untidy || UnindentMode.allCases.contains(where: { $0.removes(from: lines) }) else { return analysis }
        let at = analysis.offered.firstIndex(of: .unwrap).map { $0 + 1 } ?? 0
        analysis.offered.insert(.unindent, at: at)
        // The chip starts in `unindentMode` (Settings › Clipboard), except
        // that the indent every line shares gives way to After the first
        // line for a copy started mid-line.
        let midLine = UnindentMode.firstLineAtMargin(lines)
        analysis.unindent = unindentMode == .common && midLine ? .ignoringFirstLine : unindentMode
        if midLine {
            analysis.suggested.insert(.unindent)
            if analysis.hint == nil { analysis.hint = "Indented after the first line" }
        } else if unindentByDefault, analysis.unindent.removes(from: lines) {
            analysis.suggested.insert(.unindent)
            if analysis.hint == nil { analysis.hint = "Indented" }
        } else if unindentByDefault, untidy {
            // Only the ends to tidy: blank lines, trailing spaces.
            analysis.suggested.insert(.unindent)
            if analysis.hint == nil { analysis.hint = "Spaces at the ends" }
        }
        return analysis
    }

    private static func noticing(_ text: String, rich: Bool, links: Bool) -> ClipAnalysis {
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
        if ClipTransform.looksLikeLineArt(text) {
            return ClipAnalysis(hint: "Line art or aligned text", offered: [.verbatim, .unwrap, .typography],
                                suggested: [.verbatim], looksLikeCode: true)
        }
        if isHardWrapped(lines) {
            let marked = markdown(text)
            return ClipAnalysis(hint: marked ? "Hard-wrapped Markdown" : "Hard-wrapped text",
                                offered: [.unwrap] + (marked ? [.markdown] : []) + [.plain] + (marked ? [.slack] : []) + [.typography],
                                suggested: [.unwrap], looksLikeCode: code)
        }
        if text.firstMatch(of: /\[\[[^\]]+\]\]|(?m)^>\s*\[!\w+\]/) != nil || text.firstMatch(of: ClipTransform.appTags) != nil {
            return ClipAnalysis(hint: "Obsidian links and tags", offered: [.notion, .slack, .plain],
                                suggested: [.notion], looksLikeCode: code)
        }
        if markdown(text) {
            return ClipAnalysis(hint: "Markdown", offered: [.markdown, .slack, .plain, .typography], suggested: [], looksLikeCode: code)
        }
        if text.firstMatch(of: /--|->|\.\.\.|"|'/) != nil {
            return ClipAnalysis(hint: "Straight quotes and dashes", offered: [.typography], suggested: [.typography],
                                looksLikeCode: code)
        }
        return ClipAnalysis(hint: nil, offered: [], suggested: [], looksLikeCode: code)
    }

    /// Bold, a link, a heading or code: Markdown worth formatting for Slack.
    static func markdown(_ text: String) -> Bool {
        text.firstMatch(of: /\*\*|\[[^\]]+\]\(|(?m)^#{1,6} |`/) != nil
    }

    /// Two prose lines in a row, neither a list item, heading or fence:
    /// one paragraph broken across lines. Or a list item followed by a
    /// prose line indented further: an item wrapped by a terminal.
    static func isHardWrapped(_ lines: [String]) -> Bool {
        var previousProse = false
        var itemIndent: Int?
        for line in lines {
            let trimmed = line.trimmingWhitespace()
            let indent = line.prefix { $0 == " " || $0 == "\t" }.count
            let item = trimmed.prefixMatch(of: /([-*+] |\d+[.)] )/) != nil
            let prose = !trimmed.isEmpty && trimmed.prefixMatch(of: /([-*+] |\d+[.)] |#|>|\||```)/) == nil
            if prose, previousProse { return true }
            if prose, let itemIndent, indent > itemIndent { return true }
            previousProse = prose
            itemIndent = item ? indent : nil
        }
        return false
    }
}

/// The Unindent chip's modes, stepped by clicks while it's on (questions 49
/// and 54): the indent every line shares; the indent lines 2 onward share,
/// for a copy started mid-line; or every line to the margin, nested lists
/// flattened. The first two keep a list's nesting.
public enum UnindentMode: String, CaseIterable, Sendable {
    case common, ignoringFirstLine, flush

    /// The chip's label.
    public var title: String {
        switch self {
        case .common: "Unindent"
        case .ignoringFirstLine: "Unindent ↳"
        case .flush: "Flush"
        }
    }

    public var next: UnindentMode {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }

    /// The indent taken out, and the ends tidied: blank lines before the
    /// first line and after the last, and each line's trailing spaces
    /// ("Tidy clips == happy clips", docs/design/clipboard.md).
    public func apply(to text: String) -> String {
        let lines = Self.tidied(ClipTransform.lines(text))
        switch self {
        case .flush:
            return lines.map { String($0.drop { $0 == " " || $0 == "\t" }) }.joined(separator: "\n")
        case .common, .ignoringFirstLine:
            let skip = self == .ignoringFirstLine ? 1 : 0
            let shared = Self.shared(Array(lines.dropFirst(skip)))
            return lines.enumerated().map { at, line in
                at < skip ? line : String(line.dropFirst(min(shared, Self.indent(line))))
            }.joined(separator: "\n")
        }
    }

    /// Each line's trailing spaces and tabs off, and the blank lines at
    /// either end dropped.
    static func tidied(_ lines: [String]) -> [String] {
        let trimmed = lines.map { String($0.reversed().drop { $0 == " " || $0 == "\t" }.reversed()) }
        guard let first = trimmed.firstIndex(where: { !$0.isEmpty }), let last = trimmed.lastIndex(where: { !$0.isEmpty }) else { return [] }
        return Array(trimmed[first...last])
    }

    /// Whether the ends need tidying: a blank line or whitespace before the
    /// first line or after the last, or trailing spaces on a line. A lone
    /// trailing newline isn't: Copy drops it quietly.
    public static func untidy(_ text: String) -> Bool {
        let lines = ClipTransform.lines(ClipTransform.droppingLoneNewline(text))
        return tidied(lines) != lines
    }

    /// Whether this mode would change `lines`.
    func removes(from lines: [String]) -> Bool {
        switch self {
        case .flush: lines.contains { Self.indent($0) > 0 && !$0.trimmingWhitespace().isEmpty }
        case .common: Self.shared(lines) > 0
        case .ignoringFirstLine: lines.count > 1 && Self.shared(Array(lines.dropFirst())) > 0
        }
    }

    /// The first line at the margin, and the rest sharing an indent: a copy
    /// started mid-line. Not when the first line is a list item or heading,
    /// whose indented lines after it are nesting.
    static func firstLineAtMargin(_ lines: [String]) -> Bool {
        guard let first = lines.first, Self.indent(first) == 0, lines.count > 1,
              first.prefixMatch(of: /([-*+] |\d+[.)] |#)/) == nil else { return false }
        return Self.shared(Array(lines.dropFirst())) > 0
    }

    private static func indent(_ line: String) -> Int { line.prefix { $0 == " " || $0 == "\t" }.count }

    /// The indent every non-blank line shares.
    private static func shared(_ lines: [String]) -> Int {
        lines.filter { !$0.trimmingWhitespace().isEmpty }.map(indent).min() ?? 0
    }
}
