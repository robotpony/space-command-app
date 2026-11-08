import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

// Projects are scopes of Tasks (docs/design/panel.md, Three tabs): All
// projects is the momentum board, and a project's scope opens with its
// health and plan progress (docs/design/projects.md).

extension TasksController {
    /// A project's health dot for the scope menu: Moss, or Amber when
    /// anything needs a look.
    func healthImage(scope name: String) -> NSImage? {
        guard let snapshot = library.snapshot,
              case .project(let ref)? = TaskList.scopes(in: snapshot).first(where: { $0.name == name })?.scope,
              let health = snapshot.health[ref] else { return nil }
        return Self.dot(TasksView.colour(TaskList.tone(health)))
    }

    private static func dot(_ colour: Color) -> NSImage {
        let image = NSImage(size: NSSize(width: 12, height: 12), flipped: false) { rect in
            NSColor(colour).setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 2.5, dy: 2.5)).fill()
            return true
        }
        return image
    }

    /// The right-click menu on a project scope's name: open it in its
    /// editor or another app, show it in the Finder, or Project Info.
    func projectMenu(scope name: String) -> NSMenu? {
        guard let snapshot = library.snapshot,
              case .project(let ref)? = TaskList.scopes(in: snapshot).first(where: { $0.name == name })?.scope,
              let root = library.url(of: ref.root) else { return nil }
        let folder = URL(filePath: library.folder(of: ref))
        let menu = NSMenu()
        // Focus first, as on the group's line (docs/design/focus.md, Focus a group).
        if isFocusProject(ref) {
            menu.addItem(ClosureMenuItem(title: "Remove Focus") { [weak self] in self?.unfocusProject(ref) })
        } else {
            menu.addItem(ClosureMenuItem(title: "Focus Project") { [weak self] in
                guard let self else { return }
                let group = list(.project(ref))?.groups.first { $0.project == ref }
                focusProject(ref, from: group?.id ?? "", behind: group?.focus)
            })
        }
        menu.addItem(.separator())
        let editor = opener.resolve(folder: folder, root: root).first?.editor
        menu.addItem(ClosureMenuItem(title: editor.map { "Open in \($0.name)" } ?? "Open") { [opener] in
            opener.open(folder: folder, root: root)
        })
        menu.addItem(opener.openWithItem(for: folder))
        menu.addItem(ClosureMenuItem(title: "Show in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([folder])
        })
        menu.addItem(.separator())
        // Its card's Project info, opened, on the project's own scope.
        menu.addItem(ClosureMenuItem(title: "Project Info") { [weak self] in
            self?.infoProject = ref
            if let self, let scope = scopeName(.project(ref)) { showScope(scope) }
        })
        // On the project's own scope, under its card.
        menu.addItem(ClosureMenuItem(title: "Rename…") { [weak self] in
            self?.startRenaming(ref, inGroup: false)
            if let self, let scope = scopeName(.project(ref)) { showScope(scope) }
        })
        // The tour goes as a whole, to the Trash, rather than as a promotion.
        if Tour.shared.isTour(ref) {
            menu.addItem(.separator())
            menu.addItem(ClosureMenuItem(title: "Remove Tour…") { Tour.shared.remove(asking: true) })
            return menu
        }
        // Only an app-side promotion: one from the folder's .spacecommand.toml is the file's.
        if snapshot.project(ref)?.canStopPromotion == true {
            menu.addItem(.separator())
            menu.addItem(ClosureMenuItem(title: "Stop Treating as Project") { [library] in library.promote(ref, false) })
        }
        return menu
    }

    /// A project's `PLAN.md`, at its top.
    func plan(of project: RootPath) -> Plan? {
        let path = project.path.isEmpty ? "PLAN.md" : "\(project.path)/PLAN.md"
        return library.snapshot?.plans[RootPath(root: project.root, path: path)].flatMap { $0.total > 0 ? $0 : nil }
    }
}

/// How a project's health reads: short phrases, coloured by tone.
enum HealthPhrase {
    static func text(_ signal: HealthSignal, dates: FriendlyDate) -> String {
        switch signal {
        case .recency(let last, let stale): recency(last, stale: stale, dates: dates)
        case .docDrift(let doc, _, _): "\(doc) may be out of date"
        case .missingSetup(let files): "No " + ListFormatter.localizedString(byJoining: files).replacingOccurrences(of: " and ", with: " or ")
        }
    }

    /// "Active 3 days ago", or "Active on Mar 18th" past the relative range.
    /// Past the stale threshold, "Quiet since Aug 3rd", with the year only
    /// when it isn't this one.
    static func recency(_ date: Date, stale: Bool, dates: FriendlyDate, now: Date = .now) -> String {
        if stale {
            let thisYear = Calendar.current.isDate(date, equalTo: now, toGranularity: .year)
            return "Quiet since \(dates.absolute(date, withYear: !thisYear))"
        }
        return dates.isRelative(date, now: now) ? "Active \(dates.relative(date, now: now))" : "Active on \(dates.absolute(date))"
    }

    /// The current phase and its progress, or that the plan is done.
    static func plan(_ plan: Plan) -> String {
        guard let phase = plan.currentPhase else { return "Plan complete" }
        return "\(phase.name) · \(phase.done) of \(phase.total)"
    }
}

