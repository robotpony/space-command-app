import Foundation
import os

/// Signposts for timing the panel in Instruments (PLAN.md › Phase 20, UI
/// timing): the Tasks list's build, a search's build, and a completion's
/// hold from its tick to its row settling. They cost next to nothing until
/// something records them, so they're in every build. `tools/ui-timing.sh`
/// records a scripted run on the demo world and prints each one's times.
enum Timing {
    static let signposter = OSSignposter(subsystem: "ca.space-command.SpaceCommand", category: .pointsOfInterest)

    /// Times `work` as an interval named `name`.
    static func measure<T>(_ name: StaticString, _ detail: String = "", _ work: () -> T) -> T {
        let state = signposter.beginInterval(name, id: signposter.makeSignpostID(), "\(detail, privacy: .public)")
        defer { signposter.endInterval(name, state) }
        return work()
    }

    /// The open completion hold's interval, by the hold's id.
    @MainActor private static var hold: (id: Int, state: OSSignpostIntervalState)?

    /// A hold started, ended or gave way to another.
    @MainActor static func holdChanged(to id: Int?) {
        guard hold?.id != id else { return }
        if let open = hold { signposter.endInterval("Completion hold", open.state) }
        hold = id.map { ($0, signposter.beginInterval("Completion hold", id: signposter.makeSignpostID())) }
    }
}
