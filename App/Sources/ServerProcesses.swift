import Darwin
import Foundation

/// Preview's servers as process trees: `sh` execs the command, but `npx`,
/// `bundle exec` and the like start children that SIGTERM to the top one
/// doesn't reach. Stopping signals the whole tree, then SIGKILLs what's
/// left. Running servers are noted in a file, so ones a crash left behind
/// are stopped at the next launch.
enum ServerProcesses {
    /// `pid` and every process under it, children first.
    nonisolated static func tree(_ pid: pid_t) -> [pid_t] {
        var found: [pid_t] = []
        var buffer = [pid_t](repeating: 0, count: 256)
        let bytes = proc_listchildpids(pid, &buffer, Int32(buffer.count * MemoryLayout<pid_t>.size))
        let count = max(0, Int(bytes))
        for child in buffer.prefix(count) where child > 0 { found += tree(child) }
        return found + [pid]
    }

    /// SIGTERM to the tree, then SIGKILL to whatever's still there after
    /// `grace` seconds.
    nonisolated static func stop(_ pid: pid_t, grace: Double = 2) {
        let all = tree(pid)
        for process in all { kill(process, SIGTERM) }
        DispatchQueue.global().asyncAfter(deadline: .now() + grace) {
            for process in all where kill(process, 0) == 0 { kill(process, SIGKILL) }
        }
    }

    // MARK: Left by a crash

    struct Entry: Codable, Equatable {
        var pid: pid_t
        /// The process's start, so a pid reused by something else is left alone.
        var started: UInt64
    }

    private static var file: URL {
        URL.applicationSupportDirectory.appending(path: "Space Command/preview-servers.json")
    }

    nonisolated static func info(of pid: pid_t) -> proc_bsdinfo? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return info
    }

    nonisolated static func startTime(of pid: pid_t) -> UInt64? {
        info(of: pid).map { $0.pbi_start_tvsec * 1_000_000 + $0.pbi_start_tvusec }
    }

    @MainActor private static var running: [Entry] = []

    @MainActor static func started(_ pid: pid_t) {
        guard let started = startTime(of: pid) else { return }
        running.append(Entry(pid: pid, started: started))
        save()
    }

    @MainActor static func ended(_ pid: pid_t) {
        running.removeAll { $0.pid == pid }
        save()
    }

    @MainActor private static func save() {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(running).write(to: file)
    }

    /// At launch: stops the servers the last run noted and didn't stop,
    /// when each is still the same process (same pid, same start time) and
    /// orphaned (its app gone, so launchd is its parent). A server a running
    /// copy still owns, a test copy beside it say, is kept, and so is its note.
    @MainActor static func sweep() {
        guard let data = try? Data(contentsOf: file), let left = try? JSONDecoder().decode([Entry].self, from: data) else { return }
        for entry in left {
            guard let info = info(of: entry.pid),
                  info.pbi_start_tvsec * 1_000_000 + info.pbi_start_tvusec == entry.started else { continue }
            if info.pbi_ppid == 1 { stop(entry.pid) } else { running.append(entry) }
        }
        save()
    }
}
