import SpaceCommandIndex
import SwiftUI

/// The notice a squash leaves: "Squashed 3 done tasks", Undo, ✕, and a
/// ring that empties over a minute (docs/design/tasks.md, A notice when
/// the squash runs on its own; questions 69–72). Every squash leaves one:
/// the automatic roll-off, Squash Done, and Squash Clipboard Copies. A second squash
/// inside the minute adds to the count and starts the minute again. Each
/// squash is on its tab's undo list too, so ⌘Z takes it back in turn
/// (question 73); the notice's Undo takes back its own squashes at once.
@MainActor @Observable
final class SquashNotices {
    /// Whose rows went: Today's and Tasks' finished rows, Clipboard's
    /// copies, both at once by Squash in Today (question 17), Today's
    /// stale tasks by Squash Stale (question 33), or a plan phase's done
    /// lines written as one by Squash Phase.
    enum Kind { case tasks, copies, today, stale, phase }

    /// One squash in a notice.
    struct Part: Equatable {
        var id = UUID()
        var count: Int
        var automatic: Bool
        /// A task squash's entry on the library's undo list.
        var appSide: UUID?
        /// A copy squash's copies.
        var copies: Set<UUID> = []
        /// Today's draft line, when Squash in Today took it (question 47).
        var draft: RootPath?
        /// Of a task squash's count, the sorted triage lines (question 43).
        var sorted = 0
        /// Squash Phase's write, on the undo list, and the phase.
        var change: Int64?
        var phase: String?
    }

    struct Notice: Equatable {
        /// Its squashes, oldest first.
        var parts: [Part] = []
        var count: Int { parts.reduce(0) { $0 + $1.count } }
        /// Every squash in it ran on its own: "old copies".
        var automatic: Bool { parts.allSatisfy(\.automatic) }
        /// When the minute ends; nil until the panel is shown, or while
        /// the pointer holds it.
        var ends: Date?
        /// What was left of the minute when hovering held it.
        var held: TimeInterval?
    }

    static let minute: TimeInterval = 60

    private(set) var notices: [Kind: Notice] = [:]
    /// Read when a squash lands: the minute starts only while it's shown.
    @ObservationIgnored var panelShown: () -> Bool = { false }
    /// One squash's rows back, out of turn, for Undo.
    @ObservationIgnored var undoPart: (Kind, Part) -> Void = { _, _ in }
    @ObservationIgnored private var timer: Timer?

    /// A squash: added to the notice of its kind, whose minute starts again.
    func add(_ kind: Kind, _ part: Part) {
        guard part.count > 0 else { return }
        var notice = live(kind) ?? Notice()
        notice.parts.append(part)
        notice.held = nil
        notice.ends = panelShown() ? Date().addingTimeInterval(Self.minute) : nil
        withAnimation(Motion.open) { notices[kind] = notice }
        tick()
    }

    /// The panel came up: a notice waiting starts its minute.
    func shown() {
        let now = Date()
        for (kind, notice) in notices where notice.ends == nil && notice.held == nil {
            notices[kind]?.ends = now.addingTimeInterval(Self.minute)
        }
        tick()
    }

    /// The notice of a kind, unless its minute is up.
    func live(_ kind: Kind, now: Date = Date()) -> Notice? {
        guard let notice = notices[kind] else { return nil }
        if let ends = notice.ends, ends <= now { return nil }
        return notice
    }

    /// How much of the minute is left, from 1 to 0.
    func left(_ kind: Kind, now: Date = Date()) -> Double {
        guard let notice = notices[kind] else { return 0 }
        if let held = notice.held { return held / Self.minute }
        guard let ends = notice.ends else { return 1 }
        return max(0, min(1, ends.timeIntervalSince(now) / Self.minute))
    }

    /// Hovering holds the minute where it is; leaving lets it run on.
    func hold(_ kind: Kind, _ holding: Bool) {
        guard var notice = notices[kind] else { return }
        if holding, let ends = notice.ends {
            notice.held = max(ends.timeIntervalSinceNow, 0)
            notice.ends = nil
        } else if !holding, let held = notice.held {
            notice.ends = Date().addingTimeInterval(held)
            notice.held = nil
        }
        notices[kind] = notice
        tick()
    }

    /// A task squash's place on the undo list, once it's made.
    func attach(_ kind: Kind, part id: UUID, appSide: UUID) {
        guard let at = notices[kind]?.parts.firstIndex(where: { $0.id == id }) else { return }
        notices[kind]?.parts[at].appSide = appSide
    }

    /// ⌘Z took back a squash: it leaves the notice, which goes with its last.
    func undid(_ kind: Kind, part id: UUID) {
        guard var notice = notices[kind], notice.parts.contains(where: { $0.id == id }) else { return }
        notice.parts.removeAll { $0.id == id }
        if notice.parts.isEmpty { dismiss(kind) } else { notices[kind] = notice }
    }

