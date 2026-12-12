import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// A project's PLAN.md in its own scope: "Plan" with its →, then each phase
/// as a line with its progress. The current phase is in Text, with its items
/// listed under it; the others are only their line (docs/design/projects.md,
/// Project detail).
/// A project's plan: finished phases folded into "✓ N phases done" at the
/// top, which opens in place to list them; every phase in progress or to
/// come keeps its row, in the file's order, the current one bold. A phase
/// that just finished keeps its row until its items roll off
/// (docs/design/tasks.md, Finished phases fold into one line). Any phase
/// line opens in place to list its items, the current one to start with,
/// and an open one has a + that adds to it (Any phase opens in place).
struct PlanSection<Rows: View>: View {
    let section: TaskList.Section
    let phases: [Plan.Phase]
    let foldOpen: Bool
    let onToggleFold: () -> Void
    let onTogglePhase: (Int) -> Void
    /// Nil when the group has nowhere to add a task.
    var onAddToPhase: ((Int) -> Void)?
    let onOpen: () -> Void
    var onSquash: (() -> Void)?
    /// A phase line's menu, by index.
    var phaseActions: (Int) -> [HeadingAction] = { _ in [] }
    /// Focus Now or Focus Next, asked under a phase's line.
    var asking: (Int) -> AnyView? = { _ in nil }
    /// A finished phase's count, "Squash…": opens the card.
    var onSquashPhase: ((Int) -> Void)?
    /// Squash Phase's card, under its phase's line.
    var squashing: (Int) -> AnyView? = { _ in nil }
    @ViewBuilder var rows: ([IndexedItem]) -> Rows

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// Phases folding, with the items they showed, kept until the fold has
    /// run: the list has already moved them out of `rows`.
    @State private var closing: [Int: [IndexedItem]] = [:]
    /// The finished phases' block, folding.
    @State private var foldClosing = false
    /// `--toggle-phase`: the next open or fold runs over 2 s.
    @State private var slow = false

    private var reduceMotion: Bool { systemReduceMotion }

