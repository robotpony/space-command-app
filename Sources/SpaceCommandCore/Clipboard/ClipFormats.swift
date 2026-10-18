import Foundation

/// Rich text in, Markdown out, and Markdown out to HTML for Copy, which
/// writes plain, HTML and rich text at once so each app takes the format
/// it understands. Lossy on purpose: tables and nested lists suffer.
public enum ClipFormats {
    /// A run of rich text, as the app reads it from an attributed string.
    public struct Run: Equatable, Sendable {
        public var text: String
        public var bold = false
        public var italic = false
        public var link: String?

        public init(_ text: String, bold: Bool = false, italic: Bool = false, link: String? = nil) {
            self.text = text
            self.bold = bold
            self.italic = italic
            self.link = link
        }
    }

    /// Runs as Markdown: links as `[text](url)`, bold and italic marked,
    /// bullets (`•`) as `- ` items.
    public static func markdown(_ runs: [Run]) -> String {
        var out = ""
        for run in runs {
            // Marks go inside the run's spaces, which Markdown needs.
            let leading = String(run.text.prefix { $0 == " " })
            let trailing = String(run.text.reversed().prefix { $0 == " " })
            var core = String(run.text.dropFirst(leading.count).dropLast(trailing.count))
            guard !core.isEmpty, core.trimmingCharacters(in: .whitespacesAndNewlines).count == core.count else {
                out += run.text
                continue
            }
            if run.italic { core = "*\(core)*" }
            if run.bold { core = "**\(core)**" }
            if let link = run.link { core = "[\(core)](\(link))" }
            out += leading + core + trailing
        }
        let lines = ClipTransform.lines(out).map { line -> String in
            guard let match = line.prefixMatch(of: /\s*[•◦▪‣·]\s+/) else { return line }
            return "- " + line[match.range.upperBound...]
        }
        return ClipTransform.trimTrailing(lines.joined(separator: "\n"))
    }

    /// Markdown as simple HTML: paragraphs, line breaks, `- ` lists, a
    /// fenced block as `<pre>`, and links, bold, italic and code inline.
    public static func html(_ markdown: String) -> String {
        var blocks: [String] = []
        var paragraph: [String] = []
        var list: [String] = []
        var code: [String]?
        func flush() {
            if !paragraph.isEmpty { blocks.append("<p>" + paragraph.map(inline).joined(separator: "<br>") + "</p>") }
            if !list.isEmpty { blocks.append("<ul>" + list.map { "<li>\(inline($0))</li>" }.joined() + "</ul>") }
            paragraph = []
            list = []
        }
        for line in ClipTransform.lines(markdown) {
            let trimmed = line.trimmingWhitespace()
            if trimmed.hasPrefix("```") {
                if let open = code {
                    blocks.append("<pre style=\"font-family: Menlo, monospace\">" + open.map(escape).joined(separator: "\n") + "</pre>")
                    code = nil
                } else {
                    flush()
                    code = []
                }
                continue
            }
            if code != nil {
                code?.append(line)
            } else if trimmed.isEmpty {
                flush()
            } else if let match = trimmed.prefixMatch(of: #/[-*+] /#) {
                if !paragraph.isEmpty { flush() }
                list.append(String(trimmed[match.range.upperBound...]))
            } else if let match = trimmed.prefixMatch(of: #/(#{1,6}) /#) {
                flush()
                let level = match.output.1.count
                blocks.append("<h\(level)>\(inline(String(trimmed[match.range.upperBound...])))</h\(level)>")
            } else {
                if !list.isEmpty { flush() }
                paragraph.append(trimmed)
            }
        }
        if let open = code { blocks.append("<pre style=\"font-family: Menlo, monospace\">" + open.map(escape).joined(separator: "\n") + "</pre>") }
        flush()
        return blocks.joined(separator: "\n")
    }

    static func inline(_ text: String) -> String {
        // Links first, so their text still takes emphasis.
        var out = ""
        var rest = Substring(text)
        while let match = rest.firstMatch(of: /\[([^\]]+)\]\(([^)\s]+)\)/) {
            out += spans(String(rest[..<match.range.lowerBound]))
            out += "<a href=\"\(escape(String(match.output.2)))\">\(spans(String(match.output.1)))</a>"
            rest = rest[match.range.upperBound...]
        }
        return out + spans(String(rest))
    }

    static func spans(_ text: String) -> String {
        InlineMarkdown.spans(text).map { span in
            var html = escape(span.text)
            if span.code { return "<code>\(html)</code>" }
            if span.italic { html = "<em>\(html)</em>" }
            if span.bold { html = "<strong>\(html)</strong>" }
            return html
        }.joined()
    }

    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
}