    /// ⌘Z on Clipboard brought these copies back: the squash they went in,
    /// Squash in Today's included.
    func undid(copies: Set<UUID>) {
        for kind in [Kind.copies, .today] {
            if let part = notices[kind]?.parts.first(where: { !$0.copies.isDisjoint(with: copies) }) { undid(kind, part: part.id) }
        }
    }

    func dismiss(_ kind: Kind) {
        guard notices[kind] != nil else { return }
        withAnimation(Motion.open) { notices[kind] = nil }
    }

    /// Undo: its squashes come back, newest first, and the notice goes.
    func undo(_ kind: Kind) {
        guard let notice = live(kind) else { return }
        dismiss(kind)
        for part in notice.parts.reversed() { undoPart(kind, part) }
    }

    /// Clears notices whose minute is up, twice a second while any counts down.
    private func tick() {
        guard timer == nil, notices.values.contains(where: { $0.ends != nil }) else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let now = Date()
                for (kind, notice) in self.notices {
                    if let ends = notice.ends, ends <= now { self.dismiss(kind) }
                }
                // None counting down (the panel hidden, or a notice held):
                // stop; showing the panel or letting go starts it again.
                if !self.notices.values.contains(where: { $0.ends != nil }) {
                    self.timer?.invalidate()
                    self.timer = nil
                }
            }
        }
    }
}

/// The notice's line: the ring, "Squashed 3 done tasks" in Dim, Undo in
/// Sage, and a Faint ✕, in the list's margin with no box. It slides in, or
/// fades under Reduce Motion.
struct SquashNoticeLine: View {
    let kind: SquashNotices.Kind
    let notices: SquashNotices
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    var body: some View {
        Group {
            if let notice = notices.live(kind) {
                HStack(spacing: 8) {
                    TimelineView(.periodic(from: .now, by: 0.25)) { context in
                        Ring(left: notices.left(kind, now: context.date))
                    }
                    .frame(width: 14, height: 14)
                    Text("Squashed \(Self.what(notice, kind: kind))")
                        .font(Typeface.meta())
                        .foregroundStyle(Palette.dim)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Button("Undo") { notices.undo(kind) }
                        .buttonStyle(.plain)
                        .font(Typeface.meta(.semibold))
                        .foregroundStyle(Palette.sage)
                        .help("Undo this squash")
                    Button { notices.dismiss(kind) } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Palette.faint)
                            .frame(width: 24, height: 24)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help("Dismiss")
                    .accessibilityLabel("Dismiss")
                }
                .padding(.leading, 12)
                .padding(.trailing, 4)
                .frame(minHeight: 24)
                .contentShape(.rect)
                .onHover { notices.hold(kind, $0) }
                .transition(reduceMotion ? .opacity.animation(Motion.fade) : .move(edge: .top).combined(with: .opacity))
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Squashed \(Self.what(notice, kind: kind))")
            }
        }
    }

    private var reduceMotion: Bool { systemReduceMotion }

    static func what(_ notice: SquashNotices.Notice, kind: SquashNotices.Kind) -> String {
        let one = notice.count == 1
        switch kind {
        case .tasks:
            // Sorted triage lines in their own words, beside done tasks.
            let sorted = notice.parts.reduce(0) { $0 + $1.sorted }
            let tasks = notice.count - sorted
            return list([tasks > 0 ? "\(tasks) done \(tasks == 1 ? "task" : "tasks")" : nil,
                         sorted > 0 ? "\(sorted) sorted \(sorted == 1 ? "line" : "lines")" : nil].compactMap(\.self))
        case .copies:
            let noun = one ? "copy" : "copies"
            return "\(notice.count) \(notice.automatic ? "old \(noun)" : noun)"
        case .stale: return "\(notice.count) stale \(one ? "task" : "tasks")"
        case .phase:
            let names = notice.parts.compactMap(\.phase)
            return names.count == 1 ? "\(names[0]) into one line" : "\(names.count) phases, each into one line"
        case .today:
            // A part's count is its tasks, its copies and its draft together.
            let copies = notice.parts.reduce(0) { $0 + $1.copies.count }
            let drafts = notice.parts.count { $0.draft != nil }
            let tasks = notice.count - copies - drafts
            return list([tasks > 0 ? "\(tasks) done \(tasks == 1 ? "task" : "tasks")" : nil,
                         copies > 0 ? "\(copies) old \(copies == 1 ? "copy" : "copies")" : nil,
                         drafts > 0 ? (drafts == 1 ? "a draft" : "\(drafts) drafts") : nil].compactMap(\.self))
        }
    }

    /// "a and b", or "a, b, and c".
    private static func list(_ items: [String]) -> String {
        guard items.count > 2, let last = items.last else { return items.joined(separator: " and ") }
        return items.dropLast().joined(separator: ", ") + ", and " + last
    }

    /// A small ring that empties as the minute runs.
    private struct Ring: View {
        let left: Double

        var body: some View {
            ZStack {
                Circle().stroke(Palette.overlay, lineWidth: 2)
                Circle().trim(from: 0, to: left)
                    .stroke(Palette.faint, style: StrokeStyle(lineWidth: 2, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
            }
            .padding(2)
            .accessibilityHidden(true)
        }
    }
}
