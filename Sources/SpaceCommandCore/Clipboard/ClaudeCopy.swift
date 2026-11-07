import Foundation

/// Copy for Claude's names (docs/design/clipboard.md › Copy for Claude,
/// questions 13–17): a file or image written to `/tmp/space-command/`
/// under a plain name a session can read and a person can retype, with no
/// spaces or the narrow no-break space macOS puts before "PM".
public enum ClaudeCopy {
    /// Where the copies go, outside the folders macOS protects.
    public static let folder = "/tmp/space-command"
    /// How long a copy is kept there.
    public static let keep: TimeInterval = 24 * 60 * 60

    /// "Screenshot 2026-11-07 at 2.25.10 PM.png" is
    /// "screenshot-2026-11-07-at-2.25.10-pm.png": lower case, and anything
    /// but letters, digits, dots, hyphens and underscores a hyphen, runs of
    /// them one. Nil when nothing's left of the name.
    public static func plain(_ name: String) -> String? {
        let ext = (name as NSString).pathExtension
        let stem = (name as NSString).deletingPathExtension
        func clean(_ text: String) -> String {
            let folded = text.folding(options: [.diacriticInsensitive], locale: nil).lowercased()
            var out = ""
            for scalar in folded.unicodeScalars {
                let keep = (scalar.isASCII && (CharacterSet.alphanumerics.contains(scalar) || "._-".unicodeScalars.contains(scalar)))
                if keep { out.unicodeScalars.append(scalar) } else if !out.hasSuffix("-") { out += "-" }
            }
            while out.contains("--") { out = out.replacingOccurrences(of: "--", with: "-") }
            return out.trimmingCharacters(in: CharacterSet(charactersIn: "-."))
        }
        let base = clean(stem), suffix = clean(ext)
        guard !base.isEmpty else { return nil }
        return suffix.isEmpty ? base : base + "." + suffix
    }

    /// An image copy's name: "screenshot-2026-11-07-1425.png", or "image-…".
    public static func imageName(screenshot: Bool, date: Date, ext: String, calendar: Calendar = .current) -> String {
        let p = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let stamp = String(format: "%04d-%02d-%02d-%02d%02d", p.year ?? 0, p.month ?? 0, p.day ?? 0, p.hour ?? 0, p.minute ?? 0)
        return "\(screenshot ? "screenshot" : "image")-\(stamp).\(ext)"
    }

    /// `name`, or `name-2`, `name-3`… when it's taken.
    public static func free(_ name: String, taken: Set<String>) -> String {
        guard taken.contains(name) else { return name }
        let ext = (name as NSString).pathExtension
        let stem = (name as NSString).deletingPathExtension
        var n = 2
        while true {
            let next = stem + "-\(n)" + (ext.isEmpty ? "" : "." + ext)
            if !taken.contains(next) { return next }
            n += 1
        }
    }
}
