import Foundation

/// The Markdown chip's named styles (docs/design/clipboard.md, Markdown
/// forms): each sets how headings, bullets, emphasis and links are written.
/// A click on the chip while it's on steps to the next; the one in use is
/// remembered for the next copy.
public enum MarkdownStyle: String, CaseIterable, Sendable {
    /// `## Heading`, `-` bullets, `*` emphasis (`**` strong), inline links.
    case standard
    /// A `**Heading**` line; otherwise as standard.
    case boldHeadings
    /// `*` bullets; otherwise as standard.
    case stars
    /// Plain heading lines, `_` emphasis (`__` strong), links as "text (url)".
    case plainLinks

    /// The chip's label.
    public var title: String {
        switch self {
        case .standard: "Markdown"
        case .boldHeadings: "Markdown · Bold headings"
        case .stars: "Markdown · Stars"
        case .plainLinks: "Markdown · Plain links"
        }
    }

    public var next: MarkdownStyle {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }

    /// `text` rewritten in this style, outside fenced and inline code. A
    /// short line that is wholly bold, standing alone, is read as a heading
    /// (a label used as one), one level below the copy's highest `#`
    /// heading, or `##` when it has none (question 50).
    public func apply(to text: String) -> String {
        let lines = ClipTransform.lines(text)
        var fence = false
        var inFence: [Bool] = []
        for line in lines {
            let trimmed = line.trimmingWhitespace()
            let marker = trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~")
            if marker { fence.toggle() }
            inFence.append(fence || marker)
        }
        let highest = lines.indices.filter { !inFence[$0] }
            .compactMap { lines[$0].wholeMatch(of: /(#{1,6})\s+.+/)?.output.1.count }.min()
        let level = min((highest ?? 1) + 1, 6)
        return lines.indices.map { at -> String in
            if inFence[at] { return lines[at] }
            if let label = Self.boldLabel(lines, at: at, fenced: inFence) {
                return rewrite(String(repeating: "#", count: level) + " " + label)
            }
            return rewrite(lines[at])
        }.joined(separator: "\n")
    }

    /// The text of a line that is all bold, short, with no end punctuation,
    /// between blank lines (or at the top or bottom).
    static func boldLabel(_ lines: [String], at: Int, fenced: [Bool]) -> String? {
        let line = lines[at].trimmingWhitespace()
        guard let match = line.wholeMatch(of: /\*\*([^*]+)\*\*|__([^_]+)__/) else { return nil }
        let label = String(match.output.1 ?? match.output.2 ?? "").trimmingWhitespace()
        guard !label.isEmpty, label.count <= 60, let last = label.last, !".,;:!?".contains(last) else { return nil }
        func blank(_ index: Int) -> Bool {
            !lines.indices.contains(index) || !fenced[index] && lines[index].trimmingWhitespace().isEmpty
        }
        return blank(at - 1) && blank(at + 1) ? label : nil
    }

    private func rewrite(_ line: String) -> String {
        // Headings: the whole line.
        if let match = line.wholeMatch(of: /(#{1,6})\s+(.+?)\s*/) {
            let heading = inline(String(match.output.2))
            switch self {
            case .standard, .stars: return "\(match.output.1) \(heading)"
            case .boldHeadings: return "**\(heading)**"
            case .plainLinks: return heading
            }
        }
        // Bullets keep their indent and change their mark.
        if let match = line.prefixMatch(of: /(\s*)[-*+](\s+)/) {
            let mark = self == .stars ? "*" : "-"
            return String(match.output.1) + mark + String(match.output.2) + inline(String(line[match.range.upperBound...]))
        }
        return inline(line)
    }

    /// Emphasis and links, leaving inline code as written.
    private func inline(_ text: String) -> String {
        text.split(separator: "`", omittingEmptySubsequences: false).enumerated().map { index, part in
            index % 2 == 1 ? String(part) : spans(String(part))
        }.joined(separator: "`")
    }

    private func spans(_ text: String) -> String {
        var result = text
        // Markers stand in for strong, so the single pass leaves it alone.
        let open = "\u{1}", close = "\u{2}"
        result.replace(/\*\*(.+?)\*\*|__(.+?)__/) { open + ($0.output.1 ?? $0.output.2 ?? "") + close }
        result.replace(/(^|[^\w*\\])\*(?!\s)([^*\u{1}\u{2}]+?)\*(?![\w*])|(^|\W)_(?!\s)([^_\u{1}\u{2}]+?)_(?!\w)/) {
            let lead = $0.output.1 ?? $0.output.3 ?? ""
            let body = $0.output.2 ?? $0.output.4 ?? ""
            return lead + (self == .plainLinks ? "_\(body)_" : "*\(body)*")
        }
        let strong = self == .plainLinks ? "__" : "**"
        result = result.replacingOccurrences(of: open, with: strong).replacingOccurrences(of: close, with: strong)
        if self == .plainLinks {
            result.replace(/\[([^\]]+)\]\(([^)\s]+)\)/) { match in
                let label = String(match.output.1), url = String(match.output.2)
                return label == url ? url : "\(label) (\(url))"
            }
        }
        return result
    }
}
