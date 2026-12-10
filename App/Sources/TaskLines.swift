import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The Tasks list as lines, for one lazy stack: Quiet's and the budget's
/// folds, then each group's header, its sections' headings and rows, and
/// its "N more", in the order `GroupCard` drew them.
struct TaskLines {
    /// Lines laid out at first, and how many more each time the end nears.
    static let first = 80
    static let step = 200

    /// A line's identity, hashed once when it's made: the lazy stack hashes
    /// every line's id on each change, and these hold paths and group names.
    struct ID: Hashable {
        private enum Of: Hashable {
            case quiet, budget
            case header(String)
            case section(String, String)
            case row(TasksController.Row)
            case more(String)
            case snoozed(String)
        }

        private let of: Of
        private let hash: Int

        private init(_ of: Of) {
            self.of = of
            hash = of.hashValue
        }

        static let quiet = ID(.quiet)
        static let budget = ID(.budget)
        static func header(_ group: String) -> ID { ID(.header(group)) }
        static func section(_ group: String, _ section: String) -> ID { ID(.section(group, section)) }
        static func row(_ row: TasksController.Row) -> ID { ID(.row(row)) }
        static func more(_ group: String) -> ID { ID(.more(group)) }
        static func snoozed(_ group: String) -> ID { ID(.snoozed(group)) }

        static func == (a: ID, b: ID) -> Bool { a.hash == b.hash && a.of == b.of }
        func hash(into hasher: inout Hasher) { hasher.combine(hash) }
    }

    enum Kind {
        case quiet, budget
        case header(TaskList.Group)
        /// A section's heading, and its index in the group.
        case section(TaskList.Group, TaskList.Section, Int)
        case row(TaskList.Group, TaskList.Section, IndexedItem)
        case more(TaskList.Group)
        /// What's snoozed as a whole, in a project's scope (question 92).
        case snoozed(TaskList.Group)
    }

    struct Line: Identifiable {
        let id: ID
        let kind: Kind
        var isFirst = false
        /// A fold or a group's header, with the list's spacing above it.
        var leadsGroup = false
        /// The last line of its section: the section's bottom margin.
        var endsSection = false
        /// The last line of its group: the card's bottom edge.
        var endsGroup = false
    }

    private(set) var lines: [Line] = []

    init(_ list: TaskList) {
        for group in list.groups {
            if group.id == list.firstQuietGroup { lines.append(Line(id: .quiet, kind: .quiet, leadsGroup: true)) }
            if group.id == list.firstFoldedGroup { lines.append(Line(id: .budget, kind: .budget, leadsGroup: true)) }
            lines.append(Line(id: .header(group.id), kind: .header(group), leadsGroup: true))
            for (index, section) in group.sections.enumerated() {
                let listed = section.phases == nil ? section.rows : []
                lines.append(Line(id: .section(group.id, section.id), kind: .section(group, section, index),
                                  endsSection: listed.isEmpty))
                for item in listed {
                    lines.append(Line(id: .row(TasksController.Row(item, in: group)), kind: .row(group, section, item)))
                }
                lines[lines.count - 1].endsSection = true
            }
            if !group.snoozed.isEmpty { lines.append(Line(id: .snoozed(group.id), kind: .snoozed(group))) }
            if group.held > 0 { lines.append(Line(id: .more(group.id), kind: .more(group))) }
            lines[lines.count - 1].endsGroup = true
        }
        // Folded, the Quiet line ends the list.
        if list.quietGroups > 0, list.firstQuietGroup == nil { lines.append(Line(id: .quiet, kind: .quiet, leadsGroup: true)) }
        if !list.foldedGroups.isEmpty, list.firstFoldedGroup == nil {
            lines.append(Line(id: .budget, kind: .budget, leadsGroup: true))
        }
        if !lines.isEmpty { lines[0].isFirst = true }
    }
}

/// A slice of a group's card, for a line in `TaskLines`: the card's
/// surface, its sides, and its rounded top or bottom edge on the first or
/// last line, so the lines together draw `GroupCard`'s card.
struct CardSlice: ViewModifier {
    let top: Bool
    let bottom: Bool

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface, in: UnevenRoundedRectangle(topLeadingRadius: top ? 12 : 0, bottomLeadingRadius: bottom ? 12 : 0,
                                                                    bottomTrailingRadius: bottom ? 12 : 0, topTrailingRadius: top ? 12 : 0))
            .overlay(CardEdge(top: top, bottom: bottom).stroke(Palette.edge, lineWidth: 1))
    }
}

/// The card's border for one slice: both sides, and the rounded top or
/// bottom where the slice has one, half a point in, as `strokeBorder` draws.
struct CardEdge: Shape {
    let top: Bool
    let bottom: Bool

    func path(in rect: CGRect) -> Path {
        let (x0, x1) = (rect.minX + 0.5, rect.maxX - 0.5)
        let (y0, y1) = (top ? rect.minY + 0.5 : rect.minY, bottom ? rect.maxY - 0.5 : rect.maxY)
        let r: CGFloat = 11.5
        var path = Path()
        path.move(to: CGPoint(x: x1, y: top ? y0 + r : y0))
        path.addLine(to: CGPoint(x: x1, y: bottom ? y1 - r : y1))
        if bottom {
            path.addArc(tangent1End: CGPoint(x: x1, y: y1), tangent2End: CGPoint(x: x0, y: y1), radius: r)
            path.addArc(tangent1End: CGPoint(x: x0, y: y1), tangent2End: CGPoint(x: x0, y: y0), radius: r)
        } else {
            path.move(to: CGPoint(x: x0, y: y1))
        }
        path.addLine(to: CGPoint(x: x0, y: top ? y0 + r : y0))
        if top {
            path.addArc(tangent1End: CGPoint(x: x0, y: y0), tangent2End: CGPoint(x: x1, y: y0), radius: r)
            path.addArc(tangent1End: CGPoint(x: x1, y: y0), tangent2End: CGPoint(x: x1, y: y1), radius: r)
        }
        return path
    }
}

extension View {
    func cardSlice(top: Bool = false, bottom: Bool) -> some View {
        modifier(CardSlice(top: top, bottom: bottom))
    }
}