/// When you last reviewed each project, by its folder: Hide on its "Since"
/// line. A project with activity since shows its name in full on the
/// board, and its health card leads with the line. Opening a project
/// doesn't count. Until one is reviewed, the first launch with this
/// stands in, so nothing is news on day one.
enum ProjectLooks {
    private static let lookedKey = "projects.looked"
    private static let sinceKey = "projects.lookedSince"
    private static let flagsKey = "projects.reviewedFlags"
    static let keys = [lookedKey, sinceKey, flagsKey]

    static func lastLooked(_ folder: String) -> Date {
        let defaults = UserDefaults.app
        if let seconds = (defaults.dictionary(forKey: lookedKey) as? [String: Double])?[folder] {
            return Date(timeIntervalSince1970: seconds)
        }
        if defaults.object(forKey: sinceKey) == nil { defaults.set(Date.now.timeIntervalSince1970, forKey: sinceKey) }
        return Date(timeIntervalSince1970: defaults.double(forKey: sinceKey))
    }

    /// Hide: the review's time, and the health flags it saw.
    static func look(_ folder: String, flags: [HealthSignal] = [], at date: Date = .now) {
        var looked = UserDefaults.app.dictionary(forKey: lookedKey) as? [String: Double] ?? [:]
        looked[folder] = date.timeIntervalSince1970
        UserDefaults.app.set(looked, forKey: lookedKey)
        var seen = UserDefaults.app.dictionary(forKey: flagsKey) as? [String: [String]] ?? [:]
        seen[folder] = flags.flatMap(flagKeys)
        UserDefaults.app.set(seen, forKey: flagsKey)
    }

    /// The flags that weren't there at the last review. A project never
    /// reviewed starts from the flags it has when first seen, so nothing
    /// is new on day one.
    static func newFlags(_ folder: String, _ flags: [HealthSignal]) -> [HealthSignal] {
        var seen = UserDefaults.app.dictionary(forKey: flagsKey) as? [String: [String]] ?? [:]
        guard let known = seen[folder].map(Set.init) else {
            seen[folder] = flags.flatMap(flagKeys)
            UserDefaults.app.set(seen, forKey: flagsKey)
            return []
        }
        return flags.filter { !known.isSuperset(of: flagKeys($0)) }
    }

    /// What makes a flag the same flag later: its kind and subject, not
    /// its dates. A missing file counts on its own, so adding one isn't news.
    private static func flagKeys(_ signal: HealthSignal) -> [String] {
        switch signal {
        case .recency: ["stale"]
        case .docDrift(let doc, _, _): ["drift:" + doc]
        case .missingSetup(let files): files.map { "missing:" + $0 }
        }
    }

    /// What's happened in a project since the last Hide; nil with no news.
    @MainActor static func news(of project: RootPath, tasks: TasksController)
        -> (since: Date, done: [IndexedItem], fresh: [IndexedItem], flags: [HealthSignal], flagged: [HealthSignal])? {
        let folder = tasks.library.folder(of: project)
        let health = tasks.library.snapshot?.health[project]
        guard let snapshot = tasks.library.snapshot, hasNews(folder, health: health) else { return nil }
        let since = lastLooked(folder)
        let (located, tagged) = snapshot.items(in: project)
        // A tagged heading is an item of its own, but not a task anyone did.
        let items = (located + tagged).filter { $0.item.source != .taggedHeading }
        let done = items.filter { !$0.doneBeforeFirstRead && ($0.doneSince.map { $0 > since } ?? false) }
        let fresh = items.filter { $0.openSince.map { $0 > since } ?? false }
        // Only flags new since the last Hide: the rest stay on the card below.
        let flagged = (health?.signals ?? []).filter { $0.tone != .healthy }
        return (since, done, fresh, newFlags(folder, flagged), flagged)
    }

    static func hasNews(_ folder: String, health: ProjectHealth?) -> Bool {
        guard let last = health?.lastActivity else { return false }
        return last > lastLooked(folder)
    }
}

/// "Since Oct 8th · 5 done · 2 new · 1 flag": the top row of a project's
/// health card while there's news since you last hid it. Its height stays
/// put as the news grows; only the counts change, with new flags in Amber.
/// A click opens the done, new and flag lists in place, up to three each;
/// Hide sets the baseline.
struct SinceLine: View {
    let project: RootPath
    let tasks: TasksController
    /// Hide was pressed, for what else reads the baseline.
    var onHide: () -> Void = {}
    @Environment(\.friendlyDate) private var dates
    /// Bumped by Hide, since the baseline isn't observed.
    @State private var reviews = 0
    @State private var open = false
    @State private var showsAll = false

