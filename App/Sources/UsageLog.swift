#if DEBUG
import AppKit

/// Debug builds only, and removed before 1.0 (PLAN.md, Phase 20): counts
/// of what the user picks, to back up decisions like a menu's order. Every
/// menu item (the app's, the header's, each right-click menu) through
/// AppKit's one notification, and each row choice and chip through
/// `UsageLog.count`. Kept app-side in Application Support, beside the
/// index, never in a repo and never sent. `--usage` prints the counts and
/// quits. To take it out: delete this file and every `UsageLog.` call.
@MainActor
enum UsageLog {
    /// `usage.json` beside the index, so a `--store` run counts apart.
    static let url: URL = {
        let store = Library.storeURL
        return CommandLine.arguments.contains("--store")
            ? store.deletingPathExtension().appendingPathExtension("usage.json")
            : store.deletingLastPathComponent().appending(path: "usage.json")
    }()

    private static var counts: [String: Int] = {
        guard let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: Int].self, from: data)) ?? [:]
    }()

    private static var observer: NSObjectProtocol?

    /// Starts counting menu choices; at launch.
    static func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: NSMenu.didSendActionNotification, object: nil,
                                                          queue: .main) { note in
            guard let item = note.userInfo?["MenuItem"] as? NSMenuItem else { return }
            // A submenu's items carry its title: "Priority › #p1".
            let parent = item.menu?.title ?? ""
            let name = parent.isEmpty || parent == item.title ? item.title : "\(parent) › \(item.title)"
            MainActor.assumeIsolated { count("menu", name) }
        }
    }

    /// One pick: `kind` is "menu", "choice" or "chip", `name` its title.
    static func count(_ kind: String, _ name: String) {
        counts["\(kind): \(name)", default: 0] += 1
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(counts).write(to: url, options: .atomic)
    }

    /// `--usage`: every count, most picked first, then the file's path.
    static func print() {
        let lines = counts.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { "\($0.value)\t\($0.key)" }
        Swift.print(lines.isEmpty ? "Nothing counted yet." : lines.joined(separator: "\n"))
        Swift.print("(\(url.path))")
    }
}
#endif
