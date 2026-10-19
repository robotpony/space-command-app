import Foundation

/// A copy that's one link, and Clean Link, which takes tracking parameters
/// out of it (docs/design/clipboard.md, Copied URLs).
public enum LinkCleaner {
    /// The parameters Clean Link takes out unless Settings › Clipboard says
    /// otherwise. A trailing `*` matches any name that starts with the rest.
    public static let defaults = ["utm_*", "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "yclid",
                                  "mc_cid", "mc_eid", "igshid", "ref_src", "_hsenc", "_hsmi"]

    /// The copy as a link, when it's exactly one: http, https or mailto,
    /// surrounding whitespace aside.
    public static func link(in text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace),
              let url = URL(string: trimmed), let scheme = url.scheme?.lowercased() else { return nil }
        switch scheme {
        case "http", "https": return url.host()?.isEmpty == false ? url : nil
        case "mailto": return trimmed.count > "mailto:".count ? url : nil
        default: return nil
        }
    }

    /// The link with every parameter in `parameters` taken out, the rest
    /// kept as written, in order; anything that isn't one link comes back
    /// as it was.
    public static func clean(_ text: String, removing parameters: [String] = defaults) -> String {
        guard link(in: text) != nil else { return text }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: trimmed), let items = components.percentEncodedQueryItems else { return text }
        let kept = items.filter { !matches($0.name, parameters) }
        guard kept.count < items.count else { return text }
        components.percentEncodedQueryItems = kept.isEmpty ? nil : kept
        return components.string ?? text
    }

    /// Whether Clean Link would change the copy.
    public static func cleans(_ text: String, removing parameters: [String] = defaults) -> Bool {
        clean(text, removing: parameters) != text
    }

    static func matches(_ name: String, _ parameters: [String]) -> Bool {
        let name = name.lowercased()
        return parameters.contains { pattern in
            let pattern = pattern.trimmingCharacters(in: .whitespaces).lowercased()
            guard !pattern.isEmpty else { return false }
            return pattern.hasSuffix("*") ? name.hasPrefix(pattern.dropLast()) : name == pattern
        }
    }
}