    var body: some View {
        let folded = phases.indices.filter { phases[$0].isComplete && !section.justFinished.contains($0) }
        let rest = phases.indices.filter { !folded.contains($0) }
        let shown = foldOpen || foldClosing ? phases.indices.map { $0 } : rest
        VStack(alignment: .leading, spacing: 2) {
            SectionHeading(title: section.title, source: section.source, onOpenSource: onOpen, onSquash: onSquash)
                .padding(.bottom, 2)
            // Every count takes the widest count's room, so the bars line up.
            let counts = shown.map { PhaseLine.count(phases[$0]) }
                // A finished phase's "Squash…" takes the count's place.
                + (onSquashPhase != nil && rest.contains { TasksController.canSquash(phases[$0]) } ? [PhaseLine.squashLabel] : [])
            let widest = counts.max { $0.count < $1.count } ?? ""
            if !folded.isEmpty {
                FoldLine(count: folded.count, open: foldOpen, toggle: toggleFold)
                // The finished phases open under it as one block.
                if foldOpen || foldClosing {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(folded, id: \.self) { phase($0, widest: widest) }
                    }
                    .modifier(Reveal(fraction: foldOpen ? 1 : 0))
                    .transition(reveal)
                }
            }
            ForEach(rest, id: \.self) { phase($0, widest: widest, offersSquash: true) }
        }
        #if DEBUG
        .onReceive(NotificationCenter.default.publisher(for: .snapshotTogglePhase)) { note in
            guard let name = note.object as? String else { return }
            slow = true
            if name == "fold" { return toggleFold() }
            if let index = phases.firstIndex(where: { $0.name == name }) {
                togglePhase(index, open: section.openPhases.contains(index))
            }
        }
        #endif
    }

    /// A phase's line, and its items under it while it's open, as one block
    /// that grows down from the line and folds back up into it, so the
    /// lines below follow its bottom edge rather than being drawn over
    /// (BUGS.md, 0.75.5).
    /// A finished phase still in place, before it joins the fold, offers
    /// Squash… in its count (`offersSquash`).
    @ViewBuilder private func phase(_ index: Int, widest: String, offersSquash: Bool = false) -> some View {
        let open = section.openPhases.contains(index)
        let card = squashing(index)
        PhaseLine(phase: phases[index], current: index == section.currentPhase, open: open,
                  focused: section.focusedPhases.contains(index), actions: phaseActions(index), widest: widest,
                  toggle: { togglePhase(index, open: open) },
                  add: onAddToPhase.map { add in { add(index) } },
                  squash: offersSquash && card == nil && TasksController.canSquash(phases[index])
                      ? onSquashPhase.map { squash in { withAnimation(Motion.open) { squash(index) } } } : nil)
        if let asking = asking(index) {
            asking.transition(Motion.reveal)
        }
        if let card {
            card
                .padding(.leading, 6)
                .transition(Motion.reveal)
        }
        let live = open ? items(of: index) : []
        let items = live.isEmpty ? closing[index] ?? [] : live
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 2) { rows(items) }
                .padding(.leading, 10)
                .modifier(Reveal(fraction: open ? 1 : 0))
                .transition(reveal)
        }
    }

    private func items(of index: Int) -> [IndexedItem] {
        section.rows.filter { section.phase(of: $0) == index }
    }

    private func togglePhase(_ index: Int, open: Bool) {
        if open, !reduceMotion { closing[index] = items(of: index) }
        animating { onTogglePhase(index) } then: { closing[index] = nil }
    }

    private func toggleFold() {
        if foldOpen, !reduceMotion { foldClosing = true }
        animating(onToggleFold, then: { foldClosing = false })
    }

    /// Opening and folding: the system's snappy spring, or no movement with
    /// Reduce Motion (docs/design/motion.md).
    private func animating(_ change: () -> Void, then done: @escaping () -> Void) {
        let animation: Animation? = slow ? .linear(duration: 2) : reduceMotion ? nil : .snappy(duration: 0.2)
        withAnimation(animation) { change() } completion: { done() }
    }

    /// Opening grows a block down from zero height; folding is the block's
    /// own `Reveal` running back to zero while `closing` keeps it. With less
    /// motion it only fades in, once the layout is done.
    private var reveal: AnyTransition {
        reduceMotion ? .opacity.animation(.easeOut(duration: 0.2))
            : .asymmetric(insertion: .modifier(active: Reveal(fraction: 0), identity: Reveal(fraction: 1)), removal: .identity)
    }

    /// "✓ 10 phases done", Dim, Text on hover; a click opens or folds it.
    private struct FoldLine: View {
        let count: Int
        let open: Bool
        let toggle: () -> Void
        @State private var hovering = false

        var body: some View {
            Button(action: toggle) {
                Text("✓ \(count) \(count == 1 ? "phase" : "phases") done")
                    .font(Typeface.control())
                    .foregroundStyle(hovering ? Palette.text : Palette.dim)
                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .help(open ? "Fold the finished phases" : "Show the finished phases")
            .accessibilityLabel("\(count) finished \(count == 1 ? "phase" : "phases")")
            .accessibilityValue(open ? "Shown" : "Folded")
        }
    }
}

/// A phase's line: a click opens it in place or folds it, as the fold
/// line does. The current phase is bold, in Text; the others Dim, Text on
/// hover. Open, it shows a + on hover at its end that adds a task to it;
/// every line keeps the +'s room, so the bars line up.
extension Notification.Name {
    /// `--toggle-phase`, for a snapshot partway through an open or fold.
    static let snapshotTogglePhase = Notification.Name("snapshotTogglePhase")
}

/// Shows `fraction` of its content's height from the top, clipped, so a
/// block opening in a list pushes what's under it as it grows.
nonisolated struct Reveal: ViewModifier, Animatable {
    var fraction: CGFloat

    var animatableData: CGFloat {
        get { fraction }
        set { fraction = newValue }
    }

    func body(content: Content) -> some View {
        RevealLayout(fraction: fraction) { content }
            // Clipped top and bottom only, so a row's selection, which
            // reaches past the block's sides, isn't cut.
            .clipShape(Rows())
    }

    private struct Rows: Shape {
        func path(in rect: CGRect) -> Path { Path(rect.insetBy(dx: -40, dy: 0)) }
    }

    private struct RevealLayout: Layout {
        var fraction: CGFloat

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            let size = subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
            return CGSize(width: size.width, height: size.height * max(fraction, 0))
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            for subview in subviews {
                subview.place(at: bounds.origin, anchor: .topLeading,
                              proposal: ProposedViewSize(width: bounds.width, height: nil))
            }
        }
    }
}

struct PhaseLine: View {
    let phase: Plan.Phase
    let current: Bool
    let open: Bool
    /// Focus Phase's `#focus` on its heading, drawn as the chip.
    var focused = false
    /// Its right-click menu: Focus Phase, then Squash Done.
    var actions: [HeadingAction] = []
    /// The section's widest count, which sets the count column's width.
    var widest = ""
    let toggle: () -> Void
    var add: (() -> Void)?
    /// A finished phase's count reads "Squash…" in Sage, which opens its card.
    var squash: (() -> Void)?
    @State private var hovering = false
    @State private var hoveringSquash = false