    var body: some View {
        let _ = reviews
        let folder = tasks.library.folder(of: project)
        if let (since, done, fresh, flags, flagged) = ProjectLooks.news(of: project, tasks: tasks) {
            let opens = !(done.isEmpty && fresh.isEmpty && flags.isEmpty)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    HStack(spacing: 6) {
                        if opens {
                            Chevron()
                                .stroke(Palette.dim, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                                .frame(width: 12, height: 12)
                                .rotationEffect(.degrees(open ? 0 : -90))
                        }
                        summary(since: since, done: done.count, fresh: fresh.count, flags: flags.count)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 28)
                    .contentShape(.rect)
                    .onTapGesture {
                        guard opens else { return }
                        withAnimation(Motion.open) { open.toggle() }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(opens ? .isButton : [])
                    Button("Hide") {
                        ProjectLooks.look(folder, flags: flagged)
                        open = false
                        reviews += 1
                        onHide()
                    }
                    .help("Mark these as seen, until something new comes in")
                    .buttonStyle(.plain)
                    .font(Typeface.control())
                    .foregroundStyle(Palette.sage)
                    .frame(minWidth: 24, minHeight: 24)
                    .padding(.horizontal, 8)
                    .contentShape(.rect)
                }
                .padding(.leading, 12)
                .padding(.trailing, 4)
                .frame(minHeight: 34)
                if open, opens {
                    VStack(alignment: .leading, spacing: 8) {
                        list("Done", done.map { ($0, Palette.moss) }, marker: .done)
                        list("New", fresh.map { ($0, Palette.faint) }, marker: .new)
                        if !flags.isEmpty {
                            heading("Needs a look")
                            ForEach(flags, id: \.self) { signal in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Circle().fill(TasksView.colour(signal.tone)).frame(width: 7, height: 7)
                                        .frame(width: 12)
                                    Text(HealthPhrase.text(signal, dates: dates))
                                        .font(Typeface.prose())
                                        .foregroundStyle(Palette.text)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 2)
                    .padding(.bottom, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(Motion.reveal)
                }
                Rectangle().fill(Palette.edge).frame(height: 1)
            }
        }
    }

    /// "**Since Oct 8th** · 5 done · 2 new · 1 flag", the flags in Amber.
    /// With news but nothing to count, its files changed.
    private func summary(since: Date, done: Int, fresh: Int, flags: Int) -> Text {
        let year = !Calendar.current.isDate(since, equalTo: .now, toGranularity: .year)
        var parts: [Text] = []
        if done > 0 { parts.append(Text("\(done) done")) }
        if fresh > 0 { parts.append(Text("\(fresh) new")) }
        if flags > 0 {
            parts.append(Text("\(flags) flag\(flags == 1 ? "" : "s")")
                .font(Typeface.prose(.semibold))
                .foregroundStyle(Palette.amber))
        }
        if parts.isEmpty { parts.append(Text("files changed")) }
        var line = Text("Since \(dates.absolute(since, withYear: year))")
            .font(Typeface.prose(.semibold))
            .foregroundStyle(Palette.text)
        for part in parts { line = Text("\(line) · \(part)") }
        return line
            .font(Typeface.prose())
            .foregroundStyle(Palette.dim)
            .monospacedDigit()
    }

    private enum Marker { case done, new }

    private func heading(_ title: String) -> some View {
        Text(title.uppercased())
            .font(Typeface.meta(.semibold))
            .tracking(0.6)
            .foregroundStyle(Palette.faint)
    }

    /// Up to three, then "N more", which shows the rest.
    @ViewBuilder private func list(_ title: String, _ items: [(IndexedItem, Color)], marker: Marker) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                heading(title)
                ForEach(Array((showsAll ? items : Array(items.prefix(3))).enumerated()), id: \.offset) { _, entry in
                    let (indexed, colour) = entry
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Group {
                            switch marker {
                            case .done: RoundedRectangle(cornerRadius: 2).fill(colour).frame(width: 7, height: 7)
                            case .new: RoundedRectangle(cornerRadius: 2).stroke(colour, lineWidth: 1.5).frame(width: 7, height: 7)
                            }
                        }
                        .frame(width: 12)
                        TaggedText(text: indexed.item.displayText, done: indexed.item.isDone, size: Typeface.bodySize)
                            .lineLimit(2)
                    }
                    .contentShape(.rect)
                    .onTapGesture { tasks.opener.open(indexed.file, line: indexed.item.line) }
                }
                if items.count > 3, !showsAll {
                    Button("\(items.count - 3) more") { showsAll = true }
                        .buttonStyle(.plain)
                        .font(Typeface.control())
                        .foregroundStyle(Palette.faint)
                        .padding(.leading, 20)
                }
            }
        }
    }
}

