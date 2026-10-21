import Darwin
import Foundation
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// The index's background costs (PLAN.md › Phase 17 › Performance): the
/// first scan of about 200 repos within a budget, idle CPU near zero once
/// it's done (FSEvents only, no polling), and one changed file rescanning
/// only that file.
///
/// They run in Release, where the budgets hold: `swift test -c release
/// --filter PerformanceTests`. `SC_PERF=1 swift test --filter
/// PerformanceTests` runs them in Debug too, printing the times without
/// holding Debug to the budgets; `tools/bench.sh` runs both.
@Suite(.serialized, .enabled(if: Bench.enabled)) struct PerformanceTests {
    @Test func firstScanOf200Repos() async throws {
        let tree = try Bench.world()
        let index = IndexService(store: try Store(), watching: false)
        let clock = ContinuousClock()
        let took = try await clock.measure { _ = try await index.addRoot(tree.url) }
        let snapshot = try await index.snapshot()
        Bench.report("first scan", took, "\(snapshot.projects.count) projects, \(snapshot.items.count) items")
        #expect(snapshot.projects.count >= Bench.copies * 5)
        if Bench.release { #expect(took < Bench.scanBudget, "first scan took \(took), budget \(Bench.scanBudget)") }
    }

    @Test func idleOnceScanned() async throws {
        let tree = try Bench.world()
        let index = IndexService(store: try Store(), latency: 0.05)
        _ = try await index.addRoot(tree.url)
        let changes = Changes(index)
        try await changes.settle()
        let before = Bench.cpu()
        let seen = changes.count
        try await Task.sleep(for: Bench.idleSpan)
        let used = Bench.cpu() - before
        Bench.report("idle CPU over \(Bench.idleSpan)", used, "\(changes.count - seen) changes")
        #expect(changes.count == seen, "the index changed while nothing on disk did")
        if Bench.release { #expect(used < Bench.idleBudget, "idle used \(used) of CPU, budget \(Bench.idleBudget)") }
        await index.stop()
        changes.stop()
    }

    @Test func oneChangedFileRescansOnlyItself() async throws {
        let tree = try Bench.world()
        let index = IndexService(store: try Store(), latency: 0.05)
        let root = try await index.addRoot(tree.url)
        let changes = Changes(index)
        try await changes.settle()
        let path = "copy-17/starter-timer/PLAN.md"
        let before = try index.store.files(in: root)
        let seen = changes.count
        let clock = ContinuousClock()
        let start = clock.now
        try tree.write(path, (try String(contentsOfFile: tree.absolute(path), encoding: .utf8)) + "- [ ] One more #todo\n")
        #expect(try await eventually { changes.count > seen })
        let took = clock.now - start
        let after = try index.store.files(in: root)
        let differ = Set(after.keys).union(before.keys).filter { after[$0]?.hash != before[$0]?.hash || after[$0]?.mtime != before[$0]?.mtime }
        Bench.report("one file to index", took, "\(differ.count) file record changed")
        #expect(differ == [path])
        await index.stop()
        changes.stop()
    }

    /// The watcher's batch for one write, applied as the index applies it:
    /// one file read, no walk.
    @Test func oneChangedFileIsOneFileForTheScanner() async throws {
        let tree = try Bench.world()
        var harness = try Harness(tree)
        try harness.walk()
        harness.reload()
        let watcher = RootWatcher(path: tree.path, since: nil, latency: 0.05)
        #expect(watcher.start())
        try await Task.sleep(for: .milliseconds(300))
        let path = "copy-3/kitchen-notes/TODO.md"
        try tree.write(path, "- Try the rye #todo\n")
        let target = tree.absolute(path)
        var merged = RootWatcher.Batch()
        for await batch in watcher.batches {
            merged.paths.formUnion(batch.paths)
            merged.needsFullScan = merged.needsFullScan || batch.needsFullScan
            if merged.paths.contains(target) { break }
        }
        watcher.stop()
        #expect(!merged.needsFullScan)
        let clock = ContinuousClock()
        var report = ScanReport()
        let took = try clock.measure { report = try harness.scanner.apply(merged.paths, root: harness.root) }
        Bench.report("apply one file", took, "\(merged.paths.count) paths in the batch, \(report.changedFiles) read")
        #expect(report.needsFullWalk == nil)
        #expect(report.changedFiles == 1)
    }
}

/// Counts the index's change notices.
private final class Changes: @unchecked Sendable {
    private let lock = NSLock()
    private var _count = 0
    private var last = ContinuousClock.now
    private var task: Task<Void, Never>?

    init(_ index: IndexService) {
        task = Task { [weak self] in
            for await _ in index.changes {
                guard let self else { return }
                lock.withLock {
                    _count += 1
                    last = .now
                }
            }
        }
    }

    var count: Int { lock.withLock { _count } }

    /// Waits until a second passes with no change: the scan's own notices,
    /// and any late FSEvents for the files the test wrote, are done.
    func settle() async throws {
        while ContinuousClock.now - lock.withLock({ last }) < .seconds(1) {
            try await Task.sleep(for: .milliseconds(100))
        }
    }

    func stop() { task?.cancel() }
}

enum Bench {
    #if DEBUG
    static let release = false
    #else
    static let release = true
    #endif
    static let enabled = release || ProcessInfo.processInfo.environment["SC_PERF"] != nil

    /// The demo world's five projects, this many times over.
    static let copies = 40
    /// Set from the first runs on an M-series Mac (2026-10-21), with room
    /// for a slower machine: in Release the scan took 0.90–0.95 s (Debug
    /// 1.6 s), and 3 s of idle used 0.2–0.4 ms of CPU.
    static let scanBudget: Duration = .seconds(3)
    static let idleSpan: Duration = .seconds(3)
    static let idleBudget: Duration = .milliseconds(30)

    static func report(_ what: String, _ took: Duration, _ detail: String) {
        print("[bench] \(release ? "release" : "debug"): \(what): \(took.formatted(.units(allowed: [.seconds, .milliseconds], fractionalPart: .show(length: 1)))) (\(detail))")
    }

    /// The process's user and system CPU time so far.
    static func cpu() -> Duration {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        func seconds(_ t: timeval) -> Duration { .seconds(t.tv_sec) + .microseconds(Int64(t.tv_usec)) }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
    }

    /// `marketing/demo-world/world`, as `tools/demo-world.sh` lays it out
    /// (templates renamed, `@DAY-N@` dates filled), `copies` times over,
    /// each project with a `.git`, plus the code and `node_modules` a real
    /// repo has for the walk to pass over.
    static func world() throws -> TempTree {
        let tree = try TempTree()
        let source = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "marketing/demo-world/world")
        let files = try templates(in: source)
        let projects = try FileManager.default.contentsOfDirectory(atPath: source.path)
            .filter { !$0.hasPrefix(".") }
        let day = /@DAY-(\d+)@/
        for copy in 0..<copies {
            for (path, text) in files {
                let filled = text.replacing(day) { match in
                    Date.now.addingTimeInterval(-Double(match.output.1)! * 86_400).formatted(.iso8601.year().month().day())
                }
                try tree.write("copy-\(copy)/" + path, filled)
            }
            for project in projects {
                let folder = "copy-\(copy)/\(project)"
                try tree.gitRepo(folder, committed: Date.now.addingTimeInterval(-Double(copy) * 86_400))
                for n in 0..<20 { try tree.write("\(folder)/Sources/File\(n).swift", "// TODO: not a task\nlet x = \(n)\n") }
                if project == "starter-timer" {
                    for n in 0..<50 { try tree.write("\(folder)/node_modules/pkg\(n)/README.md", "- Not ours #todo\n") }
                }
            }
        }
        return tree
    }

    private static func templates(in source: URL) throws -> [(String, String)] {
        let walker = FileManager.default.enumerator(at: source, includingPropertiesForKeys: [.isRegularFileKey])
        var found: [(String, String)] = []
        while let url = walker?.nextObject() as? URL {
            guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { continue }
            var relative = String(url.path.dropFirst(source.path.count + 1))
            if relative.hasSuffix(".tmpl") { relative.removeLast(5) }
            found.append((relative, try String(contentsOf: url, encoding: .utf8)))
        }
        return found
    }
}
