import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

// A project's health flags as rows that open to their evidence and choices
// (docs/design/projects.md, mocks/add-task.html): a doc that may be out of
// date offers Mark Reviewed, a missing setup file Add Task, and activity
// only says when it was.

/// One health flag on a project's card. A missing setup file is a flag of
/// its own, so each can be added or ignored apart.
struct HealthFlag: Identifiable {
    enum Kind {
        case recency
        /// A doc whose `reviewed:` date lags the project's activity.
        case drift(doc: String)
        /// A conventional file that isn't there, by its base name (`LICENSE`).
        case setupFile(String)
    }

    var id: String
    var kind: Kind
    var tone: HealthSignal.Tone
    var label: String
    /// The evidence, shown when the row opens.
    var detail: String?
    /// The line Add Task writes; nil where it isn't offered.
    var task: String?
    /// What a task has to name to track the flag: the file's base name.
    var names: String?

    /// The project's flags, in the order its signals come. `others` is
    /// every other project's health, for "Most projects here have one".
    static func flags(_ health: ProjectHealth?, project: ProjectInfo?, others: [ProjectHealth],
                      dates: FriendlyDate, now: Date = .now) -> [HealthFlag] {
        (health?.signals ?? []).flatMap { signal -> [HealthFlag] in
            switch signal {
            case .recency(let last, let stale):
                let thisYear = Calendar.current.isDate(last, equalTo: now, toGranularity: .year)
                return [HealthFlag(id: "recency", kind: .recency, tone: signal.tone,
                                   label: HealthPhrase.recency(last, stale: stale, dates: dates, now: now),
                                   detail: "Last change \(dates.absolute(last, withYear: !thisYear))")]
            case .docDrift(let doc, let reviewed, let last):
                let name = (doc as NSString).lastPathComponent
                // From the project's folder, as its sections show files.
                let shown = project.map { TaskList.source(RootPath(root: $0.ref.root, path: doc), project: $0.ref) } ?? doc
                let commits = project?.commits.count { $0 > reviewed } ?? 0
                let since = commits > 0 ? "\(commits) commit\(commits == 1 ? "" : "s") since"
                    : "last change \(dates.absolute(last, withYear: false))"
                return [HealthFlag(id: "drift:\(doc)", kind: .drift(doc: doc), tone: signal.tone,
                                   label: "\(shown) may be out of date",
                                   detail: "Reviewed \(dates.absolute(reviewed, withYear: false)) · \(since)",
                                   task: "Review \(name)", names: (name as NSString).deletingPathExtension)]
            case .missingSetup(let files):
                return files.map { file in
                    let display = Self.display(setupFile: file)
                    return HealthFlag(id: "setup:\(file)", kind: .setupFile(file), tone: signal.tone,
                                      label: "No \(display)",
                                      detail: Self.mostHave(file, others: others) ? "Most projects here have one" : nil,
                                      task: Self.task(setupFile: file, display: display), names: file)
                }
            }
        }
    }

    /// As it's usually named: `LICENSE`, `README.md`.
    static func display(setupFile file: String) -> String {
        file == "LICENSE" ? file : file + ".md"
    }

    static func task(setupFile file: String, display: String) -> String {
        switch file {
        case "CHANGELOG": "Start a \(display)"
        case "README": "Write a \(display)"
        default: "Add a \(display)"
        }
    }

    /// More than half of the other repos checked for setup files have it.
    private static func mostHave(_ file: String, others: [ProjectHealth]) -> Bool {
        guard others.count >= 2 else { return false }
        let missing = others.count { other in
            other.signals.contains { if case .missingSetup(let files) = $0 { files.contains(file) } else { false } }
        }
        return (others.count - missing) * 2 > others.count
    }

    /// An open task naming `names` as a word, ignoring case.
    func isNamed(by text: String) -> Bool {
        guard let names, !names.isEmpty else { return false }
        return Self.containsWord(names, in: text)
    }

    /// `word` in `text` with no letter, digit or underscore on either side,
    /// ignoring case: a regex's `\b…\b` without compiling one per task.
    static func containsWord(_ word: String, in text: String) -> Bool {
        func isWordCharacter(_ c: Character) -> Bool { c.isLetter || c.isNumber || c == "_" }
        var rest = text[...]
        while let found = rest.range(of: word, options: .caseInsensitive) {
            let before = found.lowerBound == text.startIndex ? nil : text[text.index(before: found.lowerBound)]
            let after = found.upperBound == text.endIndex ? nil : text[found.upperBound]
            // Matches \b: a boundary is needed only where the word itself starts or ends with a word character.
            let startsOK = !(word.first.map(isWordCharacter) ?? false) || !(before.map(isWordCharacter) ?? false)
            let endsOK = !(word.last.map(isWordCharacter) ?? false) || !(after.map(isWordCharacter) ?? false)
            if startsOK && endsOK { return true }
            rest = text[text.index(after: found.lowerBound)...]
        }
        return false
    }
}

