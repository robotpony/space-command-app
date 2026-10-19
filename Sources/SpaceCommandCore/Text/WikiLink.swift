import Foundation

/// An Obsidian wiki link in a row's text: `[[note]]`, `[[note|alias]]`,
/// `[[note#heading]]`, or an embed, `![[note]]`, which is hidden. Writes
/// never touch it; only how the row reads changes.
public struct WikiLink {
    /// The note as written, folders included; nil for an embed, and empty
    /// for a link to a heading in the same note (`[[#heading]]`).
    var note: String?
    /// What the row shows: the alias, `note › heading`, or the note.
    var shown: String
    /// Just past the closing `]]`.
    var end: Int

    /// The link starting at `i` (at `[[`, or the `!` of an embed), if it
    /// closes on the same line with something inside.
    init?(in chars: [Character], at i: Int) {
        let embed = chars[i] == "!"
        let open = embed ? i + 1 : i
        guard open + 1 < chars.count, chars[open] == "[", chars[open + 1] == "[" else { return nil }
        var close = open + 2
        while close + 1 < chars.count, !(chars[close] == "]" && chars[close + 1] == "]") {
            guard chars[close] != "[", !chars[close].isNewline else { return nil }
            close += 1
        }
        guard close + 1 < chars.count, close > open + 2 else { return nil }
        let inside = String(chars[(open + 2)..<close])
        end = close + 2
        guard !embed else {
            note = nil
            shown = ""
            // Its space goes with it, so the words around it don't part twice.
            if end < chars.count, chars[end] == " ", i == 0 || chars[i - 1] == " " { end += 1 }
            return
        }
        let target = inside.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
        let alias = target.count > 1 ? target[1].trimmingCharacters(in: .whitespaces) : ""
        let parts = target[0].split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
        let name = parts[0].trimmingCharacters(in: .whitespaces)
        let heading = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : ""
        // Shown by its name, not its folders, as Obsidian does.
        let base = name.split(separator: "/").last.map(String.init) ?? name
        note = name
        shown = !alias.isEmpty ? alias
            : heading.isEmpty ? base
            : base.isEmpty ? heading : "\(base) › \(heading)"
    }

    /// The one file in `paths` (a root's, relative to it) that `note`
    /// names, matched as Obsidian does: by file name, without `.md`,
    /// ignoring case, or by its path from the root's end when it has
    /// folders. Nil when none matches or more than one does: never a guess.
    public static func resolve(_ note: String, among paths: [String]) -> String? {
        let wanted = note.lowercased().hasSuffix(".md") ? String(note.lowercased().dropLast(3)) : note.lowercased()
        guard !wanted.isEmpty else { return nil }
        let matches = paths.filter { path in
            let lower = path.lowercased()
            let ext = (lower as NSString).pathExtension
            guard ext == "md" || ext == "markdown" else { return false }
            let stem = (lower as NSString).deletingPathExtension
            return wanted.contains("/") ? stem == wanted || stem.hasSuffix("/" + wanted)
                                        : (stem as NSString).lastPathComponent == wanted
        }
        return matches.count == 1 ? matches[0] : nil
    }
}
