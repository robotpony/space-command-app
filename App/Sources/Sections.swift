import SpaceCommandCore
import SwiftUI

/// A group of sections on a card: a project, an unlinked tag, a vault or a
/// site. Sections are divided by hairlines.
struct GroupCard<Header: View, Content: View>: View {
    @ViewBuilder var header: () -> Header
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) { header() }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
            Group(subviews: content()) { sections in
                ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                    if index > 0 {
                        Rectangle().fill(Palette.edge).frame(height: 1)
                    }
                    section
                        .padding(EdgeInsets(top: index > 0 ? 8 : 2, leading: 12, bottom: 10, trailing: 12))
                }
            }
        }
        .background(Palette.surface, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.edge))
    }
}

/// A project's name with its health dot, for a group card's header.
struct GroupName: View {
    let name: String
    var health: Color?

    var body: some View {
        if let health {
            Circle().fill(health).frame(width: 7, height: 7)
        }
        Text(name)
            .font(Typeface.ui(13, weight: .semibold))
            .foregroundStyle(Palette.text)
            .lineLimit(1)
    }
}

/// A section: its heading, then its rows.
struct ItemSection<Rows: View>: View {
    let title: String
    var source: String?
    var done = false
    var onOpenSource: (() -> Void)?
    @ViewBuilder var rows: () -> Rows

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            SectionHeading(title: title, source: source, done: done, onOpenSource: onOpenSource)
                .padding(.bottom, 2)
            rows()
        }
    }
}

/// A section's title with its source file trailing in mono. A tagged heading
/// is a label, not an item: its tags show as chips, and it strikes through
/// once all its items are done. Clicking the file opens it.
struct SectionHeading: View {
    /// As written, tags included: `Theme refresh #p1`.
    let title: String
    var source: String?
    var done = false
    var onOpenSource: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            TaggedText(text: title, done: done, size: 11.5, weight: .semibold, dim: true)
                .layoutPriority(1)
            if let source {
                Spacer(minLength: 0)
                SourceLink(path: source, open: onOpenSource)
            }
        }
    }
}

/// A file name in mono, Faint, that opens the file. Long paths lose their
/// middle, so the file name stays.
struct SourceLink: View {
    let path: String
    var open: (() -> Void)?
    @State private var hovering = false

    var body: some View {
        Text(path)
            .font(Typeface.mono(10.5))
            .foregroundStyle(hovering && open != nil ? Palette.dim : Palette.faint)
            .lineLimit(1)
            .truncationMode(.middle)
            .onHover { hovering = $0 }
            .onTapGesture { open?() }
            .help(path)
    }
}