extension TasksController {
    private static let healthTasksKey = "healthTasks"
    static var healthKeys: [String] { [healthTasksKey] }

    private func healthTaskID(_ flag: HealthFlag, in project: RootPath) -> String {
        "\(project.root)/\(project.path)|\(flag.id)"
    }

    /// The open task that tracks a flag: one Add Task wrote (remembered by
    /// its line, so editing its words keeps it), or any that names the file.
    func trackingTask(for flag: HealthFlag, in project: RootPath) -> IndexedItem? {
        guard flag.task != nil, let snapshot = library.snapshot else { return nil }
        let remembered = (UserDefaults.app.dictionary(forKey: Self.healthTasksKey) as? [String: Data])?[healthTaskID(flag, in: project)]
            .flatMap { try? JSONDecoder().decode(TaskList.Key.self, from: $0) }
        let open = snapshot.items(in: project).located.filter {
            !$0.item.isDone && ($0.item.kind == .todo || $0.item.kind == .bug)
        }
        return open.first { TaskList.Key($0) == remembered } ?? open.first { flag.isNamed(by: $0.item.displayText) }
    }

    /// The project's new-tasks file, and whether it's there.
    func newTasksFile(of project: RootPath) -> (file: RootPath, exists: Bool) {
        let name = Preferences.shared.newTasksName
        let file = RootPath(root: project.root, path: project.path.isEmpty ? name : project.path + "/" + name)
        return (file, url(of: file).map { FileManager.default.fileExists(atPath: $0.path) } ?? false)
    }

    /// Add Task on a flag: `- [ ] Add a LICENSE #todo` in the new-tasks
    /// file, made only once the user has said so (`creating`). The line
    /// written is remembered, so the flag reads as tracked.
    func addHealthTask(_ flag: HealthFlag, in project: RootPath, creating: Bool) async -> RefusalText? {
        guard let task = flag.task, let line = NewTask.line(task) else { return nil }
        let target = newTasksFile(of: project)
        if let refused = await addTask(line, to: target.file, at: nil, named: nil, creating: creating) { return refused }
        if let written = library.snapshot?.items.first(where: {
            $0.file == target.file && !$0.item.isDone && $0.item.displayText.hasPrefix(task)
        }), let data = try? JSONEncoder().encode(TaskList.Key(written)) {
            var remembered = UserDefaults.app.dictionary(forKey: Self.healthTasksKey) ?? [:]
            remembered[healthTaskID(flag, in: project)] = data
            UserDefaults.app.set(remembered, forKey: Self.healthTasksKey)
        }
        return nil
    }

    /// Mark Reviewed: today's date in the doc's `reviewed:` (or `updated:`),
    /// through the Writer, so ⌘Z takes it back.
    func markReviewed(_ doc: String, in project: RootPath) async -> RefusalText? {
        let file = RootPath(root: project.root, path: doc)
        let day = Date().formatted(.iso8601.year().month().day().dateSeparator(.dash))
        guard let refused = await library.perform("Mark Reviewed", [FileChange(file, .edit {
            FrontMatterEditor.markReviewed($0, day: day)
        })]) else { return nil }
        return RefusalText(refused, rootName: { [library] id in library.roots.first { $0.id == id }?.info.name })
    }
}

/// The flags on a project's health card. A click opens one to its evidence
/// and choices; a tracked flag reads "· task in TODO.md" and offers its file.
struct HealthRows: View {
    let project: RootPath
    let tasks: TasksController
    /// The project card's line already says how active it is.
    var leavesOutRecency = false
    @Environment(\.friendlyDate) private var dates
    @State private var open: Set<String> = []
    /// The flag whose Add Task is asking to create the new-tasks file.
    @State private var creating: String?
    @State private var refusal: (flag: String, text: String)?

