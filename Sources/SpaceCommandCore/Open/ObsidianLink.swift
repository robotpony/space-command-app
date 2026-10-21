import Foundation

/// The two URLs shared with the Obsidian plugin (docs/design/obsidian-command.md,
/// The two URLs, as built in the plugin): `spacecommand://reveal`, which the
/// plugin sends, and `obsidian://space-command`, which opens a note at a line
/// when the plugin is installed. Both carry `path`, `line` (1-based), `text`
/// (the line's normalised text, as an anchor's) and `heading` (its section
/// label), each encoded as JavaScript's `encodeURIComponent` does.
public enum ObsidianLink {
    /// The plugin's ids: `warped-todo` until its Phase 7 rename, then
    /// `space-command` ("␣⌘ Space Command for Obsidian").
    public static let pluginIDs = ["warped-todo", "space-command"]

    /// Where the plugin is offered, for the hint and Settings › Advanced.
    public static let pluginPage = URL(string: "https://space-command.ca/help/obsidian/")!

    /// Whether a vault's plugin, by its id and `manifest.json` version, can
    /// take `obsidian://space-command`: any `space-command`, or
    /// `warped-todo` from 0.60.0, when it learned the URL (BUGS.md, 0.76.1).
    public static func pluginOpensLines(id: String, version: String) -> Bool {
        switch id {
        case "space-command": return true
        case "warped-todo": return compare(version, "0.60.0") != .orderedAscending
        default: return false
        }
    }

    /// Dotted versions compared part by part as numbers; a missing part is 0.
    static func compare(_ a: String, _ b: String) -> ComparisonResult {
        func parts(_ v: String) -> [Int] {
            v.split(separator: "-").first.map { $0.split(separator: ".").map { Int($0) ?? 0 } } ?? []
        }
        let (x, y) = (parts(a), parts(b))
        for i in 0..<max(x.count, y.count) {
            let (l, r) = (i < x.count ? x[i] : 0, i < y.count ? y[i] : 0)
            if l != r { return l < r ? .orderedAscending : .orderedDescending }
        }
        return .orderedSame
    }

    /// `spacecommand://reveal?path=&line=&text=&heading=`.
    public struct Reveal: Equatable, Sendable {
        public var path: String
        public var line: Int?
        public var text: String?
        public var heading: String?

        public init(path: String, line: Int? = nil, text: String? = nil, heading: String? = nil) {
            self.path = path
            self.line = line
            self.text = text
            self.heading = heading
        }
    }

    /// A reveal URL read back, or nil for anything else. A `+` stays a
    /// `+`: the plugin writes a space as `%20`.
    public static func reveal(_ url: URL) -> Reveal? {
        guard url.scheme?.lowercased() == "spacecommand", url.host()?.lowercased() == "reveal",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQueryItems else { return nil }
        func value(_ name: String) -> String? {
            items.first { $0.name == name }?.value?.removingPercentEncoding.flatMap { $0.isEmpty ? nil : $0 }
        }
        guard let path = value("path") else { return nil }
        return Reveal(path: path, line: value("line").flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil },
                      text: value("text"), heading: value("heading"))
    }

    /// `obsidian://space-command?vault=&path=&line=&text=&heading=`, the
    /// path absolute (Obsidian picks the vault from it); empty values left out.
    public static func open(vault: String, path: String, line: Int?, text: String?, heading: String?) -> URL {
        let pairs: [(String, String?)] = [("vault", vault), ("path", path), ("line", line.map(String.init)),
                                          ("text", text), ("heading", heading)]
        let query = pairs.compactMap { name, value in
            value.flatMap { $0.isEmpty ? nil : "\(name)=\(encode($0))" }
        }.joined(separator: "&")
        return URL(string: "obsidian://space-command?" + query)!
    }

    /// As `encodeURIComponent`: everything but `A–Z a–z 0–9 - _ . ! ~ * ' ( )`.
    static func encode(_ value: String) -> String {
        var allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        allowed.insert(charactersIn: "-_.!~*'()")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    /// One line a link may land on: its number (1-based), normalised text
    /// and section label.
    public struct Candidate: Equatable, Sendable {
        public var line: Int
        public var text: String
        public var heading: String?

        public init(line: Int, text: String, heading: String?) {
            self.line = line
            self.text = text
            self.heading = heading
        }
    }

    /// The landing rule, the same on both sides: the given line if its text
    /// matches; else the nearest line whose text matches, `heading` breaking
    /// ties, then the earlier line; with no match, the given line, kept
    /// within the file (`lineCount` lines). Nil with neither a line nor a match.
    public static func land(on candidates: [Candidate], line: Int?, text: String?, heading: String?,
                            lineCount: Int) -> Int? {
        let given = line.map { min(max($0, 1), max(lineCount, 1)) }
        guard let text, !text.isEmpty else { return given }
        let matches = candidates.filter { $0.text == text }
        if let given, matches.contains(where: { $0.line == given }) { return given }
        let best = matches.min { a, b in
            let (da, db) = (given.map { abs(a.line - $0) } ?? 0, given.map { abs(b.line - $0) } ?? 0)
            if da != db { return da < db }
            let (ha, hb) = (heading != nil && a.heading == heading, heading != nil && b.heading == heading)
            if ha != hb { return ha }
            return a.line < b.line
        }
        return best?.line ?? given
    }
}
