import Foundation

/// What Copy puts on the clipboard from something that can be focused
/// (docs/design/tasks.md, Copy on everything that can be focused): an
/// item's text with its tags out, a group's title and open items as
/// Markdown bullets, a post's title and link, each after a `␣⌘ Copy`
/// line that files it under its scope on the Clipboard tab.
public enum CopyText {
    /// The text as a row shows it, without its tags: "Fix the sparkline
    /// caption" from "Fix the sparkline caption #todo #p1". Spaces left
    /// where tags were close up, as do brackets that held one.
    public static func untagged(_ text: String) -> String {
        var units = Array(text.utf16)
        for tag in TagExtractor.tags(in: text).reversed() where tag.range.upperBound <= units.count {
            units.removeSubrange(tag.range)
        }
        var out = String(decoding: units, as: UTF16.self)
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        for (from, to) in [("( ", "("), (" )", ")"), ("[ ", "["), (" ]", "]"), ("()", ""), ("[]", "")] {
            out = out.replacingOccurrences(of: from, with: to)
        }
        return out.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// A group's title, then its open items as bullets, tags out.
    public static func group(title: String, items: [String]) -> String {
        let bullets = items.map { "- " + untagged($0) }
        return ([untagged(title)] + (bullets.isEmpty ? [] : [""] + bullets)).joined(separator: "\n")
    }

    /// A post's title, then its link: the live address, or its path.
    public static func post(title: String, link: String) -> String {
        "\(title)\n\(link)"
    }

    /// The copy, after its filing line: `␣⌘ Copy · in <scope>`, or
    /// `␣⌘ Copy` with no scope.
    public static func filed(_ body: String, in scope: String?) -> String {
        let marker = CopyMarker.prefix + " " + CopyMarker.copy + (scope.map { " · in \($0)" } ?? "")
        return marker + "\n" + body
    }
}
