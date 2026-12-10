import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

private struct DetailKey: Equatable {
    var modified: Date?
    var built: Int
}

/// A post's detail, as its own Posts scope (docs/design/posts.md, A post's
/// detail, questions 35–38): a raised card with its state and links, folded
/// to one line, then its tasks by section, each section's → opening the post
/// at its heading, then Focus, Open and Publish. ‹ in the header goes back.
struct PostDetail: View {
    let post: Post
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    @State private var outline: HugoContent.Outline?
    @State private var live: URL?
    @State private var liveDraft = false

    var body: some View {
        let search = SearchQuery(state.query)
        let tasks = posts.tasks(in: post).filter { search.isEmpty || search.matches([$0.item.displayText, $0.item.section ?? ""]) }
        let open = posts.openTasks(in: post)
        VStack(alignment: .leading, spacing: 12) {
            PostSummaryCard(post: post, site: site, posts: posts, state: state, outline: outline, live: live, liveDraft: liveDraft)
            tasksCard(tasks, open: open, searching: !search.isEmpty)
            if let refusal = posts.refusal, refusal.file == post.file {
                RefusalLine(text: refusal.text, open: { posts.open($0) })
            }
            choices(open: open)
                .padding(.horizontal, 12)
        }
        .environment(\.search, search)
        // Again on each save, as the tasks follow the index, and when the
        // site's public/ changes, for its live draft.
        .task(id: DetailKey(modified: post.modified, built: posts.builtChanges(of: site))) {
            outline = posts.outline(of: post)
            live = posts.liveURL(of: post, in: site)
            liveDraft = post.isDraft && posts.isBuilt(post, in: site)
        }
    }

    /// "Tasks · N open" with its +, then the tasks by section in file order.
    private func tasksCard(_ tasks: [IndexedItem], open: Int, searching: Bool) -> some View {
        GroupCard {
            Text("Tasks")
                .font(Typeface.body(.semibold))
                .foregroundStyle(Palette.text)
            Text("\(open) open")
                .font(Typeface.meta())
                .foregroundStyle(Palette.faint)
                .monospacedDigit()
            Spacer(minLength: 0)
            AddTaskButton(group: post.title, open: posts.addingTask == post.file) {
                posts.addingTask = posts.addingTask == post.file ? nil : post.file
            }
        } lead: {
            if posts.addingTask == post.file {
                PostTaskRow(post: post, posts: posts)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)
            }
        } content: {
            if tasks.isEmpty {
                Text(searching ? "No matching tasks." : "No tasks in this post.")
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.faint)
            }
            ForEach(Self.sections(tasks), id: \.title) { section in
                let line = section.title == nil ? 1 : outline?.line(of: section.title!).map { $0 + 1 }
                ItemSection(title: section.title ?? "Top of the post",
                            source: line.map { "\(Self.fileName(post.file)):\($0)" },
                            onOpenSource: line.map { line in { posts.open(post.file, line: line) } }) {
                    ForEach(section.tasks, id: \.rowID) { task in
                        PostTaskLine(task: task, posts: posts, withSection: false)
                    }
                }
            }
        }
    }

    /// Focus, Edit and Publish, as the expanded row has them less Preview,
    /// which is on the card's deck. Publish with tasks open, or on the focus, asks
    /// first (questions 16 and 42).
    @ViewBuilder
    private func choices(open: Int) -> some View {
        let focus = posts.isFocus(post.file)
        if posts.publishAsking == post.file {
            PublishWarning(post: post, posts: posts, open: open, focus: focus)
        } else {
            ChoiceRow(choices: (post.isDraft ? [Choice(title: focus ? "Focused" : "Focus", action: { posts.toggleFocus(post.file) },
                                                       help: focus ? "Remove Focus (F)" : "Make this post the focus (F)")] : [])
                + [Choice(title: "Edit", help: "Open the post in its editor") { posts.open(post.file) }]
                + (post.isDraft ? [Choice(title: "Publish") { posts.askToPublish(post) }] : live.map { url in [Choice(title: "View on site") { NSWorkspace.shared.open(url) }] } ?? []),
                      hasPrimary: post.isDraft || live != nil)
        }
    }

    /// Tasks by their section, in the order the file has them.
    static func sections(_ tasks: [IndexedItem]) -> [(title: String?, tasks: [IndexedItem])] {
        var sections: [(title: String?, tasks: [IndexedItem])] = []
        for task in tasks {
            if let at = sections.firstIndex(where: { $0.title == task.item.section }) {
                sections[at].tasks.append(task)
            } else {
                sections.append((task.item.section, [task]))
            }
        }
        return sections
    }

    static func fileName(_ file: RootPath) -> String {
        (file.path as NSString).lastPathComponent
    }
}

/// The post's state and links on a raised card, as a project's health card
/// leads its scope. Folded by default to one line (the user, 2026-10-23):
/// the state, the date and how many tasks are done, with a bar. A click
/// opens its rows. Preview's deck sits at the title's right, outside the
/// click, its port opening this post's page (the user, playtest).
private struct PostSummaryCard: View {
    let post: Post
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    let outline: HugoContent.Outline?
    let live: URL?
    /// A draft whose page is built in `public/`: "Live draft".
    let liveDraft: Bool
    @Environment(\.friendlyDate) private var dates
    /// Folded; `--unfold` starts it open, for `--snapshot`.
    @State private var open = TaggedText.unfolds
    @State private var hovering = false
    /// The front matter the other rows don't show, as label and value (`PostFields`).
    @State private var fields: [(label: String, value: String)] = []

