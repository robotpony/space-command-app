import SpaceCommandCore
import SwiftUI

/// A triage item's three chips, Plan · Later · Drop, in place of a box
/// (docs/design/clipboard.md, Triage lists, decided; mocks/triage.html).
/// The one picked is Sage, Drop's a quiet grey; a session's recommendation
/// keeps a Sage outline and is never picked for you.
struct TriageChips: View {
    let picked: TriageChoice?
    var recommended: TriageChoice?
    let pick: (TriageChoice) -> Void

    var body: some View {
        ForEach(TriageChoice.allCases, id: \.self) { choice in
            TriageChip(choice: choice, on: picked == choice, recommended: recommended == choice && picked == nil) {
                #if DEBUG
                UsageLog.count("chip", "Triage " + choice.title + (picked == choice ? " (off)" : ""))
                #endif
                pick(choice)
            }
        }
    }
}

private struct TriageChip: View {
    let choice: TriageChoice
    let on: Bool
    let recommended: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        // Drop picked reads as set aside, not as a yes.
        let tint = choice == .drop ? Palette.text : Palette.sage
        Button(action: action) {
            Text(choice.title)
                .font(Typeface.control())
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(on ? tint : recommended ? Palette.sage : hovering ? Palette.text : Palette.dim)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .frame(minWidth: 24, minHeight: 24)
                .background(on ? (choice == .drop ? Palette.overlay : Palette.sage.opacity(0.14)) : .clear, in: .rect(cornerRadius: 5))
                .overlay {
                    if !on { RoundedRectangle(cornerRadius: 5).strokeBorder(recommended ? Palette.sage : Palette.overlay) }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(on ? "\(choice.title): picked. Click to take it back" : recommended ? "\(choice.title), recommended" : choice.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A sorted item, folded to one Faint line saying where it went: a view
/// only, nothing written. A click opens it again.
struct TriageFoldedLine: View {
    var number: Int?
    let text: String
    let record: TriageRecord
    let open: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let number {
                Text("\(number).").monospacedDigit()
            }
            Text(text)
                .strikethrough(record == .dropped)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(record.place)
                .foregroundStyle(Palette.dim)
                .lineLimit(1)
                .fixedSize()
        }
        .font(Typeface.meta())
        .foregroundStyle(Palette.faint)
        .padding(.vertical, 3)
        .padding(.horizontal, 4)
        .background(hovering ? Palette.overlay.opacity(0.6) : .clear, in: .rect(cornerRadius: 5))
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .onTapGesture(perform: open)
        .help("Open again")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens it again, to pick another choice")
    }
}