/// A project's card, leading every tab under the focus while it's picked:
/// one line that opens, with the health dot, how active it is, its open flags
/// and what's new since the last Hide in Amber, and the bars. Open, it holds the news, the
/// health rows, Preview and Project info, stopping at about half the panel
/// (docs/design/panel.md, Projects is a filter, not a tab).
struct ProjectCard: View {
    let project: RootPath
    let state: PanelState
    let tasks: TasksController
    @Environment(\.friendlyDate) private var dates
    @Environment(\.posts) private var posts
    /// Bumped by Hide, since the baseline isn't observed.
    @State private var reviews = 0
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            card
            if tasks.renaming == RenameTarget(project: project, inGroup: false) {
                RenameCard(project: project, tasks: tasks)
            }
        }
        #if DEBUG
        .onAppear {
            guard let info = tasks.library.snapshot?.project(project), ProjectRename.startsOpen(info.project),
                  !CommandLine.arguments.contains("--rename-group") else { return }
            tasks.startRenaming(project, inGroup: false)
        }
        #endif
    }

    @ViewBuilder private var card: some View {
        let _ = reviews
        let health = tasks.library.snapshot?.health[project]
        let open = state.projectCardOpen
        VStack(alignment: .leading, spacing: 0) {
            Button {
                // Folding it folds Project info too, so it doesn't reopen on the next tab.
                if open, tasks.infoProject == project { tasks.infoProject = nil }
                withAnimation(Motion.open) { state.projectCardOpen.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Chevron()
                        .stroke(hovering ? Palette.text : Palette.dim, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                        .rotationEffect(.degrees(open ? 0 : -90))
                        .frame(width: 10, height: 10)
                    Circle()
                        .fill(health.map { TasksView.colour(TaskList.tone($0)) } ?? .clear)
                        .frame(width: 7, height: 7)
                    line(health)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 8)
                    if let span = health?.span, !span.slots.isEmpty {
                        ActivityBars(span: span)
                    }
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 34)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .help(open ? "Fold this project's card" : "Show this project's health, Preview and info")
            .accessibilityValue(open ? "Shown" : "Folded")
            if open {
                Rectangle().fill(Palette.edge).frame(height: 1)
                CappedText(open: true) {
                    VStack(alignment: .leading, spacing: 0) {
                        SinceLine(project: project, tasks: tasks) { reviews += 1 }
                        VStack(alignment: .leading, spacing: 6) {
                            HealthRows(project: project, tasks: tasks, leavesOutRecency: true)
                            // A site shown on Posts: its preview, as a row (question 32, C).
                            if let posts, let site = posts.previewSite(of: project) {
                                PreviewRow(site: site, posts: posts, state: state)
                            }
                            ProjectInfoFold(project: project, tasks: tasks)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        // Ends at the same 12pt inset as the + and the sections' →.
                        .padding(12)
                    }
                }
                .transition(Motion.reveal)
            }
        }
        .background(Palette.raised, in: .rect(cornerRadius: 12))
        // Project Info, from the title's menu: its fold is in here.
        .onAppear { if tasks.infoProject == project { state.projectCardOpen = true } }
        .onChange(of: tasks.infoProject) { _, info in
            if info == project, !state.projectCardOpen { withAnimation(Motion.open) { state.projectCardOpen = true } }
        }
    }

    /// "Active yesterday · 1 flag · 2 new", those in Amber.
    private func line(_ health: ProjectHealth?) -> Text {
        let (status, stale) = ProjectStatus.recency(health, dates: dates)
        var news: [String] = []
        // Every open flag, as the card's rows list them; recency starts the line.
        let flags = HealthFlag.flags(health, project: nil, others: [], dates: dates).count { flag in
            if case .recency = flag.kind { false } else { true }
        }
        if flags > 0 { news.append("\(flags) flag\(flags == 1 ? "" : "s")") }
        if let found = ProjectLooks.news(of: project, tasks: tasks) {
            if !found.done.isEmpty { news.append("\(found.done.count) done") }
            if !found.fresh.isEmpty { news.append("\(found.fresh.count) new") }
        }
        let first = Text(status.isEmpty ? "No activity yet" : status).foregroundStyle(stale ? Palette.amber : Palette.text)
        guard !news.isEmpty else { return first.font(Typeface.prose()) }
        let amber = Text(news.joined(separator: " · ")).foregroundStyle(Palette.amber)
        return Text("\(first) \(Text("·").foregroundStyle(Palette.faint)) \(amber)").font(Typeface.prose())
    }
}

/// A project's status, as the board's rows and group lines say it: its plan,
/// or how long since it was active.
enum ProjectStatus {
    static func recency(_ health: ProjectHealth?, dates: FriendlyDate) -> (text: String, stale: Bool) {
        let stale = health?.signals.contains { if case .recency(_, true) = $0 { true } else { false } } ?? false
        guard let last = health?.lastActivity else { return ("", stale) }
        return (HealthPhrase.recency(last, stale: stale, dates: dates), stale)
    }

    static func text(_ health: ProjectHealth?, plan: Plan?, dates: FriendlyDate) -> (text: String, stale: Bool) {
        if let plan { return (HealthPhrase.plan(plan), false) }
        return recency(health, dates: dates)
    }
}

/// A group's line with All picked: the board row's status, which gives way
/// first on a narrow panel, then its bars at the right. It fills the line.
struct GroupStatus: View {
    let health: ProjectHealth?
    let plan: Plan?
    @Environment(\.friendlyDate) private var dates

    var body: some View {
        let status = ProjectStatus.text(health, plan: plan, dates: dates)
        HStack(spacing: 8) {
            Text(status.text)
                .font(Typeface.meta())
                .monospacedDigit()
                .foregroundStyle(status.stale ? Palette.amber : Palette.faint)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 0)
            if let span = health?.span, !span.slots.isEmpty {
                ActivityBars(span: span)
                    .fixedSize()
            }
        }
    }
}

/// "Preview" with its command under it in Faint, and the site's deck at
/// the right; a failed start's line and links under that, as on Posts.
private struct PreviewRow: View {
    let site: HugoSite
    let posts: PostsController
    let state: PanelState

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                // A health row's dot column, empty: it's a tool, not a signal.
                Color.clear.frame(width: 7, height: 7)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Preview")
                        .font(Typeface.prose())
                        .foregroundStyle(Palette.text)
                    Text(posts.previewCommand(for: site))
                        .font(Typeface.code(byMeta: true))
                        .foregroundStyle(Palette.faint)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 8)
                PreviewDeck(site: site, posts: posts, asks: true)
            }
            PreviewNote(site: site, posts: posts, state: state, inset: false)
                .padding(.leading, 14)
        }
    }
}

/// "Project info" with its chevron, ending the card: a click opens its
/// rows under it, as a post card's line does (the user, 2026-10-24). The
/// project's right-click Project Info opens it too.
private struct ProjectInfoFold: View {
    let project: RootPath
    let tasks: TasksController
    @State private var hovering = false

