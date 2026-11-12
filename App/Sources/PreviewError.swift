import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The new-post row's one line when `hugo new` couldn't run: the cause, then
/// Details, which opens the popover (docs/design/posts.md, Room for the
/// error). It's one line however long the error. Preview's own errors are in
/// its drop (`PreviewDrop`).
struct HugoErrorLine: View {
    let report: HugoReport
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    @State private var open = false
    @State private var hovering = false
    /// Add as Task was picked: the card opens once the popover has gone,
    /// so it isn't left over the card and the field can take the keyboard.
    @State private var adding = false

    var body: some View {
        Button { open.toggle() } label: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(PreviewNote.styled(report.line))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Details")
                    .foregroundStyle(Palette.sage)
                    .underline(hovering, color: Palette.sage.opacity(0.5))
                    .fixedSize()
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(report.plainLine)
        .accessibilityLabel("\(report.plainLine). Details")
        .popover(isPresented: $open, arrowEdge: .bottom) {
            HugoErrorDetails(report: report, close: { open = false }, addTask: {
                adding = true
                open = false
            }, showLog: { HugoPreview.showLog(of: site.name) }, showSettings: { state.showSiteSettings(site.ref) }, openPage: { page in
                let path = site.ref.path.isEmpty ? page.path : site.ref.path + "/" + page.path
                posts.open(RootPath(root: site.ref.root, path: path), line: page.line)
            })
            .onDisappear {
                guard adding else { return }
                adding = false
                withAnimation(Motion.open) { posts.errorTask = (site.ref, report.plainLine) }
            }
        }
    }
}

/// A failed start's details: the heading with Copy, how it ended, the hint,
/// every error with its place, the original text, then what to do next. In
/// Preview's drop (`inDrop`), only what ▸ folds out: how it ended, the hint,
/// the errors, the original text and the way out, the drop having the line
/// and the buttons.
struct HugoErrorDetails: View {
    let report: HugoReport
    let close: () -> Void
    let addTask: () -> Void
    let showLog: () -> Void
    let showSettings: () -> Void
    let openPage: (HugoReport.Page) -> Void
    /// Starts with Full error open: `--unfold`, for `--snapshot`.
    var startsFull = false
    var inDrop = false
    @State private var full: Bool?

    private var clock: String {
        report.date.formatted(date: .omitted, time: .shortened)
    }

