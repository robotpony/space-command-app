import Foundation
import Synchronization

/// How far the walks have got, read from any thread while they run: the
/// welcome's first scan shows it (PLAN.md, Phase 15).
public final class ScanProgress: Sendable {
    public struct Counts: Sendable, Equatable {
        public var folders = 0
        public var files = 0
        /// Repos, vaults and Hugo sites seen. The projects themselves are
        /// worked out once a walk ends, so this is an early count.
        public var projects = 0

        public init() {}
    }

    private let counts = Mutex(Counts())

    /// The folder `start` is opening at launch, for the panel's wait.
    public struct Opening: Sendable, Equatable {
        public var name: String
        public var number: Int
        public var of: Int
    }

    private let open = Mutex<Opening?>(nil)

    public var currentOpening: Opening? { open.withLock { $0 } }

    func opening(_ folder: Opening?) {
        open.withLock { $0 = folder }
    }

    public init() {}

    public var current: Counts { counts.withLock { $0 } }

    public func reset() {
        counts.withLock { $0 = Counts() }
    }

    /// One folder read, with its entries' names.
    func read(folder names: [String], files: Int) {
        let project = names.contains(".git") || names.contains(".obsidian")
            || names.contains { $0.hasPrefix("hugo.") }
        counts.withLock {
            $0.folders += 1
            $0.files += files
            if project { $0.projects += 1 }
        }
    }
}