    var body: some View {
        let open = tasks.infoProject == project
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                // The health rows' dot column.
                Chevron()
                    .stroke(hovering ? Palette.text : Palette.dim, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    .rotationEffect(.degrees(open ? 0 : -90))
                    .frame(width: 10, height: 10)
                    .frame(width: 7)
                Text("Project info")
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.text)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 24)
            .contentShape(.rect)
            .onHover { hovering = $0 }
            .onTapGesture { withAnimation(Motion.open) { tasks.infoProject = open ? nil : project } }
            .accessibilityElement(children: .combine)
            .accessibilityHint(open ? "Folds the project's details" : "Shows the project's details")
            .accessibilityAddTraits(.isButton)
            if open {
                ProjectInfoView(project: project, tasks: tasks)
                    .padding(.leading, 14)
                    .transition(Motion.reveal)
            }
        }
        // `--unfold` starts it open, for `--snapshot`.
        .onAppear { if TaggedText.unfolds { tasks.infoProject = project } }
    }
}

/// Project Info: what you need once, not daily (docs/design/projects.md).
/// The folder shows in the Finder; the editor is a picker that sets the
/// project's override, which Settings › Open In lists too.
private struct ProjectInfoView: View {
    let project: RootPath
    let tasks: TasksController
    @Bindable private var prefs = Preferences.shared

    var body: some View {
        let library = tasks.library
        let folder = library.folder(of: project)
        let url = URL(filePath: folder)
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 6) {
            row("Folder") {
                Button((folder as NSString).abbreviatingWithTildeInPath) {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
                .buttonStyle(.plain)
                .font(Typeface.code(byMeta: true))
                .foregroundStyle(Palette.text)
                .help("Show in Finder")
            }
            if let earlier = info?.project.earlierNames, !earlier.isEmpty {
                row("Earlier names", context: "Tags and copies with these names still find it, as they do with its folder's name.") {
                    WrappingRow(spacing: 4) {
                        ForEach(earlier, id: \.self) { name in
                            HStack(spacing: 2) {
                                Text(name)
                                    .font(Typeface.meta())
                                Button {
                                    library.forgetProjectName(project, name)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: Typeface.scaled(8), weight: .semibold))
                                        .foregroundStyle(Palette.dim)
                                        .frame(width: 16, height: 16)
                                        .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                                .help("Forget \(name): its tag stops linking here. ⌘Z brings it back.")
                                .accessibilityLabel("Forget \(name)")
                            }
                            .padding(.leading, 6)
                            .padding(.trailing, 2)
                            .frame(minHeight: 20)
                            .background(Palette.overlay, in: .rect(cornerRadius: 4))
                        }
                    }
                }
            }
            let detected = Self.detected(project: info, folder: url)
            if !detected.found.isEmpty {
                row("Detected", context: detected.from.isEmpty ? nil : "from " + ListFormatter.localizedString(byJoining: detected.from)) {
                    Text(ListFormatter.localizedString(byJoining: detected.found).capitalizedFirst)
                }
            }
            if let info, info.project.isPromoted {
                row("Project", context: info.canStopPromotion
                    ? "You marked it. Stopping returns it to what was detected."
                    : info.promotedInConfig ? "Marked in its folder's .spacecommand.toml (promote)."
                    : "Its folder isn't available right now.") {
                    if !info.canStopPromotion {
                        Text("Marked as a project")
                    } else {
                        Button("Stop Treating as Project") { library.promote(project, false) }
                            .help("Go back to what was detected")
                            .buttonStyle(.plain)
                            .foregroundStyle(Palette.sage)
                    }
                }
            }
            if let info, info.parent != nil {
                row("Whose", context: Self.whose(info, parent: info.parent.flatMap { library.snapshot?.project($0) })) {
                    Button(info.isYours ? "Treat as Someone Else's" : "Treat as Yours") {
                        // Back to what's detected when that's what you're choosing.
                        prefs.ownership[project] = info.ownership.overridden ? nil : !info.isYours
                    }
                    .help(info.isYours ? "Mark it someone else's: no health checks" : "Mark it yours: health checks apply")
                    .buttonStyle(.plain)
                    .foregroundStyle(Palette.sage)
                }
            }
            row("Opens in", context: opensInContext(folder)) {
                Menu {
                    Picker("Opens in", selection: override(folder)) {
                        Text("Automatic").tag(Editor?.none)
                        Divider()
                        ForEach(Editor.allCases.filter(Opener.isInstalled), id: \.self) { Text($0.name).tag(Editor?.some($0)) }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Text(opensIn(url, root: library.url(of: project.root)))
                }
                .help("Choose the editor this project opens in")
                .menuStyle(.button)
                .buttonStyle(.plain)
                .fixedSize()
            }
            if let changelog = Self.changelog(in: url) {
                row("Changelog", context: readsChangelog.wrappedValue
                    ? "Its tagged lines show as tasks."
                    : "Not read for tasks: changelogs mention tags in passing.") {
                    Toggle("Read \(changelog) for tasks", isOn: readsChangelog)
                        .toggleStyle(.checkbox)
                        .font(Typeface.prose())
                }
            }
            let tags = linkedTags
            if !tags.isEmpty {
                row("Tags", context: "Items tagged with \(tags.count == 1 ? "it" : "these") anywhere show up here. Click one to unlink or redirect it.") {
                    HStack(spacing: 6) {
                        ForEach(tags, id: \.self) { tag in
                            TagLinkChip(tag: tag, project: project, tasks: tasks)
                        }
                    }
                }
            }
        }
        .font(Typeface.prose())
        .foregroundStyle(Palette.text)
    }