    var body: some View {
        let counts = posts.taskCounts(in: post)
        VStack(alignment: .leading, spacing: 8) {
            // The title in full, as the header cuts it to one line, wrapping
            // beside the deck, never under it.
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(post.title)
                    .font(Typeface.body(.semibold))
                    .foregroundStyle(Palette.text)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if site.system.builds { PreviewDeck(site: site, posts: posts, asks: true, pagePath: post.pagePath) }
            }
            PreviewNote(site: site, posts: posts, state: state, inset: false)
            foldLine(counts)
            if open {
                rows(counts)
                    .padding(.leading, 20)
                    .transition(Motion.reveal)
            }
        }
        .padding(12)
        .background(Palette.raised, in: .rect(cornerRadius: 12))
        .task(id: post.modified) { fields = PostFields.of(post, in: site, posts: posts) }
    }

    /// The chevron, the summary and its bar: a click folds or opens the rows.
    private func foldLine(_ counts: (done: Int, total: Int)) -> some View {
        HStack(spacing: 8) {
            Chevron()
                .stroke(hovering ? Palette.text : Palette.dim, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                .rotationEffect(.degrees(open ? 0 : -90))
                .frame(width: 12, height: 12)
            Text(summary(counts))
                .font(Typeface.prose())
                .foregroundStyle(Palette.text)
                .monospacedDigit()
                .lineLimit(1)
            if counts.total > 0 {
                ProgressBar(fraction: Double(counts.done) / Double(counts.total))
                    .frame(maxWidth: 60)
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .onTapGesture { withAnimation(Motion.open) { open.toggle() } }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(summary(counts))
        .accessibilityHint(open ? "Folds the post's details" : "Shows the post's details")
        .accessibilityAddTraits(.isButton)
    }

    private var stateName: String { liveDraft ? "Live draft" : post.isDraft ? "Draft" : "Published" }

    /// "Draft · Nov 24th · 3 of 7 done".
    private func summary(_ counts: (done: Int, total: Int)) -> String {
        [stateName,
         post.date.map { dates.absolute($0, withYear: !Calendar.current.isDate($0, equalTo: .now, toGranularity: .year)) },
         counts.total > 0 ? "\(counts.done) of \(counts.total) done" : nil]
            .compactMap(\.self).joined(separator: " · ")
    }

    /// State, Working on, Tasks, Words, the rest of the front matter, Site
    /// and File (question 37).
    private func rows(_ counts: (done: Int, total: Int)) -> some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 6) {
            row("State") {
                Text([stateName, post.date.map { dates.absolute($0) }, post.section]
                    .compactMap(\.self).joined(separator: " · "))
                    .foregroundStyle(Palette.text)
            }
            if let note = post.note {
                row("Working on") {
                    Text(note)
                        .italic()
                        .foregroundStyle(Palette.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if counts.total > 0 {
                row("Tasks") {
                    Text("\(counts.done) of \(counts.total) done")
                        .foregroundStyle(Palette.text)
                        .monospacedDigit()
                }
            }
            if let outline {
                row("Words") {
                    Text("\(outline.words.formatted()) · \(outline.sections) \(outline.sections == 1 ? "section" : "sections")")
                        .foregroundStyle(Palette.text)
                        .monospacedDigit()
                }
            }
            ForEach(fields, id: \.label) { field in
                row(field.label) {
                    Text(field.value)
                        .foregroundStyle(Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
            if let live {
                row("Site") {
                    LinkButton(title: "View on site", help: "Open \(live.absoluteString)") { NSWorkspace.shared.open(live) }
                }
            }
            row("File") {
                // The path is the control (question 204).
                PathLink(title: post.file.path, help: "Show in Finder") {
                    if let url = posts.url(of: post.file) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                }
            }
        }
        .font(Typeface.prose())
    }

    private func row(_ label: String, @ViewBuilder value: () -> some View) -> some View {
        GridRow {
            Text(label)
                .font(Typeface.meta())
                .foregroundStyle(Palette.faint)
                .gridColumnAlignment(.leading)
            value()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A path or address that's its own control (docs/design/posts.md, Site
/// info, line by line, 200): in Text, a faint underline under the pointer,
/// and a tooltip naming what a click does. In mono unless it's an address.
struct PathLink: View {
    let title: String
    let help: String
    var mono = true
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(mono ? Typeface.code(byMeta: true) : Typeface.prose())
                .foregroundStyle(Palette.text)
                .underline(hovering, color: Palette.faint)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel("\(title). \(help.components(separatedBy: "\n").first ?? help)")
    }
}

/// A small icon that does one thing, at the affordance floor: 13 pt in Dim,
/// a 24 pt hit area, and its name as tooltip and label (Show Log, Site Settings).
struct IconButton: View {
    let symbol: String
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .foregroundStyle(hovering ? Palette.text : Palette.dim)
                .frame(width: 24, height: 24)
                .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.vertical, -6)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

/// A link in Sage, underlined under the pointer; in mono for a file name.
struct LinkButton: View {
    let title: String
    let help: String
    var mono = false
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(mono ? Typeface.code(byMeta: true) : Typeface.prose(.medium))
                .foregroundStyle(Palette.sage)
                .underline(hovering, color: Palette.sage.opacity(0.5))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { hovering = $0 }
        .help(help)
    }
}