    var body: some View {
        if inDrop {
            VStack(alignment: .leading, spacing: 7) {
                Text(report.meta(clock: clock))
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.faint)
                    .monospacedDigit()
                ForEach(Array(report.hints.enumerated()), id: \.offset) { _, hint in hintBox(hint) }
                problems
                fullError
                way
            }
            .font(Typeface.prose())
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            popover
        }
    }

    @ViewBuilder private var problems: some View {
        ForEach(Array(report.problems.enumerated()), id: \.offset) { _, problem in
            VStack(alignment: .leading, spacing: 1) {
                if let place = problem.place {
                    Text(place)
                        .font(Typeface.meta(.medium))
                        .foregroundStyle(Palette.dim)
                }
                Text(PreviewNote.styled(problem.text))
                    .foregroundStyle(Palette.text)
                    .textSelection(.enabled)
            }
        }
    }

    private var popover: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(report.title)
                    .font(Typeface.prose(.semibold))
                    .foregroundStyle(Palette.text)
                Spacer(minLength: 0)
                CopyLink(text: report.copyText(clock: clock), help: "Copy a report with the site, command, Hugo version and errors")
            }
            Text(report.meta(clock: clock))
                .font(Typeface.meta())
                .foregroundStyle(Palette.faint)
                .monospacedDigit()
            ForEach(Array(report.hints.enumerated()), id: \.offset) { _, hint in hintBox(hint) }
            problems
            fullError
            HStack(spacing: 12) {
                LinkButton(title: "Add as Task", help: "Open a new task with this line. Nothing is written until you add it.", action: addTask)
                LinkButton(title: "Show Log", help: "Open the site's log in Console", action: showLog)
                way
            }
        }
        .font(Typeface.prose())
        .fixedSize(horizontal: false, vertical: true)
        .padding(12)
        .frame(width: 320, alignment: .leading)
    }

    private func hintBox(_ hint: HugoReport.Hint) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(PreviewNote.styled(hint.text))
                .foregroundStyle(Palette.text)
            if let command = hint.command {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(command)
                        .font(Typeface.code(byMeta: true))
                        .foregroundStyle(Palette.text)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    CopyLink(text: command, help: "Copy the command")
                }
            }
            if !hint.pages.isEmpty {
                HintPages(pages: hint.pages, startsFull: startsFull, open: openPage)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.overlay, in: .rect(cornerRadius: 8))
    }

    @ViewBuilder private var fullError: some View {
        let open = full ?? startsFull
        Button {
            full = !open
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .rotationEffect(.degrees(open ? 90 : 0))
                Text(report.fullLabel)
            }
            .foregroundStyle(Palette.dim)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        if open {
            let text = Text(report.full)
                .font(Typeface.code(byMeta: true))
                .foregroundStyle(Palette.dim)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
            Group {
                // An offscreen drawing leaves a scroll view blank.
                if startsFull {
                    text
                } else {
                    ScrollView { text }.frame(maxHeight: 150)
                }
            }
            .background(Palette.overlay, in: .rect(cornerRadius: 8))
        }
    }

    /// Preview Settings… when the command failed, the help when the site
    /// did, how to install Hugo when it never ran.
    @ViewBuilder private var way: some View {
        switch report.failure {
        case .command?:
            LinkButton(title: "Preview Settings…", help: "Change this site's Preview command in Settings") {
                close()
                showSettings()
            }
        case .site?:
            LinkButton(title: "Posts Help", help: "Open the help's Preview section") {
                close()
                NSWorkspace.shared.open(PreviewNote.postsHelp)
            }
        case nil:
            LinkButton(title: "Install Help", help: "How to install hugo") {
                close()
                NSWorkspace.shared.open(PreviewNote.installHelp)
            }
        }
    }
}

/// A hint's pages: the first few, then "and N more", which shows them all
/// in a short scrolling list. Copy has them all either way. Each opens at
/// the line that sets the field; nothing edits it.
private struct HintPages: View {
    let pages: [HugoReport.Page]
    /// Every page, without the scroll view an offscreen drawing leaves blank.
    let startsFull: Bool
    let open: (HugoReport.Page) -> Void
    @State private var showsAll = false
    private static let shown = 5

    var body: some View {
        if startsFull {
            list(pages)
        } else if showsAll {
            ScrollView { list(pages) }.frame(maxHeight: 140)
        } else {
            list(Array(pages.prefix(Self.shown)))
            if pages.count > Self.shown {
                LinkButton(title: "and \(pages.count - Self.shown) more", help: "Show every page") { showsAll = true }
            }
        }
    }

