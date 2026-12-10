import Darwin
import Foundation

/// Preview's servers as process trees: `sh` execs the command, but `npx`,
/// `bundle exec` and the like start children that SIGTERM to the top one
/// doesn't reach. Each server starts in a process group of its own (as
/// `Process` makes it, its pid the group's id), so stopping signals the group,
/// which still holds a child whose parent has already gone, and the tree
/// under the top process, for any that left the group; then SIGKILLs what's
/// left. Running servers are noted in a file, so ones a crash left behind are
/// stopped at the next launch.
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

    /// The processes in group `pgid`.
    nonisolated static func group(_ pgid: pid_t) -> [pid_t] {
        var buffer = [pid_t](repeating: 0, count: 256)
        let bytes = proc_listpgrppids(pgid, &buffer, Int32(buffer.count * MemoryLayout<pid_t>.size))
        return buffer.prefix(max(0, Int(bytes))).filter { $0 > 0 }
    }

    /// What a server started as `pid` (at `started`, when known) still holds:
    /// its tree, and its group when `pid` leads it. When `pid` has ended, its
    /// group's processes that started after it; when `pid` now names another
    /// process (a reused pid), nothing.
    nonisolated static func members(_ pid: pid_t, started: UInt64?) -> Set<pid_t> {
        var all: Set<pid_t>
        if let now = startTime(of: pid) {
            if let started, now != started { return [] }
            all = Set(tree(pid))
            if getpgid(pid) == pid { all.formUnion(group(pid)) }
        } else {
            guard let started else { return [] }
            all = Set(group(pid).filter { (startTime(of: $0) ?? 0) >= started })
        }
        all.remove(getpid())
        all.subtract(group(getpgrp()))
        return all
    }

    /// SIGTERM to the server, then SIGKILL to whatever's still there after
    /// `grace` seconds.
    nonisolated static func stop(_ pid: pid_t, started: UInt64? = nil, grace: Double = 2) {
        let all = members(pid, started: started)
        for process in all { kill(process, SIGTERM) }
        DispatchQueue.global().asyncAfter(deadline: .now() + grace) {
            for process in all.union(members(pid, started: started)) where kill(process, 0) == 0 { kill(process, SIGKILL) }
        }
    }

    /// When the server started as `pid` started, as noted.
    @MainActor static func started(of pid: pid_t) -> UInt64? {
        running.first { $0.pid == pid }?.started
    }

    /// At quit: SIGTERM to every running server, then waits until they've
    /// gone, SIGKILLing what's left after `grace`, so a slow one (`bundle
    /// exec`, node's children) doesn't keep its port once the app is gone.
    /// The servers are read now; the task finishes when they've stopped.
    @MainActor static func stopAll(grace: Double = 2) -> Task<Void, Never> {
        let entries = running
        return Task.detached {
            func all() -> Set<pid_t> { entries.reduce(into: []) { $0.formUnion(members($1.pid, started: $1.started)) } }
            var left = all()
            for process in left { kill(process, SIGTERM) }
            let deadline = Date.now.addingTimeInterval(grace)
            while Date.now < deadline {
                left = left.filter { kill($0, 0) == 0 }
                if left.isEmpty { return }
                try? await Task.sleep(for: .milliseconds(50))
            }
            for process in left.union(all()) where kill(process, 0) == 0 { kill(process, SIGKILL) }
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

    /// The server's top process has ended: anything it left in its group
    /// (node under npx, say) is stopped too, or it would keep the port.
    @MainActor static func ended(_ pid: pid_t) {
        if let entry = running.first(where: { $0.pid == pid }) { stop(pid, started: entry.started) }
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
    /// The top process may be gone with its children left in its group: then
    /// those that started after it and are orphaned are stopped too. A group
    /// whose id another process now leads isn't ours, and is left alone.
    @MainActor static func sweep() {
        guard let data = try? Data(contentsOf: file), let left = try? JSONDecoder().decode([Entry].self, from: data) else { return }
        for entry in left {
            if let info = info(of: entry.pid) {
                guard startTime(of: entry.pid) == entry.started else { continue }
                if info.pbi_ppid == 1 { stop(entry.pid, started: entry.started) } else { running.append(entry) }
                continue
            }
            if members(entry.pid, started: entry.started).contains(where: { info(of: $0)?.pbi_ppid == 1 }) {
                stop(entry.pid, started: entry.started)
            }
        }
        save()
    }
}
