import AppKit

/// Keeps one copy of Space Command running, so two never index or write the
/// same folders at once. It covers both builds: the direct and Store builds
/// have different bundle IDs but share your folders. A second launch asks the
/// running copy to bring its panel forward, and quits once it answers.
///
/// The ask and the answer are distributed notifications with nothing but a
/// name, which the sandboxed build can send and receive. Debug runs with
/// `--store` are test runs and sit out both ways, so they can run beside
/// the dogfooding copy.
@MainActor
enum SingleCopy {
    private static let bundleIDs = ["ca.space-command.SpaceCommand", "ca.space-command.SpaceCommand.store"]
    private static let showPanel = Notification.Name("ca.space-command.show-panel")
    private static let showing = Notification.Name("ca.space-command.showing-panel")
    /// How long a second launch waits for an answer. A running copy that
    /// doesn't answer is a test run, so this one goes ahead.
    private static let patience: TimeInterval = 1

    private static var isTestRun: Bool {
        #if DEBUG
        CommandLine.arguments.contains("--store")
        #else
        false
        #endif
    }

    private static var center: DistributedNotificationCenter { .default() }
    private static var asking: NSObjectProtocol?
    private static var answering: NSObjectProtocol?

    /// Held for the life of the copy that runs: an exclusive `flock` on a
    /// file in Application Support, so two launches at the same moment, or
    /// a second launch while the first is stalled, can't both start. The
    /// Store build's container has its own, so across builds the ask below
    /// still decides.
    private static var lock: Int32 = -1

    private static func takeLock() -> Bool {
        let folder = URL.applicationSupportDirectory.appending(path: "Space Command")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let fd = open(folder.appending(path: "running.lock").path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard fd >= 0 else { return true }  // Can't lock: fall back to asking.
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            close(fd)
            return false
        }
        lock = fd
        return true
    }

    /// Runs `proceed` when this copy should start. With no other copy
    /// running that's right away; otherwise it asks first, and quits if a
    /// running copy answers. A copy of this build holding the lock means
    /// this one quits even unanswered: that copy is running, only slow.
    static func claim(then proceed: @escaping @MainActor () -> Void) {
        guard !isTestRun else { return proceed() }
        let locked = takeLock()
        let me = ProcessInfo.processInfo.processIdentifier
        let others = bundleIDs.flatMap(NSRunningApplication.runningApplications(withBundleIdentifier:))
            .filter { $0.processIdentifier != me }
        guard !others.isEmpty || !locked else { return proceed() }
        asking = center.addObserver(forName: showing, object: nil, queue: .main) { _ in
            // The running copy has its panel up: this one never started anything.
            exit(0)
        }
        center.postNotificationName(showPanel, object: nil, userInfo: nil, deliverImmediately: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + patience) {
            if let asking { center.removeObserver(asking) }
            asking = nil
            if !locked { exit(0) }
            proceed()
        }
    }

    /// Answers a second launch by bringing the panel forward.
    static func answer(with show: @escaping @MainActor () -> Void) {
        guard !isTestRun else { return }
        answering = center.addObserver(forName: showPanel, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                show()
                center.postNotificationName(showing, object: nil, userInfo: nil, deliverImmediately: true)
            }
        }
    }
}
