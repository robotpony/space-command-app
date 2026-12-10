import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// A post: a Sage ring for a draft (its lower half filled when it's
/// live), a filled Oak dot once published, then its title over
/// `section (3 days ago)`, or a draft's `working_on:` note. A click opens
/// its detail, where Focus, Edit, Preview and Publish or View on site are
/// (0.162.0: the row no longer expands in place); a double-click opens it
/// in its editor. The rest is in the right-click menu.
struct BuiltKey: Equatable {
    var modified: Date?
    /// The site's `public/` changed: a live draft may have come or gone.
    var built: Int
}

struct PostRow: View {
    let post: Post
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    /// Off under a year heading, which already says it.
    var withYear: Bool
    @Environment(\.friendlyDate) private var dates
    @Environment(\.search) private var search
    @State private var hovering = false
    /// A draft whose page is built in `public/`.
    @State private var liveDraft = false

    var body: some View {
        let open = posts.openTasks(in: post)
        let focus = posts.isFocus(post.file)
        VStack(alignment: .leading, spacing: 4) {
            header(open: open, focus: focus)
                // Picking a focus: a draft, as its right-click's Focus.
                .picksFocus(post.isDraft && !focus ? { posts.toggleFocus(post.file) } : nil)
                .padding(.vertical, 5)
                .padding(.horizontal, 4)
                .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 7))
                .onHover { hovering = $0 }
                .task(id: BuiltKey(modified: post.modified, built: posts.builtChanges(of: site))) {
                    liveDraft = post.isDraft && posts.isBuilt(post, in: site)
                }
            if let refusal = posts.refusal, refusal.file == post.file {
                RefusalLine(text: refusal.text, open: { posts.open($0) })
            }
        }
    }

    /// The mark, the title with its counts, and the note or date. A click
    /// opens the post's detail.
    private func header(open: Int, focus: Bool) -> some View {
        HStack(alignment: .top, spacing: 8) {
            PostMark(draft: post.isDraft, live: liveDraft)
                .frame(width: 18, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(post.title, marking: search)
                        .textRenderer(ChipRenderer())
                        .font(Typeface.body(.medium))
                        .foregroundStyle(Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    // A draft's open tasks, and the focus, at a glance.
                    if post.isDraft, open > 0 {
                        PostCount(text: "☐ \(open)", colour: Palette.dim, fill: Palette.overlay)
                            .accessibilityLabel("\(open) open \(open == 1 ? "task" : "tasks")")
                    }
                    if focus {
                        PostCount(text: "focus", colour: Palette.leaf, fill: Palette.leaf.opacity(0.14))
                    }
                }
                // Prose is read; metadata is scanned (docs/design/README.md).
                if let note = post.note {
                    Text(note, marking: search)
                        .textRenderer(ChipRenderer())
                        .font(Typeface.prose())
                        .foregroundStyle(Palette.dim)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let meta {
                    Text(meta, marking: search)
                        .textRenderer(ChipRenderer())
                        .font(Typeface.meta())
                        .foregroundStyle(Palette.faint)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(.rect)
        // One click opens the detail at once; a double-click's second
        // opens the editor too, leaving the detail behind it.
        .onTapGesture { posts.enter(post, state: state) }
        .simultaneousGesture(TapGesture(count: 2).onEnded { posts.open(post.file) })
        .contextMenu {
            Button(post.isDraft ? "Publish" : "Unpublish") {
                // An ask before Publish (open tasks, or the focus) is in the detail's foot.
                if post.isDraft, open > 0 || focus { posts.enter(post, state: state) }
                withAnimation(Motion.open) { posts.askToPublish(post) }
            }
            if post.isDraft {
                Button(focus ? "Remove Focus" : "Focus") { posts.toggleFocus(post.file) }
            }
            Divider()
            Button("Edit") { posts.open(post.file) }
            if site.system.builds { Button("Preview") { posts.preview(post, in: site) } }
            // When the page is built, as the detail's View on site.
            if let live = posts.liveURL(of: post, in: site) {
                Button("View on site") { NSWorkspace.shared.open(live) }
            }
            if let url = posts.url(of: post.file) {
                OpenWithMenu(url: url, opener: posts.opener)
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            }
            Divider()
            // Its title and link: the live address once published, its path while a draft.
            Button("Copy") { posts.copy(post, in: site) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(liveDraft ? "Live draft" : post.isDraft ? "Draft" : "Published"): \(post.title)")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens the post")
    }

    /// `section (date)`, for a post without a note.
    private var meta: String? {
        let date = post.date.map { dates.string(for: $0, withYear: withYear) }
        switch (post.section, date) {
        case let (section?, date?): return "\(section) (\(date))"
        case let (section?, nil): return section
        case let (nil, date?): return date
        default: return nil
        }
    }
}

/// "☐ 3" or "focus" beside a post's title: Typeface.meta on a soft fill.
struct PostCount: View {
    let text: String
    let colour: Color
    let fill: Color

    var body: some View {
        Text(text)
            .font(Typeface.meta(.medium))
            .monospacedDigit()
            .foregroundStyle(colour)
            .padding(.horizontal, 5)
            .background(fill, in: .rect(cornerRadius: 4))
            .fixedSize()
    }
}

/// One of a post's tasks: its box ticks it, as on Tasks; its words, cut to
/// two lines, open the post at its line, with its `##` section and line
/// under them in Faint ("Show the work · line 65").
struct PostTaskLine: View {
    let task: IndexedItem
    let posts: PostsController
    /// Off under its section's heading, in the post's detail: the line only.
    var withSection = true

    var body: some View {
        let key = TaskList.Key(task)
        // Drawn in its ticked state from the tick, as every tick is.
        let task = posts.tasks.drawn(self.task)
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top, spacing: 8) {
                ItemMarker(kind: task.item.kind, done: task.item.isDone, onToggle: { posts.tasks.tickInPlace(self.task) })
                    .frame(width: 18, alignment: .leading)
                    .environment(\.refused, posts.tasks.refusal?.key == key)
                Button {
                    posts.tasks.open(task)
                } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        TaggedText(text: task.item.displayText, done: task.item.isDone, dim: task.item.isSnoozed, lineLimit: 2)
                        Text(withSection ? "\(task.item.section ?? "Top of the post") · line \(task.item.lineNumber)" : "line \(task.item.lineNumber)")
                            .font(Typeface.meta())
                            .foregroundStyle(Palette.faint)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help("Open at line \(task.item.lineNumber)")
            }
            if let refusal = posts.tasks.refusal, refusal.key == key {
                Text(refusal.text.message)
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.terracotta)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 26)
            }
        }
    }
}

