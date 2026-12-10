import AppKit
import SwiftUI

/// The panel's one card for writing in place (docs/design/tasks.md, Inline
/// edits share one card; mocks/inline-edit.html): a first line naming the
/// action with the destination as its control ("New task in PLAN.md ›
/// Phase 19 · Beta ▾"), the field, which grows, a faint line on what's
/// written, then Cancel and the verb, with any choice further left. Add
/// Task, New post, Add as Item, Save as Reference, New Round and Squash
/// Phase use it. Return does the verb and Esc cancels, in the field.
struct EditCard: View {
    /// Every size the card has, in one place, for tuning in playtest.
    enum Metrics {
        static let padding: CGFloat = 10
        static let radius: CGFloat = 10
        static let spacing: CGFloat = 8
        /// Around the card, in its list.
        static let margin = EdgeInsets(top: 4, leading: 4, bottom: 6, trailing: 4)
        static let fieldInset = EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8)
        static let fieldRadius: CGFloat = 6
        /// The field's height with one line in it, before it grows.
        static let fieldMinHeight: CGFloat = 30
        /// How tall it grows before it scrolls.
        static let fieldMaxHeight: CGFloat = 160
        static let fieldSize: CGFloat = 13
        /// Squash Phase's line, in mono.
        static let monoSize: CGFloat = 11
        static let footSpacing: CGFloat = 14
        static let verbInset = EdgeInsets(top: 3, leading: 12, bottom: 3, trailing: 12)
        static let verbRadius: CGFloat = 6
    }

    /// "New task in", "Squash", "Save in".
    let action: String
    /// Where it goes, beside the action in Dim.
    var destination: Text?
    /// The destination's click: its menu, under the view. Nil: it's fixed.
    var choose: ((NSView) -> Void)?
    var chooseHelp = "Choose where it goes"
    var anchor: MenuAnchor?
    /// The chooser's view when no `anchor` is given, for VoiceOver's press.
    @State private var ownAnchor = MenuAnchor()
    /// The faint line on what's written and where.
    var note: Text?
    /// The note as a warning, in Amber (New post's clash).
    var warns = false
    let verb: String
    var verbHelp: String?
    var canSubmit = true
    /// Why it couldn't write, in Terracotta, under the note.
    var refusal: String?
    let cancel: () -> Void
    let submit: () -> Void
    let field: AnyView
    var extra: AnyView?
    /// A choice on the foot's left: Add as Item's Task | Idea.
    var choice: AnyView?

    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            head
            field
            if let extra { extra }
            if let note {
                note
                    .font(Typeface.meta())
                    .foregroundStyle(warns ? Palette.amber : Palette.faint)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let refusal {
                Text(refusal)
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.terracotta)
                    .fixedSize(horizontal: false, vertical: true)
            }
            foot
        }
        .padding(Metrics.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.base, in: .rect(cornerRadius: Metrics.radius))
        .overlay(RoundedRectangle(cornerRadius: Metrics.radius).strokeBorder(Palette.edge))
        .shadow(color: .black.opacity(0.06), radius: 1.5, y: 1)
        .padding(Metrics.margin)
        .accessibilityElement(children: .contain)
    }

    private var head: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(action)
                .font(Typeface.prose(.semibold))
                .foregroundStyle(Palette.text)
            if let destination {
                HStack(spacing: 2) {
                    destination
                        .font(Typeface.prose(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if choose != nil {
                        Chevron()
                            .stroke(style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
                            .frame(width: 12, height: 12)
                    }
                }
                .foregroundStyle(hovering && choose != nil ? Palette.text : Palette.dim)
                .padding(.horizontal, 3)
                .frame(minHeight: 20)
                .background(hovering && choose != nil ? Palette.overlay : .clear, in: .rect(cornerRadius: 4))
                .padding(.horizontal, -3)
                .overlay {
                    if let choose {
                        ClickTarget(toolTip: chooseHelp, opensMenu: true, onHover: { hovering = $0 }, anchor: anchor ?? ownAnchor) {
                            choose($0)
                        }
                    }
                }
                .accessibilityAddTraits(choose != nil ? .isButton : [])
                .accessibilityAction {
                    if let choose, let view = (anchor ?? ownAnchor).view { choose(view) }
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var foot: some View {
        HStack(spacing: Metrics.footSpacing) {
            if let choice { choice }
            Spacer(minLength: 0)
            Button("Cancel", action: cancel)
                .buttonStyle(.plain)
                .font(Typeface.control())
                .foregroundStyle(Palette.dim)
                .help("Cancel (Esc)")
            Button(action: submit) {
                Text(verb)
                    .font(Typeface.control(.semibold))
                    .foregroundStyle(Palette.base)
                    .padding(Metrics.verbInset)
                    .background(Palette.sage, in: .rect(cornerRadius: Metrics.verbRadius))
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .opacity(canSubmit ? 1 : 0.45)
            .disabled(!canSubmit)
            .help(verbHelp ?? "\(verb) (Return)")
        }
    }
}

/// The card's field: the text on Overlay, wrapping and growing as it's
/// typed, ringed in Sage while it has the keyboard (Amber for a warning).
/// Return, ⌘Return and Esc go to the card; SwiftUI's field can't tell ⌘Return.
struct CardField: View {
    @Binding var text: String
    let placeholder: String
    /// Bumped to take the keyboard; it's taken once the field is shown, too.
    var focus = 0
    let label: String
    var mono = false
    var warns = false
    /// Starts with its text selected, to type over: a rename's.
    var selectsAll = false
    /// True for ⌘Return.
    let onSubmit: (Bool) -> Void
    let onCancel: () -> Void
    @State private var focused = false

    var body: some View {
        GrowingField(text: $text, placeholder: placeholder, focus: focus, label: label, mono: mono, selectsAll: selectsAll,
                     focused: $focused, onSubmit: onSubmit, onCancel: onCancel)
            .padding(EditCard.Metrics.fieldInset)
            .frame(minHeight: Typeface.scaled(EditCard.Metrics.fieldMinHeight))
            .background(Palette.overlay, in: .rect(cornerRadius: EditCard.Metrics.fieldRadius))
            .overlay {
                if focused || warns {
                    RoundedRectangle(cornerRadius: EditCard.Metrics.fieldRadius)
                        .strokeBorder((warns ? Palette.amber : Palette.sage).opacity(warns ? 0.7 : 0.6), lineWidth: 2)
                }
            }
    }
}

/// An unbezeled AppKit field that wraps, as tall as its text up to
/// `EditCard.Metrics.fieldMaxHeight`.
private struct GrowingField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let focus: Int
    let label: String
    let mono: Bool
    let selectsAll: Bool
    @Binding var focused: Bool
    let onSubmit: (Bool) -> Void
    let onCancel: () -> Void

    private var font: NSFont {
        let size = Typeface.scaled(mono ? EditCard.Metrics.monoSize : EditCard.Metrics.fieldSize)
        if mono { return .monospacedSystemFont(ofSize: size, weight: .regular) }
        let system = NSFont.systemFont(ofSize: size)
        return system.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? system
    }

    func makeNSView(context: Context) -> Field {
        let field = Field(frame: .zero)
        field.isBezeled = false
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.isEditable = true
        field.isSelectable = true
        field.usesSingleLineMode = false
        field.lineBreakMode = .byWordWrapping
        field.cell?.wraps = true
        field.cell?.isScrollable = false
        field.font = font
        field.placeholderString = placeholder
        field.setAccessibilityLabel(label)
        field.delegate = context.coordinator
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateNSView(_ field: Field, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text { field.stringValue = text }
        if field.font != font { field.font = font }
        field.commandReturn = { onSubmit(true) }
        field.onFocus = { focused = $0 }
        if context.coordinator.focus != focus || !context.coordinator.focused {
            context.coordinator.focus = focus
            // Once it's in the window.
            DispatchQueue.main.async {
                guard let window = field.window else { return }
                context.coordinator.focused = true
                guard field.currentEditor() == nil, window.makeFirstResponder(field) else { return }
                // The cursor at the end, rather than the text all selected,
                // unless it's there to be typed over.
                if !selectsAll {
                    field.currentEditor()?.selectedRange = NSRange(location: field.stringValue.utf16.count, length: 0)
                }
            }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView field: Field, context: Context) -> CGSize? {
        let width = max(proposal.width ?? 240, 20)
        guard let cell = field.cell?.copy() as? NSTextFieldCell else { return nil }
        cell.stringValue = text.isEmpty ? " " : text
        let height = cell.cellSize(forBounds: NSRect(x: 0, y: 0, width: width, height: .greatestFiniteMagnitude)).height
        return CGSize(width: width, height: min(ceil(height), EditCard.Metrics.fieldMaxHeight))
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: GrowingField
        var focus = -1
        var focused = false

        init(parent: GrowingField) { self.parent = parent }

        func controlTextDidChange(_ note: Notification) {
            guard let field = note.object as? NSTextField else { return }
            parent.text = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.insertNewline(_:)):
                parent.onSubmit(NSApp.currentEvent?.modifierFlags.contains(.command) == true)
                return true
            case #selector(NSResponder.cancelOperation(_:)):
                parent.onCancel()
                return true
            default:
                return false
            }
        }
    }

    final class Field: NSTextField {
        var commandReturn: () -> Void = {}
        var onFocus: (Bool) -> Void = { _ in }

        override func becomeFirstResponder() -> Bool {
            let became = super.becomeFirstResponder()
            if became { onFocus(true) }
            return became
        }

        override func textDidEndEditing(_ notification: Notification) {
            super.textDidEndEditing(notification)
            onFocus(false)
        }

        /// ⌘Return isn't a text command, so it's caught on its way to the menus.
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            if currentEditor() != nil, [36, 76].contains(event.keyCode),
               event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.numericPad, .function, .capsLock]) == .command {
                commandReturn()
                return true
            }
            return super.performKeyEquivalent(with: event)
        }
    }
}