    /// "Someone else's: nunocoracao on GitHub, no commits here", and that
    /// its health checks are off.
    static func whose(_ info: ProjectInfo, parent: ProjectInfo?) -> String {
        func owner(_ owner: String) -> String {
            let parts = owner.split(separator: "/", maxSplits: 1)
            guard parts.count == 2 else { return owner }
            let host = parts[0] == "github.com" ? "GitHub" : parts[0] == "gitlab.com" ? "GitLab" : String(parts[0])
            return "\(parts[1]) on \(host)"
        }
        let why: String = switch info.ownership.reason {
        case .topLevel: ""
        case .noRemote: "no remote"
        case .sameOwner(let id): "\(owner(id)), as \(parent?.project.name ?? "its parent") is"
        case .commitsHere(let count): "\(count) commit\(count == 1 ? "" : "s") here"
        case .otherOwner(let id): "\(id.map(owner) ?? "another remote"), no commits here"
        }
        let detected = info.ownership.overridden ? "You said so; detected as the other, from \(why)." : "\(why.capitalizedFirst)."
        return (info.isYours ? "Yours. " : "Someone else's, so no health checks. ") + detected
    }

    private var info: ProjectInfo? {
        tasks.library.snapshot?.projects.first { $0.ref == project }
    }

    private var linkedTags: [String] {
        (tasks.library.snapshot?.tagLinks ?? [:]).compactMap { $0.value.project == project ? $0.key : nil }.sorted()
    }

