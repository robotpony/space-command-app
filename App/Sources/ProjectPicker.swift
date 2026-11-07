import AppKit
import SpaceCommandIndex
import SwiftUI

/// One project in the picker: its name as the lists give it, the folder
/// it's under, how deep it's nested, what kind it is, and whether Quiet
/// Mode folds it.
struct PickerEntry: Identifiable, Equatable {
    var ref: RootPath
    var name: String
    /// A renamed project's folder name and earlier names, which typing finds too.
    var otherNames: [String] = []
    var folder: String
    var depth = 0
    /// "repo", "vault", "site", or "folder" for one you marked.
    var kind: String
    var quiet = false
    /// Indented, its path under its parent ("cdn" under w42, "themes/fugu"
    /// under not-a-chef); otherwise its name (question 4 of 2026-10-28).
    var short: String?
    /// Its activity, for the bars on its row.
    var span: ActivitySpan?
    var id: RootPath { ref }
}

/// The title's popover: a filter field, All (⌥⌘1), All projects (the board),
/// Today (the projects All today lists, in its order), then each folder's projects with their kind, quiet ones folded at
/// the foot of their folder (docs/design/panel.md, A project picker, All
/// projects is a picker row; questions 52–55, 64, 137). Typing filters; ↑ and
/// ↓ move, Return picks, Esc closes.
struct ProjectPicker: View {
    /// How many projects the Today section lists.
    static let todayCount = 5
    let state: PanelState
    /// Drawn for `--scope-menu`, without the field and scroll view an
    /// offscreen render can't draw.
    var still = false
    @State private var query = ""
    @State private var selected = 0
    @State private var quietOpen: Set<String> = []
    @FocusState private var typing: Bool

    /// A row: All, the board, or a project.
    private struct Row: Identifiable, Equatable {
        var entry: PickerEntry?
        var board = false
        var id: String { entry.map { "\($0.ref.root)/\($0.ref.path)" } ?? (board ? "board" : "all") }
    }

    var body: some View {
        let entries = state.pickerEntries()
        let today = todayEntries(entries)
        let rows = rows(entries, today: today)
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if still {
                    Text("Find a project")
                        .font(.system(size: 13))
                        .foregroundStyle(Palette.faint)
                        .padding(.horizontal, 7)
                        .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                        .background(Palette.surface, in: .rect(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Palette.edge))
                } else {
                    TextField("Find a project", text: $query)
                        .textFieldStyle(.roundedBorder)
                        .focused($typing)
                        .onSubmit { if rows.indices.contains(selected) { choose(rows[selected]) } }
                        .onKeyPress(.downArrow) { selected = min(selected + 1, rows.count - 1); return .handled }
                        .onKeyPress(.upArrow) { selected = max(selected - 1, 0); return .handled }
                        .onChange(of: query) { selected = 0 }
                }
            }
            .padding(10)
            Rectangle().fill(Palette.edge).frame(height: 1)
            if still {
                VStack(alignment: .leading, spacing: 0) {
                    list(rows, entries: entries, today: today)
                }
                .padding(.vertical, 6)
            } else {
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        list(rows, entries: entries, today: today)
                    }
                    .padding(.vertical, 6)
                }
                .scrollIndicators(.automatic)
                .onChange(of: selected) { if rows.indices.contains(selected) { scroller.scrollTo(rows[selected].id) } }
            }
            .frame(maxHeight: 420)
            }
        }
        .frame(width: 300)
        .fixedSize(horizontal: false, vertical: true)
        .background(Palette.base)
        .onAppear { typing = true }
    }

    /// What Return and the arrows step through: with a filter, All when it
    /// matches, then each match, then the board when it matches, so "proj"
    /// picks a project rather than the board; without, All, the board, Today,
    /// then the folders' projects in view.
    private func rows(_ entries: [PickerEntry], today: [PickerEntry]) -> [Row] {
        let words = query.lowercased().split(separator: " ").map(String.init)
        if !words.isEmpty {
            let matches = entries.filter { entry in words.allSatisfy { word in
                entry.name.lowercased().contains(word) || entry.otherNames.contains { $0.lowercased().contains(word) }
            } }
            let all = state.tab.allTitle.lowercased()
            let board = PanelState.allProjects.lowercased()
            return (words.allSatisfy { all.contains($0) } ? [Row()] : []) + matches.map { Row(entry: $0) }
                + (words.allSatisfy { board.contains($0) } ? [Row(board: true)] : [])
        }
        let rest = entries.filter { entry in !today.contains(entry) && (!entry.quiet || quietOpen.contains(entry.folder)) }
        return [Row(), Row(board: true)] + today.map { Row(entry: $0) } + rest.map { Row(entry: $0) }
    }

    /// The projects All today lists, in its order, but the one picked now;
    /// tag groups and loose folders aren't entries, so they drop out.
    private func todayEntries(_ entries: [PickerEntry]) -> [PickerEntry] {
        let current = state.onBoard ? nil : state.pick
        let refs = state.todayProjects().filter { $0 != current }
        return Array(refs.compactMap { ref in entries.first { $0.ref == ref } }.prefix(Self.todayCount))
    }

    @ViewBuilder private func list(_ rows: [Row], entries: [PickerEntry], today: [PickerEntry]) -> some View {
        if !query.isEmpty {
            ForEach(rows) { row in line(row, at: rows.firstIndex(of: row) ?? 0, showsFolder: true) }
            if rows.isEmpty {
                Text("No project matches.")
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.faint)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
            }
        } else {
            line(Row(), at: 0)
            line(Row(board: true), at: 1)
            if !today.isEmpty {
                heading("Today")
                ForEach(today) { entry in line(Row(entry: entry), at: rows.firstIndex(of: Row(entry: entry)) ?? 0, flat: true) }
            }
            let rest = entries.filter { !today.contains($0) }
            ForEach(folders(rest), id: \.self) { folder in
                let inFolder = rest.filter { $0.folder == folder }
                // A folder that's a project leads with its own row, so it
                // needs no heading (questions 2–3 of 2026-10-28).
                if !entries.contains(where: { $0.folder == folder && $0.ref.path.isEmpty }) {
                    heading(folder)
                }
                ForEach(inFolder.filter { !$0.quiet }) { entry in
                    line(Row(entry: entry), at: rows.firstIndex(of: Row(entry: entry)) ?? 0)
                }
                let quiet = inFolder.filter(\.quiet)
                if !quiet.isEmpty {
                    QuietLine(count: quiet.count, open: quietOpen.contains(folder)) {
                        if quietOpen.contains(folder) { quietOpen.remove(folder) } else { quietOpen.insert(folder) }
                    }
                    if quietOpen.contains(folder) {
                        ForEach(quiet) { entry in line(Row(entry: entry), at: rows.firstIndex(of: Row(entry: entry)) ?? 0) }
                    }
                }
            }
        }
    }

    /// The folders, in the order their projects come.
    private func folders(_ entries: [PickerEntry]) -> [String] {
        var seen: [String] = []
        for entry in entries where !seen.contains(entry.folder) { seen.append(entry.folder) }
        return seen
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(Typeface.meta(.semibold))
            .foregroundStyle(Palette.faint)
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 3)
    }

    private func line(_ row: Row, at index: Int, flat: Bool = false, showsFolder: Bool = false) -> some View {
        let entry = row.entry
        let current = row.board ? state.onBoard
            : entry?.ref == state.pick && (entry != nil || state.pickName == nil) && !state.onBoard
        // Search and Today list a project by its full name; in its group, an
        // indented one by its path under its parent.
        let name = entry.map { flat || showsFolder || $0.depth == 0 ? $0.name : $0.short ?? $0.name }
            ?? (row.board ? PanelState.allProjects : state.tab.allTitle)
        return PickerLine(name: name, detail: entry.map { showsFolder ? $0.folder : "" } ?? (row.board ? "" : "⌥⌘1"),
                          span: entry?.span, image: entry.flatMap { state.scopeImage($0.name) }, depth: flat ? 0 : entry?.depth ?? 0,
                          current: current, selected: index == selected) {
            choose(row)
        }
        .id(row.id)
    }

    private func choose(_ row: Row) {
        // The board lives on Today, so this row alone also changes the tab
        // (question 137).
        if row.board { state.setScope(PanelState.allProjects) } else { state.pick(row.entry?.ref) }
        state.pickerOpen = false
    }
}

