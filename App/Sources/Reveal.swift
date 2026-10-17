import SpaceCommandCore
import SwiftUI

/// Click to reveal: anything shortened shows its full form when clicked, and
/// clicking again puts it back. Hover is never the only way to see it.
struct RevealText: View {
    let short: String
    let full: String
    @State private var revealed = false
    @State private var hovering = false

    var body: some View {
        Text(revealed ? full : short)
            .underline(hovering, pattern: .dot)
            .onHover { hovering = $0 }
            .onTapGesture { revealed.toggle() }
            .accessibilityLabel(full)
            .accessibilityAddTraits(.isButton)
    }
}

extension EnvironmentValues {
    /// How dates read; Settings will set it (design/README.md, Dates).
    @Entry var friendlyDate = FriendlyDate()
}

/// A date shown one way at a time: relative within the window, absolute
/// outside it. Clicking it shows the other form.
struct DateText: View {
    let date: Date
    /// Under a year heading the year goes (`Mar 18th`).
    var withYear = true
    @Environment(\.friendlyDate) private var format

    var body: some View {
        RevealText(short: format.string(for: date, withYear: withYear),
                   full: format.alternate(for: date, withYear: withYear))
    }
}

/// A choice in a row of choices, as plain text links.
struct Choice: Identifiable {
    let title: String
    let action: () -> Void
    var id: String { title }
}

/// Choices in HIG order: alternatives, then the dismiss choice, then the
/// primary trailing, in Sage. The rest sit in Dim. Labels are specific verbs,
/// never OK.
struct ChoiceRow: View {
    let choices: [Choice]

    var body: some View {
        HStack(spacing: 14) {
            Spacer(minLength: 0)
            ForEach(choices) { choice in
                Button(choice.title, action: choice.action)
                    .buttonStyle(.plain)
                    .font(Typeface.ui(11, weight: .semibold))
                    .foregroundStyle(choice.id == choices.last?.id ? Palette.sage : Palette.dim)
            }
        }
    }
}

/// Something the app noticed, offered rather than acted on: a dashed Sage
/// card. Clicking it shows why the app thinks so, and the choices.
struct SuggestionCard: View {
    /// What it noticed, with the subject in bold: "**essays/winter-book** looks like a project".
    let text: AttributedString
    let why: String
    let choices: [Choice]
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(text)
                .font(Typeface.ui(12))
                .foregroundStyle(Palette.dim)
            if open {
                Text(why)
                    .font(Typeface.ui(11))
                    .foregroundStyle(Palette.faint)
                ChoiceRow(choices: choices)
                    .padding(.top, 3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Palette.sage.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
        .contentShape(.rect)
        .onTapGesture { withAnimation(.snappy(duration: 0.2)) { open.toggle() } }
    }
}

extension AttributedString {
    /// Markdown for short strings with a bold subject; plain text if it
    /// doesn't parse. Bold lifts the subject to Text.
    static func suggestion(_ markdown: String) -> AttributedString {
        var string = (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
        for run in string.runs where run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true {
            string[run.range].foregroundColor = Palette.text
            string[run.range].font = Typeface.ui(12, weight: .semibold)
        }
        return string
    }
}
