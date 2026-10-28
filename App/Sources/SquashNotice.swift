import SpaceCommandIndex
import SwiftUI

/// The notice a squash leaves: "Squashed 3 done tasks", Undo, ✕, and a
/// ring that empties over a minute (docs/design/tasks.md, A notice when
/// the squash runs on its own; questions 69–72). Every squash leaves one:
/// the automatic roll-off, Squash Done, and Squash Copies. A second squash
/// inside the minute adds to the count and starts the minute again.
@MainActor @Observable
final class SquashNotices {
    /// Whose rows went: Today's and Tasks' finished rows, or Clipboard's copies.
    enum Kind { case tasks, copies }

    struct Notice: Equatable {
        var count: Int
        /// Every squash in it ran on its own: "old copies".
        var automatic: Bool
        /// Rows the automatic roll-off took, which Undo keeps.
        var keys: Set<TaskList.Key> = []
        /// Squashes that come back with the tab's own undo, newest last.
        var steps = 0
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
    /// The rows back, for Undo and ⌘Z: the roll-off's keys, then each
    /// squash's own undo.
    @ObservationIgnored var undoRows: (Kind, Notice) -> Void = { _, _ in }
    @ObservationIgnored private var timer: Timer?

    /// A squash: added to the notice of its kind, whose minute starts again.
    func add(_ kind: Kind, count: Int, automatic: Bool, keys: Set<TaskList.Key> = [], steps: Int = 0) {
        guard count > 0 else { return }
        var notice = live(kind) ?? Notice(count: 0, automatic: true)
        notice.count += count
        notice.automatic = notice.automatic && automatic
        notice.keys.formUnion(keys)
        notice.steps += steps
        notice.held = nil
        notice.ends = panelShown() ? Date().addingTimeInterval(Self.minute) : nil
        withAnimation(.snappy(duration: 0.2)) { notices[kind] = notice }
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
    }

    func dismiss(_ kind: Kind) {
        guard notices[kind] != nil else { return }
        withAnimation(.snappy(duration: 0.2)) { notices[kind] = nil }
    }

    /// Undo, or ⌘Z while it shows: the rows come back and the notice goes.
    /// False when there's no notice of that kind.
    @discardableResult
    func undo(_ kind: Kind) -> Bool {
        guard let notice = live(kind) else { return false }
        dismiss(kind)
        undoRows(kind, notice)
        return true
    }

    /// Clears notices whose minute is up, twice a second while any wait.
    private func tick() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let now = Date()
                for (kind, notice) in self.notices {
                    if let ends = notice.ends, ends <= now { self.dismiss(kind) }
                }
                if self.notices.isEmpty {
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
                        .help("Undo (⌘Z)")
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
                .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Squashed \(Self.what(notice, kind: kind))")
            }
        }
    }

    private var reduceMotion: Bool { systemReduceMotion || Preferences.shared.fewerAnimations }

    static func what(_ notice: SquashNotices.Notice, kind: SquashNotices.Kind) -> String {
        let one = notice.count == 1
        switch kind {
        case .tasks: return "\(notice.count) done \(one ? "task" : "tasks")"
        case .copies:
            let noun = one ? "copy" : "copies"
            return "\(notice.count) \(notice.automatic ? "old \(noun)" : noun)"
        }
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
