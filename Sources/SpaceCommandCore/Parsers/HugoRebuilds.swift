import Foundation

/// A running `hugo server`'s rebuilds, read line by line from its output,
/// for the Amber dot on ▶ (docs/design/posts.md, Preview's running server
/// as one control, and a drop, 112). `hugo` keeps serving the last good
/// build when an edit breaks it, saying so only in its output:
///
///     Change detected, rebuilding site (#1).
///     ERROR Rebuild failed: process: "…/layouts/index.html:1:1": parse of template failed …
///     Total in 3 ms
///
/// A round runs from "Change detected" to "Total in" ("Rebuilt in" in some
/// versions). Its `ERROR` lines come on stderr and "Total in" on stdout, so
/// they can be read out of order: a round that has ended is held until
/// `settle()`, called a moment later, so a late `ERROR` still counts.
public struct HugoRebuilds: Equatable, Sendable {
    /// The last settled round's `ERROR` lines, as written; nil when it built.
    public private(set) var broken: [String]?
    private var round: [String] = []
    private var ended = false

    public init() {}

    /// Reads one line. True when it ended a round, so `settle()` should follow.
    public mutating func read(_ raw: String) -> Bool {
        let line = HugoServer.plain(raw)
        if line.hasPrefix("Change detected, rebuilding site") {
            round = []
            ended = false
            return false
        }
        if HugoServer.isError(line) && !HugoServer.isSummary(line) {
            round.append(line)
            return false
        }
        if line.hasPrefix("Total in ") || line.hasPrefix("Rebuilt in ") {
            ended = true
            return true
        }
        return false
    }

    /// Ends the round that has ended: broken when it had errors, cleared when
    /// it built. True when `broken` changed.
    @discardableResult
    public mutating func settle() -> Bool {
        guard ended else { return false }
        let now = round.isEmpty ? nil : round
        round = []
        ended = false
        guard now != broken else { return false }
        broken = now
        return true
    }
}
