import CoreServices
import Foundation

// Spike: FSEvents on granted roots, inside the sandbox. File-level events, the last
// event ID persisted per root, and replay from it on the next launch.
//
//   FSEventsSpike [seconds] [--show <path prefix>] [--touch <file>] [--reset]
//
// Watches every root granted in spikes/folder-access for `seconds` (default 3),
// replaying from each root's saved ID, then saves the IDs and quits. Events under
// `--show` are printed; the rest are only counted. `--reset` forgets the saved IDs.

struct Root: Codable {
    var path: String
    var bookmark: Data
    var via: String
}

/// Where a root's stream left off, and the volume it was on (IDs are per device).
struct Mark: Codable {
    var eventID: UInt64
    var volume: String
}

setlinebuf(stdout)
let defaults = UserDefaults.standard
let args = CommandLine.arguments
let seconds = args.dropFirst().compactMap(Double.init).first ?? 3
let show = args.firstIndex(of: "--show").map { args[$0 + 1] }
if args.contains("--reset") { defaults.removeObject(forKey: "marks") }

var marks: [String: Mark] = (defaults.data(forKey: "marks")).flatMap { try? JSONDecoder().decode([String: Mark].self, from: $0) } ?? [:]
let roots: [Root] = (defaults.data(forKey: "roots")).flatMap { try? JSONDecoder().decode([Root].self, from: $0) } ?? []

func volumeUUID(_ path: String) -> String {
    var st = stat()
    guard stat(path, &st) == 0, let uuid = FSEventsCopyUUIDForDevice(st.st_dev) else { return "?" }
    return CFUUIDCreateString(nil, uuid) as String
}

func describe(_ flags: FSEventStreamEventFlags) -> String {
    let names: [(Int, String)] = [
        (kFSEventStreamEventFlagMustScanSubDirs, "MustScanSubDirs"), (kFSEventStreamEventFlagUserDropped, "UserDropped"),
        (kFSEventStreamEventFlagKernelDropped, "KernelDropped"), (kFSEventStreamEventFlagEventIdsWrapped, "IdsWrapped"),
        (kFSEventStreamEventFlagHistoryDone, "HistoryDone"), (kFSEventStreamEventFlagRootChanged, "RootChanged"),
        (kFSEventStreamEventFlagMount, "Mount"), (kFSEventStreamEventFlagUnmount, "Unmount"),
        (kFSEventStreamEventFlagItemCreated, "Created"), (kFSEventStreamEventFlagItemRemoved, "Removed"),
        (kFSEventStreamEventFlagItemRenamed, "Renamed"), (kFSEventStreamEventFlagItemModified, "Modified"),
        (kFSEventStreamEventFlagItemInodeMetaMod, "InodeMeta"), (kFSEventStreamEventFlagItemXattrMod, "Xattr"),
        (kFSEventStreamEventFlagItemCloned, "Cloned"), (kFSEventStreamEventFlagOwnEvent, "Own"),
        (kFSEventStreamEventFlagItemIsFile, "file"), (kFSEventStreamEventFlagItemIsDir, "dir"),
        (kFSEventStreamEventFlagItemIsSymlink, "symlink"),
    ]
    return names.filter { flags & UInt32($0.0) != 0 }.map(\.1).joined(separator: ",")
}

/// One stream per root. Callbacks arrive on its own serial queue, so its state needs no lock.
final class Watcher: @unchecked Sendable {
    let root: String
    let started = Date()
    var lastID: UInt64
    var total = 0
    var replayed: Int?
    var unusual: [String] = []
    var stream: FSEventStreamRef?
    let queue: DispatchQueue

    init(root: String, lastID: UInt64) {
        self.root = root
        self.lastID = lastID
        queue = DispatchQueue(label: "fsevents \(root)")
    }

    func start(since: UInt64) {
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, count, paths, flags, ids in
            let watcher = Unmanaged<Watcher>.fromOpaque(info!).takeUnretainedValue()
            let list = unsafeBitCast(paths, to: NSArray.self) as? [String] ?? []
            for i in 0..<count { watcher.handle(path: list[i], flags: flags[i], id: ids[i]) }
        }
        let options = kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagWatchRoot | kFSEventStreamCreateFlagMarkSelf
        stream = FSEventStreamCreate(nil, callback, &context, [root] as CFArray, since, 0.3, FSEventStreamCreateFlags(options))
        FSEventStreamSetDispatchQueue(stream!, queue)
        print("\(root): \(FSEventStreamStart(stream!) ? "watching" : "FAILED to start"), since \(since == UInt64(kFSEventStreamEventIdSinceNow) ? "now" : String(since))")
    }

    func handle(path: String, flags: FSEventStreamEventFlags, id: UInt64) {
        if flags & UInt32(kFSEventStreamEventFlagHistoryDone) != 0 {
            replayed = total
            print("\(root): history done after \(total) replayed events, \(String(format: "%.0f", Date().timeIntervalSince(started) * 1000)) ms")
            return
        }
        total += 1
        lastID = max(lastID, id)
        let kind = describe(flags)
        if ["MustScanSubDirs", "Dropped", "IdsWrapped", "RootChanged", "Mount", "Unmount"].contains(where: kind.contains) {
            unusual.append("\(kind) \(path)")
        }
        if let show, path.hasPrefix(show) {
            print("  \(id) \(kind) \(path.dropFirst(show.count))")
        }
    }

    func stop() {
        guard let stream else { return }
        FSEventStreamFlushSync(stream)
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        queue.sync {}
    }
}

var watchers: [Watcher] = []
var scoped: [URL] = []
for root in roots {
    var stale = false
    guard let url = try? URL(resolvingBookmarkData: root.bookmark, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &stale),
          url.startAccessingSecurityScopedResource() else {
        print("\(root.path): bookmark FAILED")
        continue
    }
    scoped.append(url)
    let volume = volumeUUID(url.path)
    let mark = marks[url.path]
    // A saved ID only means something on the same volume; otherwise start fresh (a full walk in the app).
    let since = mark.flatMap { $0.volume == volume ? $0.eventID : nil }
    if mark != nil, since == nil { print("\(url.path): volume changed, full walk needed") }
    let watcher = Watcher(root: url.path, lastID: since ?? FSEventsGetCurrentEventId())
    watcher.start(since: since ?? UInt64(kFSEventStreamEventIdSinceNow))
    watchers.append(watcher)
}

// `--touch <file>`: write a file from inside the app, to see whether its event is marked as our own.
if let touch = args.firstIndex(of: "--touch").map({ args[$0 + 1] }) {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
        do {
            try Data("own write\n".utf8).write(to: URL(filePath: touch))
            // Sandboxed writes are always quarantined; see whether the app may clear its own mark.
            let cleared = removexattr(touch, "com.apple.quarantine", 0) == 0
            print("wrote \(touch), quarantine cleared: \(cleared ? "yes" : "no, errno \(errno)")")
        }
        catch { print("write FAILED \(error.localizedDescription)") }
    }
}

DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
    for watcher in watchers {
        watcher.stop()
        marks[watcher.root] = Mark(eventID: watcher.lastID, volume: volumeUUID(watcher.root))
        let replay = watcher.replayed.map { "\($0) replayed, " } ?? ""
        print("\(watcher.root): \(replay)\(watcher.total) events in all, saved ID \(watcher.lastID)")
        for line in watcher.unusual.prefix(5) { print("  unusual: \(line)") }
    }
    defaults.set(try? JSONEncoder().encode(marks), forKey: "marks")
    for url in scoped { url.stopAccessingSecurityScopedResource() }
    exit(0)
}
dispatchMain()
