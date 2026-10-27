import Foundation

/// Reads what the index needs from a repo's `.git` folder directly, with no
/// `git` binary: the commits from `logs/HEAD`, the branch from `HEAD`, and
/// the origin remote from `config`.
enum GitReader {
    struct Facts: Equatable, Sendable {
        var lastCommit: Date?
        /// When each recent piece of work happened, oldest first, for the
        /// board's weekly bars.
        var commits: [Date] = []
        var branch: String?
        var remote: String?
        /// Reflog entries that are commits made in this clone (`commit:`,
        /// `commit (amend):`, ...), not pulls or checkouts.
        var localCommits = 0
        /// When the reflog starts: the repo's first work here, or
        /// `.distantPast` for a clone, whose history began elsewhere.
        var started: Date?
    }

    static func facts(project url: URL) -> Facts {
        guard let gitDir = gitDirectory(url) else { return Facts() }
        let head = (try? String(contentsOf: gitDir.appending(path: "HEAD"), encoding: .utf8)) ?? ""
        let branch = head.hasPrefix("ref: refs/heads/")
            ? head.dropFirst("ref: refs/heads/".count).trimmingCharacters(in: .whitespacesAndNewlines)
            : nil
        let common = commonDirectory(gitDir)
        let config = (try? String(contentsOf: common.appending(path: "config"), encoding: .utf8)) ?? ""
        let reflog = tail(of: gitDir.appending(path: "logs/HEAD"))
        return Facts(lastCommit: lastCommit(reflog: reflog), commits: commits(reflog: reflog),
                     branch: branch, remote: originURL(config: config), localCommits: localCommits(reflog: reflog),
                     started: started(reflog: Self.head(of: gitDir.appending(path: "logs/HEAD"))))
    }

    /// The reflog's first entry's time; `.distantPast` when it's a `clone:`.
    static func started(reflog: String) -> Date? {
        guard let first = reflog.split(whereSeparator: \.isNewline).first else { return nil }
        let parts = first.split(separator: "\t", maxSplits: 1)
        guard parts.count == 2 else { return nil }
        if parts[1].hasPrefix("clone:") { return .distantPast }
        let fields = parts[0].split(separator: " ")
        guard fields.count >= 2, let seconds = TimeInterval(fields[fields.count - 2]) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    /// The first 4 KB, which holds the first entry.
    static func head(of url: URL) -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        return String(decoding: (try? handle.read(upToCount: 4096)) ?? Data(), as: UTF8.self)
    }

    /// `.git` is a folder, or (worktrees, submodules) a file saying `gitdir: <path>`.
    static func gitDirectory(_ project: URL) -> URL? {
        let dotGit = project.appending(path: ".git")
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: dotGit.path, isDirectory: &isDirectory) else { return nil }
        if isDirectory.boolValue { return dotGit }
        guard let text = try? String(contentsOf: dotGit, encoding: .utf8),
              let line = text.split(whereSeparator: \.isNewline).first, line.hasPrefix("gitdir:") else { return nil }
        let path = line.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespaces)
        return path.hasPrefix("/") ? URL(filePath: path) : project.appending(path: path).standardizedFileURL
    }

    static func commonDirectory(_ gitDir: URL) -> URL {
        guard let text = try? String(contentsOf: gitDir.appending(path: "commondir"), encoding: .utf8) else { return gitDir }
        let path = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return path.hasPrefix("/") ? URL(filePath: path) : gitDir.appending(path: path).standardizedFileURL
    }

    /// The last 64 KB, which holds hundreds of reflog entries.
    static func tail(of url: URL) -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        try? handle.seek(toOffset: size > 65_536 ? size - 65_536 : 0)
        return String(decoding: (try? handle.readToEnd()) ?? Data(), as: UTF8.self)
    }

    /// The time of the last reflog entry that's work: commits, merges,
    /// pulls, rebases and the like. Switching branches isn't.
    ///
    /// An entry is `<old> <new> <name> <<email>> <unix time> <zone>\t<message>`.
    static func lastCommit(reflog: String) -> Date? {
        reflog.split(whereSeparator: \.isNewline).reversed().lazy.compactMap(workTime).first
    }

    /// Every work entry's time, oldest first.
    static func commits(reflog: String) -> [Date] {
        reflog.split(whereSeparator: \.isNewline).compactMap(workTime)
    }

    /// Entries whose message starts `commit`: work done in this clone.
    static func localCommits(reflog: String) -> Int {
        reflog.split(whereSeparator: \.isNewline).count { line in
            line.split(separator: "\t", maxSplits: 1).dropFirst().first?.hasPrefix("commit") == true
        }
    }

    private static func workTime(_ line: Substring) -> Date? {
        let parts = line.split(separator: "\t", maxSplits: 1)
        guard parts.count == 2, !parts[1].hasPrefix("checkout:") else { return nil }
        let fields = parts[0].split(separator: " ")
        guard fields.count >= 2, let seconds = TimeInterval(fields[fields.count - 2]) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    static func originURL(config: String) -> String? {
        var inOrigin = false
        for raw in config.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("[") {
                inOrigin = line == "[remote \"origin\"]"
                continue
            }
            guard inOrigin, let equals = line.firstIndex(of: "="),
                  line[..<equals].trimmingCharacters(in: .whitespaces) == "url" else { continue }
            return line[line.index(after: equals)...].trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    /// Who a remote belongs to, as host and owner: `github.com/robotpony`
    /// for `git@github.com:robotpony/fugu.git` or
    /// `https://github.com/robotpony/fugu`. Lowercased; nil for a local path.
    static func owner(remote: String) -> String? {
        var rest = remote.trimmingCharacters(in: .whitespaces)
        // A local path or file URL has no owner.
        if rest.hasPrefix("/") || rest.hasPrefix(".") || rest.hasPrefix("~") || rest.hasPrefix("file:") { return nil }
        if let scheme = rest.range(of: "://") {
            rest = String(rest[scheme.upperBound...])
        } else if let colon = rest.firstIndex(of: ":"), !rest[..<colon].contains("/") {
            // scp-like: user@host:owner/repo
            rest = rest[..<colon] + "/" + rest[rest.index(after: colon)...]
        }
        if let at = rest.firstIndex(of: "@"), rest[..<at].firstIndex(of: "/") == nil {
            rest = String(rest[rest.index(after: at)...])
        }
        let parts = rest.split(separator: "/").map(String.init)
        guard parts.count >= 2 else { return nil }
        let host = parts[0].split(separator: ":").first.map(String.init) ?? parts[0]
        return "\(host)/\(parts[1])".lowercased()
    }
}
