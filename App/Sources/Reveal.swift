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
    /// How dates read; Settings will set it (docs/design/README.md, Dates).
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
    /// Disabled, it reads Faint and takes no clicks.
    var enabled = true
    /// Its tooltip, as for a key that does the same.
    var help: String?
    /// A menu it opens in place of its action, "Snooze ▾" (its items).
    var menu: AnyView? = nil
    var id: String { title }
}

/// A choice's words as a button, or with a menu, as a pop-up menu in the
/// same look, a ▾ after the words.
struct ChoiceButton<Label: View>: View {
    let choice: Choice
    @ViewBuilder var label: (String) -> Label

    var body: some View {
        if let menu = choice.menu {
            Menu { menu } label: { label(choice.title + " ▾") }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .buttonStyle(.plain)
                .fixedSize()
        } else {
            Button(action: choice.action) { label(choice.title) }
                .buttonStyle(.plain)
        }
    }
}

/// Choices in HIG order: alternatives, then the dismiss choice, then the
/// primary trailing, in Sage. The rest sit in Dim. Labels are specific verbs,
/// never OK. A row with only a dismiss choice has no primary, so it's all Dim.
struct ChoiceRow: View {
    let choices: [Choice]
    var hasPrimary = true

    var body: some View {
        // In a row when they fit; otherwise stacked, the primary still last.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                Spacer(minLength: 0)
                buttons
            }
            VStack(alignment: .trailing, spacing: 6) {
                buttons
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        // A click between the buttons, or just past one, stays in the row:
        // it never reaches what the row sits in, such as a tile that folds.
        .contentShape(.rect)
        .onTapGesture {}
    }

    /// Each word's hit area reaches past it, at least 24 pt tall with room
    /// at its sides (the affordance floor), without moving the words.
    private static let reach = (sides: CGFloat(6), height: CGFloat(24))

    @ViewBuilder private var buttons: some View {
        ForEach(choices) { choice in
            ChoiceButton(choice: choice) { title in
                Text(title)
                    .padding(.horizontal, Self.reach.sides)
                    .frame(minHeight: Self.reach.height)
                    .contentShape(.rect)
            }
                .font(Typeface.control())
                .foregroundStyle(!choice.enabled ? Palette.faint
                                 : hasPrimary && choice.id == choices.last?.id ? Palette.sage : Palette.dim)
                .disabled(!choice.enabled)
                .help(choice.help ?? "")
                .padding(.horizontal, -Self.reach.sides)
                .padding(.vertical, -5)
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
                .font(Typeface.prose())
                .foregroundStyle(Palette.dim)
            if open {
                Text(why)
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.faint)
                    .transition(Motion.reveal)
                ChoiceRow(choices: choices)
                    .padding(.top, 3)
                    .transition(Motion.reveal)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            DashedCard(radius: 12)
                .stroke(Palette.sage.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
        .contentShape(.rect)
        .onTapGesture { withAnimation(Motion.open) { open.toggle() } }
    }
}

extension AttributedString {
    /// Markdown for short strings with a bold subject; plain text if it
    /// doesn't parse. Bold lifts the subject to Text.
    /// `bold` is the bold run's font, the text's own at semibold.
    static func suggestion(_ markdown: String, bold: Font = Typeface.prose(.semibold)) -> AttributedString {
        var string = (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
        for run in string.runs where run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true {
            string[run.range].foregroundColor = Palette.text
            string[run.range].font = bold
        }
        return string
    }
}

/// A rounded rectangle drawn as four edges, each its own subpath, so dashes
/// start afresh at a fixed corner. Growing the card only lengthens its sides
/// at the bottom; drawn as one path, every dash below the top would shift.
struct DashedCard: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: 0.5, dy: 0.5)
        let radius = min(radius, r.width / 2, r.height / 2)
        var path = Path()
        // Top, left to right, with both upper corners.
        path.move(to: CGPoint(x: r.minX, y: r.minY + radius))
        path.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.minX + radius, y: r.minY), radius: radius)
        path.addLine(to: CGPoint(x: r.maxX - radius, y: r.minY))
        path.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY + radius), radius: radius)
        // Sides, top down.
        path.move(to: CGPoint(x: r.minX, y: r.minY + radius))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY - radius))
        path.move(to: CGPoint(x: r.maxX, y: r.minY + radius))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - radius))
        // Bottom, left to right, with both lower corners.
        path.move(to: CGPoint(x: r.minX, y: r.maxY - radius))
        path.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX + radius, y: r.maxY), radius: radius)
        path.addLine(to: CGPoint(x: r.maxX - radius, y: r.maxY))
        path.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.maxX, y: r.maxY - radius), radius: radius)
        return path
    }
}

/// After a note opened in Obsidian without the plugin that lands it at its
/// line, once: a suggestion to get the plugin, never an install
/// (`ObsidianHint`).
struct ObsidianHintCard: View {
    var body: some View {
        if ObsidianHint.shared.showing {
            SuggestionCard(text: .suggestion("Open notes at their line with **Space Command for Obsidian**"),
                           why: "Without the plugin, or with an older one, Obsidian opens a note at its top. "
                               + "Get Plugin opens its page in your browser; nothing is installed for you.",
                           choices: [Choice(title: "Not Now") { ObsidianHint.shared.dismiss(getting: false) },
                                     Choice(title: "Get Plugin", help: "Open the Space Command for Obsidian page") { ObsidianHint.shared.dismiss(getting: true) }])
        }
    }
}

extension Choice {
    /// With its tooltip, and the action last, so it can trail.
    init(title: String, enabled: Bool = true, help: String, action: @escaping () -> Void) {
        self.init(title: title, action: action, enabled: enabled, help: help)
    }
}