/// A picker line: the health dot (a faint ring without one), or a ✓ in
/// its place on the one picked; the name; its folder in Faint while
/// searching (All: its shortcut); and its activity bars. No kind: the
/// project's card has it (T198).
private struct PickerLine: View {
    let name: String
    let detail: String
    var span: ActivitySpan?
    let image: NSImage?
    let depth: Int
    let current: Bool
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false


    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                // The ✓ on the dot's place, where the eye starts the row
                // ("checks on left are more seen", the user, T198).
                Group {
                    if current {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Palette.sage)
                    } else if let image {
                        Image(nsImage: image)
                    } else {
                        Circle().strokeBorder(Palette.faint, lineWidth: 1).frame(width: 6, height: 6)
                    }
                }
                .frame(width: 12, height: 12)
                Text(name)
                    .font(Typeface.body(current ? .semibold : .regular))
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                Spacer(minLength: 8)
                if !detail.isEmpty {
                    Text(detail)
                        .font(Typeface.meta())
                        .foregroundStyle(Palette.faint)
                        .lineLimit(1)
                }
                // One trailing column, the bars' width, on every row, so
                // every row's bars end at one edge (T198).
                Group {
                    if let span, !span.slots.isEmpty { ActivityBars(span: span, fillsEmpty: true) }
                }
                .frame(width: ActivityBars.width, alignment: .trailing)
            }
            .padding(.leading, 12 + CGFloat(min(depth, 4)) * 14)
            .padding(.trailing, 12)
            .frame(minHeight: 26)
            .background(selected || hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 6))
            .padding(.horizontal, 4)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(name)
        .accessibilityValue(detail)
        .accessibilityAddTraits(current ? .isSelected : [])
    }
}

/// "Quiet (N)" at the foot of a folder's projects: a click shows them.
private struct QuietLine: View {
    let count: Int
    let open: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 6) {
                Chevron()
                    .stroke(Palette.dim, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    .rotationEffect(.degrees(open ? 0 : -90))
                    .frame(width: 10, height: 10)
                Text("Quiet (\(count))")
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.dim)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 24)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(open ? "Fold the quiet projects" : "Show the quiet projects")
    }
}
