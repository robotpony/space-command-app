import AppKit
import ImageIO
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI
import UniformTypeIdentifiers

/// A triage list, opened (docs/design/clipboard.md, Triage lists, decided;
/// mocks/triage.html, B): "N to sort" with its bar, then each item with its
/// reason, Plan · Later · Drop and a note's pencil. A sorted item folds to a
/// Faint line saying where it went, and a click opens it again.
struct TriageCard: View {
    let list: TriageList
    let entry: ClipboardController.Entry
    let clipboard: ClipboardController
    @FocusState private var focused: Int?

    private var numberTemplate: String {
        String(repeating: "0", count: list.items.map { String($0.number).count }.max() ?? 1) + "."
    }

    private var editing: Int? {
        clipboard.editingNote.flatMap { $0.entry == entry.id ? $0.question : nil }
    }

    var body: some View {
        let left = list.items.indices.count { entry.decided[$0] == nil }
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(left == 0 ? "All sorted" : "\(left) to sort")
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.dim)
                    .monospacedDigit()
                Spacer(minLength: 0)
                ProgressBar(fraction: Double(list.items.count - left) / Double(max(list.items.count, 1)))
                    .frame(maxWidth: 90)
            }
            ForEach(list.items.indices, id: \.self) { index in
                row(index)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // A click in the card sorts; it doesn't fold the tile.
        .contentShape(.rect)
        .onTapGesture {}
        .onChange(of: focused) { was, now in
            if let was, now != was, editing == was { withAnimation(QACard.growing) { clipboard.editingNote = nil } }
        }
    }

    @ViewBuilder private func row(_ index: Int) -> some View {
        let item = list.items[index]
        if let choice = entry.decided[index], !entry.unfolded.contains(index) {
            TriageFoldedLine(number: item.number, text: item.text, record: record(choice)) {
                withAnimation(Motion.open) { clipboard.unfold(index, in: entry) }
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                ZStack(alignment: .trailing) {
                    Text(numberTemplate).hidden()
                    Text("\(item.number).")
                }
                .font(Typeface.body())
                .foregroundStyle(Palette.dim)
                .monospacedDigit()
                VStack(alignment: .leading, spacing: 6) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.text)
                            .font(Typeface.body())
                            .foregroundStyle(Palette.text)
                            .fixedSize(horizontal: false, vertical: true)
                        if let reason = item.reason {
                            Text(reason)
                                .font(Typeface.meta())
                                .foregroundStyle(Palette.faint)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    let open = editing == index
                    ChipFlow(spacing: 6, fieldLast: open) {
                        TriageChips(picked: entry.decided[index], recommended: item.recommended) { choice in
                            withAnimation(Motion.open) { clipboard.sort(index, as: choice, in: entry) }
                        }
                        if open {
                            field(index)
                                .onAppear { DispatchQueue.main.async { focused = index } }
                        } else {
                            NotePencil(note: entry.notes[index] ?? "") {
                                withAnimation(QACard.growing) { clipboard.editingNote = (entry.id, index) }
                            }
                        }
                    }
                }
            }
        }
    }

    private func record(_ choice: TriageChoice) -> TriageRecord {
        switch choice {
        case .plan: .planned(entry.phase.map(TriagePlan.record) ?? "Plan")
        case .later: .later
        case .drop: .dropped
        }
    }

    private func field(_ index: Int) -> some View {
        TextField("", text: Binding(
            get: { entry.notes[index] ?? "" },
            set: { clipboard.setTriageNote($0, for: index, in: entry) }))
            .textFieldStyle(.plain)
            .font(Typeface.body())
            .foregroundStyle(Palette.text)
            .background(alignment: .leading) {
                if (entry.notes[index] ?? "").isEmpty {
                    Text("Note").font(Typeface.body()).foregroundStyle(Palette.faint).allowsHitTesting(false)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(minHeight: 24)
            .background(Palette.overlay, in: .rect(cornerRadius: 5))
            .focused($focused, equals: index)
            .onSubmit { focused = nil }
            .accessibilityLabel("Note on \(list.items[index].number)")
    }
}

/// Q&A: the copy's numbered questions, each with its quick answers where
/// the wording makes them clear, and a one-line field for words
/// (docs/design/clipboard.md, Q&A, answering a session's questions).
struct QACard: View {
    let questions: QuestionList
    let entry: ClipboardController.Entry
    let clipboard: ClipboardController
    /// The note field with the keyboard, by question index.
    @FocusState private var focused: Int?
    /// The pencil's button and the field it grows into share a frame.
    @Namespace private var noteSpace

    /// The pencil growing into its field, and back: the system spring, or a
    /// crossfade with less motion.
    static var growing: Animation {
        Preferences.shared.reducesMotion ? .easeOut(duration: 0.2) : .snappy(duration: 0.2)
    }

    /// Shares the frame between the pencil's button and its field, so one
    /// grows into the other; with less motion they crossfade in place.
    struct Grows: ViewModifier {
        let id: Int
        let `in`: Namespace.ID

        func body(content: Content) -> some View {
            if Preferences.shared.reducesMotion {
                content.transition(.opacity)
            } else {
                content.matchedGeometryEffect(id: "note\(id)", in: `in`)
            }
        }
    }

    /// As wide as the list's widest number: "00." for one up to 99.
    private var numberTemplate: String {
        let digits = questions.questions.map { String($0.number).count }.max() ?? 1
        return String(repeating: "0", count: digits) + "."
    }

    /// The question whose note is open beside its chips.
    private var editing: Int? {
        clipboard.editingNote.flatMap { $0.entry == entry.id ? $0.question : nil }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Not when the tile's first line already shows the marker.
            if let caption = questions.caption,
               entry.original.split(separator: "\n", omittingEmptySubsequences: false).first?
                   .trimmingCharacters(in: .whitespaces) != caption {
                Text(caption)
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.faint)
            }
            ForEach(Array(questions.parts.enumerated()), id: \.offset) { _, part in
                switch part {
                case .heading(let text):
                    Text(text)
                        .font(Typeface.meta(.semibold))
                        .foregroundStyle(Palette.dim)
                        .fixedSize(horizontal: false, vertical: true)
                case .question(let index):
                    row(index)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // A click in the card answers; it doesn't fold the tile.
        .contentShape(.rect)
        .onTapGesture {}
        // An open note folds back to its pencil once its field lets go of the keyboard.
        .onChange(of: focused) { was, now in
            if let was, now != was, editing == was { withAnimation(Self.growing) { clipboard.editingNote = nil } }
        }

    }

    private func row(_ index: Int) -> some View {
        let question = questions.questions[index]
        let answer = entry.answers[index] ?? QuestionList.Answer()
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            // One width for every number, the widest's, trailing-aligned with
            // tabular figures, so "6." and "14." end together and the
            // questions share a left edge.
            ZStack(alignment: .trailing) {
                Text(numberTemplate).hidden()
                Text("\(question.number).")
            }
            .font(Typeface.body())
            .foregroundStyle(Palette.dim)
            .monospacedDigit()
            VStack(alignment: .leading, spacing: 6) {
                Text(question.text)
                    .font(Typeface.body())
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                // Chips, then a pencil for a note; open, the field takes the
                // rest of the line, or its own line when the chips leave it
                // less than about 80 pt. With no chips, the field is the answer.
                if question.choices.isEmpty {
                    field(index, question: question, answer: answer)
                } else {
                    // Wrapping, so a long row never widens the panel. The
                    // pencil's button ends the chips and grows in place into
                    // the note's one field, which takes the keyboard: the
                    // rest of the line when 80 pt or more is left, its own
                    // line otherwise (docs/design/clipboard.md, Q&A's pencil
                    // in a button that becomes the field).
                    let open = editing == index
                    ChipFlow(spacing: 6, fieldLast: open) {
                        chipButtons(index, question: question, answer: answer)
                        if open {
                            field(index, question: question, answer: answer)
                                .modifier(Grows(id: index, in: noteSpace))
                                .onAppear {
                                    // Once it's in the window, so focus has somewhere to go.
                                    DispatchQueue.main.async { focused = index }
                                }
                        } else {
                            NotePencil(note: answer.note) {
                                withAnimation(Self.growing) { clipboard.editingNote = (entry.id, index) }
                            }
                            .modifier(Grows(id: index, in: noteSpace))
                        }
                    }
                }
            }
        }
    }

    /// The quick answers, wrapping onto more lines rather than widening the
    /// card (and with it the panel).
    private func chips(_ index: Int, question: QuestionList.Question, answer: QuestionList.Answer) -> some View {
        ChipFlow(spacing: 6) { chipButtons(index, question: question, answer: answer) }
    }

    private func chipButtons(_ index: Int, question: QuestionList.Question, answer: QuestionList.Answer) -> some View {
        ForEach(question.choices, id: \.self) { choice in
            AnswerChip(title: choice, on: answer.choice == choice,
                       recommended: question.recommended == choice) {
                clipboard.choose(choice, for: index, in: entry)
            }
        }
    }

    /// Its own prompt, in Faint, so an empty field doesn't read as an answer.
    private func field(_ index: Int, question: QuestionList.Question, answer: QuestionList.Answer) -> some View {
        TextField("", text: Binding(
            get: { entry.answers[index]?.note ?? "" },
            set: { clipboard.setNote($0, for: index, in: entry) }))
            .textFieldStyle(.plain)
            .font(Typeface.body())
            .foregroundStyle(Palette.text)
            .background(alignment: .leading) {
                if answer.note.isEmpty {
                    Text(question.choices.isEmpty ? "Answer" : "Note")
                        .font(Typeface.body())
                        .foregroundStyle(Palette.faint)
                        .allowsHitTesting(false)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(minHeight: 24)
            .background(Palette.overlay, in: .rect(cornerRadius: 5))
            .focused($focused, equals: index)
            .onSubmit { focused = nil }
            .accessibilityLabel(question.choices.isEmpty ? "Answer to \(question.number)" : "Note on \(question.number)")
    }
}

/// A note on a quick answer, folded to a pencil in a button at the end of
/// the chips' line: Dim while empty; once it holds text, the same pencil in
/// the label colour on a faint fill, at the chips' weight, with the note as
/// its tooltip (docs/design/clipboard.md, Q&A's note as a
/// pencil).
struct NotePencil: View {
    let note: String
    let open: () -> Void
    @State private var hovering = false

    private var written: Bool { !note.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        // Drawn as the answer chips are: their padding, height, border and corners.
        Button(action: open) {
            Image(systemName: "pencil")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(written || hovering ? Palette.text : Palette.dim)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .frame(minWidth: 36, minHeight: 24)
                .background(written ? Palette.text.opacity(0.08) : .clear, in: .rect(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Palette.overlay))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(written ? note : "Add a note")
        .accessibilityLabel(written ? "Note: \(note)" : "Add a note")
    }
}

/// A quick answer: Sage when picked. A recommended one keeps a Sage
/// outline, picked or not, so a default shows it was the recommendation.
struct AnswerChip: View {
    let title: String
    let on: Bool
    let recommended: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Typeface.control())
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(on ? Palette.sage : hovering ? Palette.text : Palette.dim)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .frame(minWidth: 24, minHeight: 24)
                .background(on ? Palette.sage.opacity(0.14) : .clear, in: .rect(cornerRadius: 5))
                .overlay {
                    if recommended || !on {
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(recommended ? Palette.sage : Palette.overlay)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(recommended ? "\(title), recommended" : title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Chips in rows, wrapping whole chips to the next line when they don't fit.
/// With `fieldLast`, the last subview is a field that fills the rest of the
/// last line when at least `fieldMinimum` is left there, and a line of its
/// own otherwise.
struct ChipFlow: Layout {
    var spacing: CGFloat
    var fieldLast = false
    var fieldMinimum: CGFloat = 80

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let placed = places(subviews, width: width)
        let height = placed.map { $0.frame.maxY }.max() ?? 0
        // Never wider than offered, even for one chip that's wider still.
        let widest = placed.map { $0.frame.maxX }.max() ?? 0
        return CGSize(width: proposal.width.map { min($0, widest) } ?? widest, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, place) in places(subviews, width: bounds.width).enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + place.frame.minX, y: bounds.minY + place.frame.minY),
                                  proposal: ProposedViewSize(place.frame.size))
        }
    }

    /// Each subview's frame, from the top left.
    private func places(_ subviews: Subviews, width: CGFloat) -> [(frame: CGRect, line: Int)] {
        var frames: [(frame: CGRect, line: Int)] = []
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, line = 0
        func newLine() {
            y += lineHeight + spacing
            x = 0
            lineHeight = 0
            line += 1
        }
        for (index, subview) in subviews.enumerated() {
            var size = subview.sizeThatFits(.unspecified)
            if fieldLast, index == subviews.count - 1, width.isFinite {
                // The field: the rest of the line, or a line of its own.
                if x > 0, width - x < fieldMinimum { newLine() }
                size.width = width - x
            } else {
                // One wider than the line is offered the line, and truncates.
                size.width = min(size.width, width)
                if x > 0, x + size.width > width { newLine() }
            }
            frames.append((CGRect(x: x, y: y, width: size.width, height: size.height), line))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        // Lines share a height: a shorter subview sits at its line's top.
        return frames
    }
}

/// A transform chip: Sage when on. One with a `menu` opens it on a click,
/// with the drawn ▾ after its name.
struct Chip: View {
    let title: String
    let on: Bool
    var menu: (() -> NSMenu)?
    let action: () -> Void
    @State private var hovering = false
    @State private var anchor = MenuAnchor()

    var body: some View {
        if let menu {
            label
                .overlay(ClickTarget(opensMenu: true, onHover: { hovering = $0 }, anchor: anchor) { menu().popUp(below: $0) })
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { if let view = anchor.view { menu().popUp(below: view) } }
        } else {
            Button(action: action) { label }
                .buttonStyle(.plain)
                .onHover { hovering = $0 }
                .accessibilityAddTraits(on ? .isSelected : [])
        }
    }

    private var label: some View {
        let colour = on ? Palette.sage : hovering ? Palette.text : Palette.faint
        return HStack(spacing: 3) {
            Text(title)
                .font(Typeface.control())
                .lineLimit(1)
                .fixedSize()
            if menu != nil {
                Chevron()
                    .stroke(colour, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    .frame(width: 12, height: 12)
            }
        }
        .foregroundStyle(colour)
        .padding(.leading, 8)
        .padding(.trailing, menu == nil ? 8 : 5)
        .padding(.vertical, 4)
        .background(on ? Palette.sage.opacity(0.14) : .clear, in: .rect(cornerRadius: 5))
        .overlay { if !on { RoundedRectangle(cornerRadius: 5).strokeBorder(Palette.overlay) } }
        .contentShape(.rect)
    }
}
