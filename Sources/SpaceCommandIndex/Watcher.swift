import CoreServices
import Foundation

/// One FSEvents stream on a root, with file-level events.
///
/// Flags are hints, not facts: they accumulate per path, renames arrive as
/// unpaired paths, and replay merges history (see docs/architecture.md, Spike
/// findings). So a batch is just the set of paths to stat-check, plus
/// whether history was lost and the root needs a full walk.
public final class RootWatcher: @unchecked Sendable {
    public struct Batch: Sendable {
        /// Absolute paths, real (symlinks resolved, `/private/var` not `/var`).
        public var paths: Set<String> = []
        /// Paths whose only events came from this process (the Writer).
        public var ownPaths: Set<String> = []
        /// FSEvents lost history (`MustScanSubDirs`, dropped events, wrapped
        /// IDs) or the root itself moved: walk the whole root.
        public var needsFullScan = false
        /// Replay from the saved ID has caught up.
        public var historyDone = false
        public var lastEventID: FSEventStreamEventId = 0
    }

    public let path: String
    public let batches: AsyncStream<Batch>
    private let continuation: AsyncStream<Batch>.Continuation
    private let queue: DispatchQueue
    /// Taken under the lock, so `stop` from two threads tears it down once.
    private let lock = NSLock()
    private var stream: FSEventStreamRef?

    /// - Parameters:
    ///   - since: the saved event ID to replay from, or nil for now.
    public init(path: String, since: FSEventStreamEventId?, latency: TimeInterval = 0.3) {
        self.path = path
        (batches, continuation) = AsyncStream.makeStream(of: Batch.self)
        queue = DispatchQueue(label: "space-command.watcher")

        // The stream holds the watcher while it runs, so a callback never
        // finds it gone; `stop` releases the stream and with it that hold
        // (CR-14). A watcher dropped without `stop` stays until then.
        var context = FSEventStreamContext(version: 0, info: nil, retain: { info in
            guard let info else { return nil }
            _ = Unmanaged<RootWatcher>.fromOpaque(info).retain()
            return info
        }, release: { info in
            guard let info else { return }
            Unmanaged<RootWatcher>.fromOpaque(info).release()
        }, copyDescription: nil)
        context.info = Unmanaged.passUnretained(self).toOpaque()
        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes
                | kFSEventStreamCreateFlagMarkSelf | kFSEventStreamCreateFlagWatchRoot
                | kFSEventStreamCreateFlagNoDefer)
        stream = FSEventStreamCreate(nil, Self.callback, &context, [path] as CFArray,
                                     since ?? FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
                                     latency, flags)
    }

    deinit {
        stop()
    }

    /// The event ID now, for a watcher started after a full walk: anything
    /// that happens during the walk replays from it.
    public static var currentEventID: FSEventStreamEventId { FSEventsGetCurrentEventId() }

    /// FSEvents IDs are per device; a saved ID is only good on the same volume.
    public static func deviceUUID(forPath path: String) -> String? {
        var info = stat()
        guard stat(path, &info) == 0, let uuid = FSEventsCopyUUIDForDevice(info.st_dev) else { return nil }
        return CFUUIDCreateString(nil, uuid) as String
    }

    @discardableResult
    public func start() -> Bool {
        guard let stream = lock.withLock({ stream }) else { return false }
        FSEventStreamSetDispatchQueue(stream, queue)
        return FSEventStreamStart(stream)
    }

    /// Delivers anything pending, synchronously.
    public func flush() {
        guard let stream = lock.withLock({ stream }) else { return }
        FSEventStreamFlushSync(stream)
    }

    public func stop() {
        let taken: FSEventStreamRef? = lock.withLock {
            defer { stream = nil }
            return stream
        }
        guard let stream = taken else { return }
        FSEventStreamFlushSync(stream)
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        continuation.finish()
        // Last: releasing the stream releases its hold on this watcher.
        FSEventStreamRelease(stream)
    }

    private static let lostHistory = FSEventStreamEventFlags(
        kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagUserDropped
            | kFSEventStreamEventFlagKernelDropped | kFSEventStreamEventFlagEventIdsWrapped
            | kFSEventStreamEventFlagRootChanged)

    private static let callback: FSEventStreamCallback = { _, info, count, paths, flags, ids in
        guard let info else { return }
        let watcher = Unmanaged<RootWatcher>.fromOpaque(info).takeUnretainedValue()
        let paths = unsafeBitCast(paths, to: NSArray.self)
        var batch = Batch()
        var otherPaths: Set<String> = []
        for index in 0..<count {
            let flag = flags[index]
            batch.lastEventID = max(batch.lastEventID, ids[index])
            if flag & FSEventStreamEventFlags(kFSEventStreamEventFlagHistoryDone) != 0 {
                batch.historyDone = true
                continue
            }
            if flag & lostHistory != 0 { batch.needsFullScan = true }
            guard let path = paths[index] as? String else { continue }
            batch.paths.insert(path)
            if flag & FSEventStreamEventFlags(kFSEventStreamEventFlagOwnEvent) != 0 {
                batch.ownPaths.insert(path)
            } else {
                otherPaths.insert(path)
            }
        }
        batch.ownPaths.subtract(otherPaths)
        watcher.continuation.yield(batch)
    }
}