    private func list(_ some: [HugoReport.Page]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(some, id: \.path) { page in
                PageLink(page: page) { open(page) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PageLink: View {
    let page: HugoReport.Page
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(page.path)
                .font(Typeface.code(byMeta: true))
                .foregroundStyle(Palette.sage)
                .underline(hovering, color: Palette.sage.opacity(0.5))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Open \(page.path) at line \(page.line)")
    }
}

/// Copy, reading Copied for a moment.
private struct CopyLink: View {
    let text: String
    let help: String
    @State private var copied = false

    var body: some View {
        LinkButton(title: copied ? "Copied" : "Copy", help: help) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copied = true
            Task {
                try? await Task.sleep(for: .seconds(1.4))
                copied = false
            }
        }
    }
}

/// Add as Task, in the edit card: "New task in <project> › TODO.md ▾", the
/// error's one line to edit, then Cancel and Add Task. Nothing is written
/// until it's added.
struct HugoErrorTaskCard: View {
    let site: HugoSite
    let line: String
    let posts: PostsController
    @State private var text = ""
    @State private var file: RootPath?
    @State private var refusal: String?
    @State private var anchor = MenuAnchor()

    var body: some View {
        let files = posts.errorTaskFiles(for: site)
        let target = file ?? files.first
        let name = target.map { ($0.path as NSString).lastPathComponent } ?? ""
        let exists = target.map(posts.fileExists) ?? false
        EditCard(action: "New task in",
                 destination: Text("\(posts.projectName(of: site)) › \(Text(name).font(Typeface.code(byMeta: true)))"),
                 choose: files.count > 1 ? { menu(files, current: target).popUp(below: $0) } : nil,
                 chooseHelp: "Choose the file to add it to", anchor: anchor,
                 note: Text(exists ? "Goes at the top of \(name)." : "Makes \(name), with this task."),
                 verb: "Add Task", canSubmit: target != nil && NewTask.line(text) != nil, refusal: refusal,
                 cancel: cancel, submit: add,
                 field: AnyView(CardField(text: $text, placeholder: "Task", label: "New task from the error",
                                          onSubmit: { _ in add() }, onCancel: cancel)))
            .padding(.top, 6)
            .onAppear { text = line }
    }

    private func cancel() {
        withAnimation(Motion.open) { posts.errorTask = nil }
    }

    private func add() {
        guard let target = file ?? posts.errorTaskFiles(for: site).first else { return }
        Task {
            if let refused = await posts.addErrorTask(text, to: target) {
                refusal = refused.message
            } else {
                cancel()
            }
        }
    }

    private func menu(_ files: [RootPath], current: RootPath?) -> NSMenu {
        let menu = NSMenu()
        for candidate in files {
            let item = ClosureMenuItem(title: (candidate.path as NSString).lastPathComponent) { file = candidate }
            item.state = candidate == current ? .on : .off
            menu.addItem(item)
        }
        return menu
    }
}

extension PostsController {
    /// The project a site's errors become tasks in: the one it sits inside,
    /// or its own.
    func errorTaskProject(of site: HugoSite) -> RootPath {
        site.nestedIn ?? site.ref
    }

    func projectName(of site: HugoSite) -> String {
        guard let nested = site.nestedIn else { return site.name }
        return nested.path.isEmpty ? site.name : (nested.path as NSString).lastPathComponent
    }

    /// The project's task files that exist, the usual new-tasks file first;
    /// with none, that file, which Add Task makes.
    func errorTaskFiles(for site: HugoSite) -> [RootPath] {
        let project = errorTaskProject(of: site)
        func file(_ name: String) -> RootPath {
            RootPath(root: project.root, path: project.path.isEmpty ? name : project.path + "/" + name)
        }
        var names: [String] = []
        for name in [Preferences.shared.newTasksName, "TODO.md", "PLAN.md", "BUGS.md"] where !names.contains(name) { names.append(name) }
        let existing = names.map(file).filter(fileExists)
        return existing.isEmpty ? [file(Preferences.shared.newTasksName)] : existing
    }

    func fileExists(_ file: RootPath) -> Bool {
        url(of: file).map { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) } ?? false
    }
}

#if DEBUG
/// `--snapshot <png> --preview-details`: Preview's drop on the first shown
/// site with a server starting, running or failed, drawn on its own, its
/// chrome approximated; `--unfold` opens its details (and Full error).
@MainActor
func previewDropImage(site: HugoSite, posts: PostsController) -> NSBitmapImageRep? {
    var image: NSBitmapImageRep?
    let dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    NSApp.effectiveAppearance.performAsCurrentDrawingAppearance {
        let drop = PreviewDrop(site: site, posts: posts, close: {}, addTask: { _ in }, tryAgain: {}, settings: {},
                               startsFolded: CommandLine.arguments.contains("--unfold"))
            .environment(\.drawnOffscreen, true)
            .background(Palette.raised)
            .clipShape(.rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.primary.opacity(0.15), lineWidth: 0.5))
            .padding(1)
            .environment(\.colorScheme, dark ? .dark : .light)
        let renderer = ImageRenderer(content: drop)
        renderer.scale = NSScreen.main?.backingScaleFactor ?? 2
        image = renderer.cgImage.map { NSBitmapImageRep(cgImage: $0) }
    }
    return image
}
#endif