    /// The post card's row: its label in Faint, the value beside it, and
    /// any context under the value.
    private func row(_ label: String, context: String? = nil, @ViewBuilder value: () -> some View) -> some View {
        GridRow {
            Text(label)
                .font(Typeface.meta())
                .foregroundStyle(Palette.faint)
                .gridColumnAlignment(.leading)
            VStack(alignment: .leading, spacing: 2) {
                value()
                if let context {
                    Text(context)
                        .font(Typeface.meta())
                        .foregroundStyle(Palette.faint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var readsChangelog: Binding<Bool> {
        Binding(get: { prefs.changelogProjects.contains(project) },
                set: { on in
                    if on { prefs.changelogProjects.insert(project) } else { prefs.changelogProjects.remove(project) }
                })
    }

    /// The project's own changelog, at its top, by name.
    static func changelog(in folder: URL) -> String? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.sorted().first { TaskFormat.isChangelog($0) }
    }

    private func override(_ folder: String) -> Binding<Editor?> {
        Binding(get: { prefs.projectEditors[folder] }, set: { prefs.projectEditors[folder] = $0 })
    }

    /// "Xcode for Swift, Zed for Markdown", or the one editor when that's all.
    private func opensIn(_ folder: URL, root: URL?) -> String {
        let opener = tasks.opener
        let markdown = opener.resolve(folder.appending(path: "README.md"), root: root).first?.editor
        let swift = opener.resolve(folder.appending(path: "main.swift"), root: root).first?.editor
        let name = { (editor: Editor?) in editor?.name ?? "System default" }
        guard Self.isApple(folder), swift != markdown else { return name(markdown) }
        return "\(name(swift)) for Swift, \(name(markdown)) for Markdown"
    }

    private func opensInContext(_ folder: String) -> String {
        prefs.projectEditors[folder] != nil ? "Set for this project" : "Click to choose one for this project"
    }

    static func isApple(_ folder: URL) -> Bool {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.contains { $0 == "Package.swift" || $0.hasSuffix(".xcodeproj") || $0.hasSuffix(".xcworkspace") }
    }

    /// What the project is, and what said so.
    static func detected(project: ProjectInfo?, folder: URL) -> (found: [String], from: [String]) {
        let names = Set((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
        var found: [String] = []
        var from: [String] = []
        let signals = project?.project.signals ?? []
        if signals.contains(.git) { found.append("Git repo"); from.append(".git/") }
        if signals.contains(.hugo) { found.append("Hugo site"); from.append("its Hugo config") }
        if signals.contains(.site) { found.append("Site inside a project"); from.append("Treat sites inside a project as projects") }
        if signals.contains(.vault) { found.append("Obsidian vault"); from.append(".obsidian/") }
        if names.contains("Package.swift") { found.append("Swift package"); from.append("Package.swift") }
        if let xcode = names.sorted().first(where: { $0.hasSuffix(".xcodeproj") }) { found.append("Xcode project"); from.append(xcode) }
        if names.contains("package.json") { found.append("Node package"); from.append("package.json") }
        return (found, from)
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

/// A thin Moss bar, for plan progress and the progress line. The fill
/// moves to a new value rather than jumping.
struct ProgressBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.overlay)
                Capsule().fill(Palette.moss).frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
            .animation(.snappy(duration: 0.3), value: fraction)
        }
        .frame(height: 4)
        .accessibilityElement()
        .accessibilityValue("\(Int((fraction * 100).rounded())) percent")
    }
}

/// All projects: every project in one card, busiest first, each with its
/// health dot and its plan's current phase, or when it was last active.
/// Clicking one opens its scope. ⌘F matches a name or a folder.
/// A tag linked to the project, in its Project info: a menu to unlink it, or send its
/// items to another project instead. Both are kept app-side; Settings ›
/// Advanced › Hidden links an unlinked tag again.
private struct TagLinkChip: View {
    let tag: String
    let project: RootPath
    let tasks: TasksController

    var body: some View {
        let others = tasks.library.snapshot.map { snapshot in
            TaskList.scopes(in: snapshot).compactMap { entry -> (name: String, ref: RootPath)? in
                guard case .project(let ref) = entry.scope, ref != project,
                      snapshot.project(ref)?.project.isVaultOnly == false else { return nil }
                return (entry.name, ref)
            }
        } ?? []
        // Redirecting first; unlinking, the one that takes the link away, last.
        Menu {
            if !others.isEmpty {
                Menu("Redirect to") {
                    ForEach(others, id: \.ref) { other in
                        Button(other.name) { tasks.library.redirectTag(tag, to: other.ref) }
                    }
                }
                Divider()
            }
            Button("Unlink #\(tag)") { tasks.library.unlinkTag(tag) }
        } label: {
            Text("#" + tag)
                .foregroundStyle(Palette.sage)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Unlink or redirect #\(tag)")
    }
}

/// "Treat as project?" under the board: a folder that looks like a project
/// but wasn't detected. Nothing changes until Treat as Project; Not Now is
/// kept app-side, and Settings › Advanced › Hidden brings it back.
struct ProjectSuggestionCard: View {
    let suggestion: ProjectSuggestion
    let snapshot: IndexSnapshot
    let library: Library

    var body: some View {
        SuggestionCard(text: .suggestion("**\(Self.name(suggestion.folder, in: snapshot))** looks like a project"),
                       why: Self.why(suggestion, in: snapshot),
                       choices: [Choice(title: "Not Now") { library.dismissSuggestion(suggestion.folder) },
                                 Choice(title: "Treat as Project") { library.promote(suggestion.folder) }])
    }

    /// Its path in its folder, or the folder's name for the folder itself.
    static func name(_ folder: RootPath, in snapshot: IndexSnapshot) -> String {
        folder.path.isEmpty ? snapshot.roots.first { $0.id == folder.root }?.name ?? folder.root : folder.path
    }

    static func why(_ suggestion: ProjectSuggestion, in snapshot: IndexSnapshot) -> String {
        suggestion.reasons.map { reason in
            switch reason {
            case .planFile: "It has a PLAN.md."
            case .chapterFiles(let count): "It has \(count) numbered chapters."
            case .projectNote(let path): "\((path as NSString).lastPathComponent) says project: in its front-matter."
            case .nested(let outer):
                "A Hugo site inside \(snapshot.project(RootPath(root: suggestion.folder.root, path: outer))?.project.name ?? outer)."
            }
        }.joined(separator: " ")
    }
}

struct ProjectBoard: View {
    let state: PanelState
    let tasks: TasksController
    @Environment(\.friendlyDate) private var dates
    /// Quiet Mode's "Quiet (N)" row, opened in place.
    @State private var quietOpen = false

    struct Row: Identifiable {
        var name: String
        var ref: RootPath
        var folder: String
        var health: ProjectHealth?
        var plan: Plan?
        var news: Bool
        var id: String { "\(ref.root)/\(ref.path)" }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let snapshot = tasks.library.snapshot {
                    let all = rows(snapshot)
                    // Quiet Mode: quiet projects wait in a row at the end;
                    // search still finds everything.
                    let quiet = Preferences.shared.quietMode && state.query.isEmpty ? tasks.quietProjects : []
                    let rows = all.filter { !quiet.contains($0.ref) }
                    let quietRows = all.filter { quiet.contains($0.ref) }
                    if all.isEmpty {
                        // Not while catching up (T218): the projects may yet come.
                        if !state.query.isEmpty || !tasks.library.catchingUp {
                            EmptyNote(text: !state.query.isEmpty ? "No projects match." : "No projects yet.")
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(rows) { row in
                                BoardRow(row: row, dates: dates) { state.setScope(row.name) }
                            }
                            if !quietRows.isEmpty {
                                QuietFold(count: quietRows.count, open: quietOpen) {
                                    withAnimation(Motion.open) { quietOpen.toggle() }
                                }
                                .padding(.horizontal, 12)
                                .snapshotPart("quiet#board")
                                if quietOpen {
                                    ForEach(quietRows) { row in
                                        BoardRow(row: row, dates: dates) { state.setScope(row.name) }
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 4)
                        .background(Palette.surface, in: .rect(cornerRadius: 12))
                    }
                    // Settings › General can turn the suggestions off.
                    if state.query.isEmpty, Preferences.shared.suggestProjects {
                        ForEach(snapshot.suggestions, id: \.folder) { suggestion in
                            ProjectSuggestionCard(suggestion: suggestion, snapshot: snapshot, library: tasks.library)
                        }
                    }
                } else {
                    EmptyNote(text: "Reading your folders…")
                }
            }
            // Room for the focus card's glow, which the scroll view clips.
            .padding(.vertical, 8)
            .dragsPanelBehind()
        }
        .scrollIndicators(.never)
        .fadesWhereCutOff()
        .padding(.top, -8)
        .pinned { TodaysFocus(state: state, tasks: tasks) }
    }

    private func rows(_ snapshot: IndexSnapshot) -> [Row] {
        let search = SearchQuery(state.query)
        let rows = TaskList.scopes(in: snapshot).compactMap { entry -> Row? in
            guard case .project(let ref) = entry.scope else { return nil }
            let root = snapshot.roots.first { $0.id == ref.root }?.name ?? ""
            let folder = ref.path.isEmpty ? root : "\(root)/\(ref.path)"
            let health = snapshot.health[ref]
            return Row(name: entry.name, ref: ref, folder: folder, health: health, plan: tasks.plan(of: ref),
                       news: ProjectLooks.hasNews(tasks.library.folder(of: ref), health: health))
        }
        // Busiest first: activity in the last four weeks, then the latest.
        return rows
            .filter { search.isEmpty || search.matches([$0.name, $0.folder]) }
            .sorted { a, b in
                let (ra, rb) = (a.health?.recentActivity ?? 0, b.health?.recentActivity ?? 0)
                if ra != rb { return ra > rb }
                return (a.health?.lastActivity ?? .distantPast) > (b.health?.lastActivity ?? .distantPast)
            }
    }
}

/// The dot, the name over its plan or recency, and the weekly bars. The
/// name is dim unless there's been activity since you last looked.
private struct BoardRow: View {
    let row: ProjectBoard.Row
    let dates: FriendlyDate
    let open: () -> Void
    @Environment(\.search) private var search
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(row.health.map { TasksView.colour(TaskList.tone($0)) } ?? .clear)
                .frame(width: 7, height: 7)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name, marking: search)
                    .textRenderer(ChipRenderer())
                    .font(Typeface.body(row.news ? .semibold : .medium))
                    .foregroundStyle(row.news ? Palette.text : Palette.dim)
                    .lineLimit(1)
                let status = ProjectStatus.text(row.health, plan: row.plan, dates: dates)
                Text(status.text)
                    .font(Typeface.meta())
                    .monospacedDigit()
                    .foregroundStyle(status.stale ? Palette.amber : Palette.faint)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            ActivityBars(span: row.health?.span ?? ActivitySpan(unit: .week, slots: []))
                .padding(.top, 3)
        }
        .padding(8)
        .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 8))
        .padding(.horizontal, 4)
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .onTapGesture(perform: open)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open() }
    }
}