    var body: some View {
        let snapshot = tasks.library.snapshot
        let others = (snapshot?.health ?? [:]).filter { ref, _ in
            ref != project && ref.root == project.root && snapshot?.project(ref)?.project.signals.contains(.git) == true
        }.map(\.value)
        let flags = HealthFlag.flags(snapshot?.health[project], project: snapshot?.project(project), others: others, dates: dates)
        ForEach(flags.filter { flag in
            if leavesOutRecency, case .recency = flag.kind { false } else { true }
        }) { flag in
            row(flag, tracked: tasks.trackingTask(for: flag, in: project))
        }
        #if DEBUG
        // --open-health opens every flag, for --snapshot.
        .onAppear {
            if CommandLine.arguments.contains("--open-health") { open = Set(flags.map(\.id)) }
        }
        #endif
    }

    @ViewBuilder private func row(_ flag: HealthFlag, tracked: IndexedItem?) -> some View {
        let isOpen = open.contains(flag.id)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 7) {
                Circle().fill(TasksView.colour(flag.tone)).frame(width: 7, height: 7)
                if let tracked {
                    Text("\(flag.label) · task in \((tracked.item.path as NSString).lastPathComponent)")
                        .font(Typeface.prose())
                        .foregroundStyle(Palette.dim)
                } else {
                    Text(flag.label)
                        .font(Typeface.prose())
                        .foregroundStyle(Palette.text)
                }
                // "Active today" with the board's bars, its span named under them.
                if case .recency = flag.kind, let span = tasks.library.snapshot?.health[project]?.span, !span.slots.isEmpty {
                    Spacer(minLength: 8)
                    ActivityBars(span: span, caption: true)
                }
            }
            .contentShape(.rect)
            .onTapGesture { withAnimation(Motion.open) { toggle(flag.id) } }
            .help("Click for more")
            if isOpen {
                VStack(alignment: .leading, spacing: 4) {
                    if let detail = flag.detail {
                        Text(detail)
                            .font(Typeface.meta())
                            .foregroundStyle(Palette.faint)
                    }
                    if creating == flag.id {
                        let name = tasks.newTasksFile(of: project).file.path
                        Text("\(tasks.projectName(project)) has no \((name as NSString).lastPathComponent). Create it, with this task?")
                            .font(Typeface.meta())
                            .foregroundStyle(Palette.dim)
                    }
                    if let refusal, refusal.flag == flag.id {
                        Text(refusal.text)
                            .font(Typeface.meta())
                            .foregroundStyle(Palette.terracotta)
                    }
                    let choices = choices(flag, tracked: tracked)
                    if !choices.isEmpty {
                        ChoiceRow(choices: choices)
                    }
                }
                .padding(.leading, 14)
                .transition(Motion.reveal)
            }
        }
    }

    /// In HIG order: alternatives, then the primary trailing.
    private func choices(_ flag: HealthFlag, tracked: IndexedItem?) -> [Choice] {
        if let tracked {
            let name = (tracked.item.path as NSString).lastPathComponent
            return [Choice(title: "Open \(name)", help: "Open the task that tracks this") { tasks.open(tracked) }]
        }
        if creating == flag.id {
            let name = (tasks.newTasksFile(of: project).file.path as NSString).lastPathComponent
            return [Choice(title: "Cancel") { creating = nil },
                    Choice(title: "Create \(name)") { addTask(flag, creating: true) }]
        }
        let addTask = Choice(title: "Add Task", help: "Add a task for this to the project's task file") { addTask(flag, creating: false) }
        switch flag.kind {
        case .recency:
            return []
        case .drift(let doc):
            return [Choice(title: "Open \((doc as NSString).lastPathComponent)") {
                        tasks.open(RootPath(root: project.root, path: doc))
                    },
                    addTask,
                    Choice(title: "Mark Reviewed", help: "Mark the doc reviewed, so this clears") { run(flag) { await tasks.markReviewed(doc, in: project) } }]
        case .setupFile(let file):
            return [Choice(title: "Ignore", help: "Stop flagging this file") { tasks.library.hideSetupFile(file, in: project) },
                    addTask]
        }
    }

    private func addTask(_ flag: HealthFlag, creating create: Bool) {
        guard create || tasks.newTasksFile(of: project).exists else {
            creating = flag.id
            return
        }
        creating = nil
        run(flag) { await tasks.addHealthTask(flag, in: project, creating: create) }
    }

    private func run(_ flag: HealthFlag, _ action: @escaping () async -> RefusalText?) {
        refusal = nil
        Task {
            if let refused = await action() { refusal = (flag.id, refused.message) }
        }
    }

    private func toggle(_ id: String) {
        if open.contains(id) { open.remove(id) } else { open.insert(id) }
        if creating == id { creating = nil }
    }
}
