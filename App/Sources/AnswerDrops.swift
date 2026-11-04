import Foundation
import SpaceCommandCore

/// Where answers wait for a session: `answers/` beside the index, or
/// `<store>.answers/` for a `--store` run (`AnswerDrop`). The plugin's hook
/// deletes a file once it has told the session.
@MainActor
enum AnswerDrops {
    static let directory: URL = {
        let store = Library.storeURL
        return CommandLine.arguments.contains("--store")
            ? store.deletingPathExtension().appendingPathExtension("answers")
            : store.deletingLastPathComponent().appending(path: "answers")
    }()

    /// Answers no session took within a week aren't waited on any more.
    static let kept: TimeInterval = 7 * 24 * 60 * 60

    static func write(_ drop: AnswerDrop) -> URL? {
        let url = directory.appending(path: UUID().uuidString + ".json")
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try drop.encoded().write(to: url, options: .atomic)
            return url
        } catch {
            NSLog("Send to Session: \(error)")
            return nil
        }
    }

    static func isWaiting(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    /// Run at launch.
    static func prune(now: Date = .now) {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        for file in files {
            let changed = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            if let changed, now.timeIntervalSince(changed) > kept { try? FileManager.default.removeItem(at: file) }
        }
    }
}