/// A new task on a post, in the edit card: "New task in <post> › Top of
/// the post ▾" or a `##` section, which the task joins the end of. Return
/// adds it and closes the card, ⌘Return adds it and starts the next, Esc
/// cancels.
struct PostTaskRow: View {
    let post: Post
    let posts: PostsController
    @State private var text = ""
    @State private var placement = NewTask.PostPlacement.top
    @State private var sections: [String] = []
    @State private var refusal: RefusalText?
    @State private var focus = 0

    var body: some View {
        EditCard(action: "New task in", destination: Text("\(post.title) › \(label(placement, long: true))"),
                 choose: sections.isEmpty ? nil : { placementMenu().popUp(below: $0) },
                 note: Text(placement == .top ? "Goes at the top of the post, after its front matter." : "Goes at the end of \(label(placement, long: true))."),
                 verb: "Add Task", verbHelp: "Add Task (Return); ⌘Return adds another",
                 canSubmit: NewTask.line(text) != nil, refusal: refusal?.message,
                 cancel: { posts.addingTask = nil }, submit: { submit(again: false) },
                 field: AnyView(CardField(text: $text, placeholder: "New task", focus: focus, label: "New task in \(post.title)",
                                          onSubmit: submit, onCancel: { posts.addingTask = nil })
                     .onChange(of: text) { refusal = nil }))
            .onAppear { sections = posts.sections(of: post.file) }
    }

    private func placementMenu() -> NSMenu {
        let menu = NSMenu()
        for option in [NewTask.PostPlacement.top] + sections.map({ .section($0) }) {
            let item = ClosureMenuItem(title: label(option, long: true)) {
                placement = option
                focus += 1
            }
            item.state = option == placement ? .on : .off
            menu.addItem(item)
        }
        return menu
    }

    private func label(_ placement: NewTask.PostPlacement, long: Bool) -> String {
        switch placement {
        case .top: long ? "Top of the post" : "Top"
        case .section(let name): name
        }
    }

    private func submit(again: Bool) {
        let typed = text
        Task {
            if let refused = await posts.addTask(typed, to: post.file, at: placement) {
                refusal = refused
            } else if again {
                text = ""
            } else {
                posts.addingTask = nil
                return
            }
            focus += 1
        }
    }
}


/// The filter bar's marks, in colour: a draft is a Sage ring, not out yet,
/// as an idea's ring is; a live draft, built in `public/` but still a
/// draft, the ring with its lower half filled, part way to published; a
/// published post a filled Oak dot. The same symbols and weight as the bar,
/// so the two read as one set.
struct PostMark: View {
    let draft: Bool
    var live = false

    var body: some View {
        Image(systemName: !draft ? "circle.fill" : live ? "circle.bottomhalf.filled" : "circle")
            .font(.system(size: Typeface.scaled(12), weight: .bold))
            .foregroundStyle(draft ? Palette.sage : Palette.oak)
            .padding(.top, Typeface.scaled(2))
            .padding(.leading, 1)
    }
}