    static func count(_ phase: Plan.Phase) -> String { "\(phase.done) / \(phase.total)" }
    /// Its width's stand-in in the count column, the semibold word with room.
    static let squashLabel = "Squash…  "

    var body: some View {
        HStack(spacing: 8) {
            Button(action: toggle) {
                HStack(spacing: 8) {
                    Group {
                        if focused {
                            TaggedText(text: phase.name + " #focus", size: Typeface.controlSize,
                                       weight: current ? .semibold : .regular, dim: !current && !hovering, lineLimit: 1)
                        } else {
                            Text(phase.name)
                                .font(Typeface.control(current ? .semibold : .regular))
                                .foregroundStyle(current || hovering ? Palette.text : Palette.dim)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    ProgressBar(fraction: phase.total == 0 ? 1 : Double(phase.done) / Double(phase.total))
                        .frame(width: 54)
                    if squash == nil { countColumn(Text(Self.count(phase))) }
                }
                .frame(minHeight: 24)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .picksFocus(actions.first { $0.title == "Focus Phase" }?.perform)
            .contextMenu {
                ForEach(actions.indices, id: \.self) { index in
                    if actions[index].divided { Divider() }
                    Button(actions[index].title, action: actions[index].perform)
                }
            }
            .help(open ? "Fold this phase's tasks" : "Show this phase's tasks")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(phase.name), \(phase.done) of \(phase.total) done\(current ? ", current phase" : "")")
            .accessibilityValue(open ? "Shown" : "Folded")
            .accessibilityHint(open ? "Folds this phase's tasks" : "Shows this phase's tasks")
            if let squash {
                Button(action: squash) {
                    countColumn(Text("Squash…")
                        .font(Typeface.meta(.semibold))
                        .underline(hoveringSquash)
                        .foregroundStyle(Palette.sage))
                        .frame(minHeight: 24)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .fixedSize()
                .onHover { hoveringSquash = $0 }
                .help("Squash the phase's done lines into one")
            }
            if let add {
                AddTaskButton(group: phase.name, open: false, action: add)
                    .opacity(open && hovering ? 1 : 0)
                    .disabled(!open)
                    .accessibilityHidden(!open)
            }
        }
        .onHover { hovering = $0 }
    }

    /// Right-aligned in a column as wide as the widest count, digits
    /// monospaced, so "1 / 1" and "11 / 14" put their bars at one x.
    private func countColumn(_ count: some View) -> some View {
        ZStack(alignment: .trailing) {
            Text(widest).hidden()
            count
        }
        .font(Typeface.meta())
        .monospacedDigit()
        .foregroundStyle(Palette.dim)
    }
}

/// Squash Phase's card, under the phase's line: the one line to write, to
/// edit, what it replaces, then Cancel and Squash (mocks/squash-phase.html, A).
struct PhaseSquashCard: View {
    let draft: TasksController.PhaseSquashDraft
    let tasks: TasksController

    var body: some View {
        let name = (draft.file.path as NSString).lastPathComponent
        EditCard(action: "Squash \(draft.phase) into one line",
                 note: Text(Self.note(draft, name: name)),
                 verb: "Squash", canSubmit: !draft.text.trimmingCharacters(in: .whitespaces).isEmpty,
                 refusal: draft.refusal?.message,
                 cancel: { withAnimation(Motion.open) { tasks.cancelPhaseSquash() } },
                 submit: { tasks.confirmPhaseSquash() },
                 field: AnyView(CardField(text: Binding(get: { draft.text }, set: { tasks.editPhaseSquash($0) }),
                                          placeholder: "Done (squashed): …", label: "The squashed line", mono: true,
                                          onSubmit: { _ in tasks.confirmPhaseSquash() },
                                          onCancel: { withAnimation(Motion.open) { tasks.cancelPhaseSquash() } })))
    }

    /// What goes, nested lines included, and what stays.
    static func note(_ draft: TasksController.PhaseSquashDraft, name: String) -> String {
        let nested = switch draft.nested {
        case 0: ""
        case 1: " and 1 nested line"
        default: " and \(draft.nested) nested lines"
        }
        return "Replaces \(draft.replaces) done lines\(nested) in \(name). The heading and its text stay."
    }
}
