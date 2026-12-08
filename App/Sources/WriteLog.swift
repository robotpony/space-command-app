import Foundation
import SpaceCommandIndex

/// The app's own writes, one JSON line each, kept app-side beside the index
/// and never in a folder: what `sc writes` in Space Command for Claude Code
/// prints at a session's start, so a session knows which uncommitted
/// changes are the user's (docs/design/claude.md › The user's edits,
/// question 70). A line: `{"at": "2026-10-30T17:42:05Z", "label":
/// "Complete", "files": [{"path": "/Users/…/PLAN.md", "lines": [12]}]}`,
/// lines one-based. A week is kept.
@MainActor
enum WriteLog {
    /// `writes.jsonl` beside the index, or `<store>.writes.jsonl` for a
    /// `--store` run, so a test run logs apart.
    static let url: URL = {
        let store = Library.storeURL
        return CommandLine.arguments.contains("--store")
            ? store.deletingPathExtension().appendingPathExtension("writes.jsonl")
            : store.deletingLastPathComponent().appending(path: "writes.jsonl")
    }()

    static let kept: TimeInterval = 7 * 24 * 60 * 60

    private struct Entry: Codable {
        struct File: Codable {
            var path: String
            var lines: [Int]
        }
        var at: Date
        var label: String
        var files: [File]
    }

    /// A write that landed, its files by where they are on disk.
    static func record(_ receipt: WriteReceipt, url: (RootID) -> URL?, at date: Date = .now) {
        let files = receipt.files.compactMap { written in
            url(written.file.root).map { Entry.File(path: $0.appending(path: written.file.path).path, lines: written.lines.map { $0 + 1 }) }
        }
        guard !files.isEmpty else { return }
        JSONLines.append(Entry(at: date, label: receipt.label, files: files), to: Self.url)
    }

    /// Drops what's older than a week; run at launch.
    static func prune(now: Date = .now) {
        JSONLines.prune(url, olderThan: kept, now: now)
    }
}
