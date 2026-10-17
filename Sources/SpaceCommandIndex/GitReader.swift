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
                     branch: branch, remote: originURL(config: config))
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
}