/// A project's activity in eight slots whose unit follows its age (a day,
/// a week or a fortnight; docs/design/projects.md, Activity span), oldest
/// first, on its own square-root scale: Moss bars 3–14 pt, a 2 pt Faint stub
/// for a quiet slot, nothing before the project started, and today's bar in
/// Leaf on the daily span. The board's rows and the health card's recency row.
struct ActivityBars: View {
    let span: ActivitySpan
    /// The span under the bars in small Faint text ("8 weeks"), on the health card.
    var caption = false
    /// A slot from before the project started draws a quiet stub too, so
    /// every row has the same eight slots (the picker, T198).
    var fillsEmpty = false

    /// The bars' width: eight 3 pt slots, 2 pt apart.
    static let width: CGFloat = CGFloat(ActivitySpan.count) * 3 + CGFloat(ActivitySpan.count - 1) * 2

    var body: some View {
        if caption {
            VStack(alignment: .trailing, spacing: 1) {
                bars
                Text(span.caption)
                    .font(Typeface.meta())
                    .monospacedDigit()
                    .foregroundStyle(Palette.faint)
            }
        } else {
            bars
        }
    }

    private var bars: some View {
        let tallest = sqrt(Double(max(span.slots.compactMap(\.self).max() ?? 1, 1)))
        return HStack(alignment: .bottom, spacing: 2) {
            ForEach(Array(span.slots.enumerated()), id: \.offset) { index, count in
                switch count {
                case nil where !fillsEmpty:
                    Color.clear.frame(width: 3, height: 2)
                case nil, 0?:
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Palette.faint)
                        .opacity(0.55)
                        .frame(width: 3, height: 2)
                case let count?:
                    RoundedRectangle(cornerRadius: 1)
                        .fill(span.unit == .day && index == span.slots.count - 1 ? Palette.leaf : Palette.moss)
                        .frame(width: 3, height: 3 + (11 * sqrt(Double(count)) / tallest).rounded())
                }
            }
        }
        .frame(height: 14, alignment: .bottom)
        .help("Activity, last \(span.caption)")
        .accessibilityElement()
        .accessibilityLabel("Activity, last \(span.caption)")
        .accessibilityValue(span.slots.map { $0.map(String.init) ?? "none" }.joined(separator: ", "))
    }
}

/// Quiet Mode's fold: "Quiet (N)" in Dim, Text on hover, a ▸ that turns
/// down when open. It ends the All projects board and All tasks, and
/// opens in place (docs/design/projects.md, Quiet Mode).
struct QuietFold: View {
    let count: Int
    let open: Bool
    let toggle: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 6) {
                Text("Quiet (\(count))")
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .rotationEffect(.degrees(open ? 90 : 0))
                Spacer(minLength: 0)
            }
            .font(Typeface.control())
            .foregroundStyle(hovering ? Palette.text : Palette.dim)
            .frame(minHeight: 28)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(open ? "Fold the quiet projects" : "Show the quiet projects")
        .accessibilityLabel("\(count) quiet \(count == 1 ? "project" : "projects")")
        .accessibilityValue(open ? "Shown" : "Folded")
    }
}

extension Opener {
    /// Open With, for a scope title's menu: the default app, a separator,
    /// then the rest, as the Finder's Open With (and `OpenWithMenu`).
    func openWithItem(for url: URL) -> NSMenuItem {
        let with = NSMenuItem(title: "Open With", action: nil, keyEquivalent: "")
        let menu = NSMenu()
        for (index, app) in apps(for: url).enumerated() {
            if index == 1 { menu.addItem(.separator()) }
            let item = ClosureMenuItem(title: FileManager.default.displayName(atPath: app.path)) { [self] in
                open(url, with: app)
            }
            item.image = NSWorkspace.shared.icon(forFile: app.path)
            item.image?.size = NSSize(width: 16, height: 16)
            menu.addItem(item)
        }
        with.submenu = menu
        with.isEnabled = !menu.items.isEmpty
        return with
    }
}
