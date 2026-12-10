import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import ServiceManagement
import SwiftUI

// MARK: Shared

extension View {
    /// A row in one of Settings' lists that can be selected: its content
    /// padded inside a rounded Sage highlight, inset from the list's edges,
    /// as an inset list draws it. Every row gets the padding, so they line up.
    func selectableRow(_ selected: Bool) -> some View {
        padding(.vertical, SettingsType.scaled(4))
            .padding(.horizontal, SettingsType.scaled(8))
            .background(selected ? Palette.sage.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: SettingsType.scaled(7)))
    }
}

extension View {
    /// Settings: a pane's form fills the window, and scrolls inside it when
    /// it's longer, as System Settings' panes do.
    func fillsPane() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// A list inside a form row that grows with its rows up to `maxHeight`,
/// then scrolls, so a long list doesn't make the whole tab scroll.
/// A list that grows with its rows to `maxHeight`, then scrolls inside
/// itself, so no Settings tab scrolls as a whole (docs/design/settings.md):
/// every list that can grow, with your data or with new features, is one.
/// Its rows are laid out by hand, since a Form's LabeledContent loses its
/// trailing column in a scroll view.
struct CappedList<Content: View>: View {
    let maxHeight: CGFloat
    @ViewBuilder let content: Content
    @State private var height: CGFloat = 0
    /// Rows hidden above and below, so a list cut at a row's edge fades
    /// there and reads as one with more.
    @State private var more: (above: Bool, below: Bool) = (false, false)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onScrollGeometryChange(for: [Bool].self) { geometry in
            [geometry.contentOffset.y > 1,
             geometry.contentOffset.y + geometry.containerSize.height < geometry.contentSize.height - 1]
        } action: { _, new in
            more = (new[0], new[1])
        }
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(more.above ? 0 : 1), .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: 24)
                Rectangle()
                LinearGradient(colors: [.black, .black.opacity(more.below ? 0 : 1)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 24)
            }
        }
        #if DEBUG
        // --scrolled starts it at its end, for --snapshot.
        .defaultScrollAnchor(CommandLine.arguments.contains("--scrolled") ? .bottom : nil)
        #endif
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height } action: { _, new in height = new }
        .frame(height: min(max(height, 1), maxHeight))
    }
}

/// The + and − under a list, at AppKit's own small size.
struct PlusMinus: View {
    let add: () -> Void
    let remove: () -> Void
    let canRemove: Bool

    var body: some View {
        HStack(spacing: 2) {
            Button(action: add) { Image(systemName: "plus").frame(width: 16, height: 16) }
                .help("Add")
            Button(action: remove) { Image(systemName: "minus").frame(width: 16, height: 16) }
                .help("Remove")
                .disabled(!canRemove)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }
}

/// `~/projects` rather than `/Users/…/projects`.
func abbreviated(_ url: URL) -> String {
    WelcomeView.abbreviated(url)
}

func count(_ n: Int, _ noun: String) -> String {
    "\(n) \(noun)\(n == 1 ? "" : "s")"
}

extension KeepInFront {
    var title: String {
        switch self {
        case .never: "Never"
        case .whenDocked: "When docked"
        case .always: "Always"
        }
    }
}

extension ClearFinished {
    var title: String {
        switch self {
        case .fiveMinutes: "After 5 minutes"
        case .fifteenMinutes: "After 15 minutes"
        case .nextDay: "The next day"
        }
    }
}
