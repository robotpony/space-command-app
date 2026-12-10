import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

extension TasksController {
    // MARK: The daily prompt

    /// Later: the card goes away until tomorrow.
    func later(_ list: TaskList) {
        guard let id = list.promptID else { return }
        putAway(id)
    }

    /// Select your #focus: the next thing clicked becomes the focus, a
    /// task, a section, a phase, a project or a post (question 64).
    func selectTodo(_ list: TaskList) {
        refusal = nil
        picking = list.promptID
    }

    /// Esc. False when nothing was being picked.
    @discardableResult
    func cancelPicking() -> Bool {
        guard picking != nil else { return false }
        picking = nil
        return true
    }

    /// The prompt only shows when the task's group has no focus, so this
    /// never replaces one.
    func pick(_ item: IndexedItem) {
        guard let id = picking else { return }
        picking = nil
        putAway(id)
        write("Focus", item, .focus)
    }

    /// Something other than a task picked: `focus` sets it as its own
    /// right-click Focus does, and the ask is put away.
    func pickBlock(_ focus: () -> Void) {
        guard let id = picking else { return }
        picking = nil
        putAway(id)
        focus()
    }

    private func putAway(_ id: String) {
        prompts.putAway(id, on: FocusPrompts.day(Date()))
        promptsChanged += 1
        savePrompts()
    }

    func savePrompts() {
        UserDefaults.app.set(try? JSONEncoder().encode(prompts), forKey: Self.promptsKey)
    }

    // MARK: Focus

    /// Make It the Focus: an untagged candidate gets `#focus`, one write
    /// with no confirmation, since its group has none. Either way it leads.
    func takeOffer(_ list: TaskList) {
        guard let offer = list.offer, let candidate = offer.candidate else { return }
        answerOffer(list)
        prompts.chose(TaskList.Key(candidate), on: FocusPrompts.day(Date()))
        savePrompts()
        if !candidate.item.isFocus { write("Focus", candidate, .focus) }
    }

    /// Focus the N failed tests, from the offer: kept by the app, nothing
    /// written, and it leads (Focus the failed tests, question 22).
    func takeFailedTests(_ list: TaskList) {
        guard let failed = list.offer?.failed else { return }
        answerOffer(list)
        focusTests(failed)
    }

    /// Failed tests made the focus, in their file's place, ahead of the
    /// rest; ⌘Z takes it back.
    func focusTests(_ failed: FailedTests) {
        prompts.chose(TaskList.testsKey(failed.file), on: FocusPrompts.day(Date()))
        savePrompts()
        changeKept {
            $0.tests.removeAll { $0.file == failed.file }
            $0.tests.append(failed)
        }
    }

    /// The failed tests a test file could make the focus, for Tests in the
    /// filter bar; nil when none failed, or they're the focus already.
    func failedTests(in file: RootPath) -> FailedTests? {
        guard let snapshot = library.snapshot else { return nil }
        let failed = TaskList.failedTests(in: file, of: snapshot)
        guard !failed.isEmpty,
              !kept.tests.contains(where: { $0.file == file && Set(failed).isSubset(of: $0.tests) }) else { return nil }
        return FailedTests(file: file, tests: failed)
    }

    /// The card failed tests would show, for the offer.
    func testsCard(_ failed: FailedTests) -> IndexedItem? {
        library.snapshot.flatMap { TaskList.testsFocus(failed, in: $0) }
    }

    func unfocusTests(_ file: RootPath) {
        guard kept.tests.contains(where: { $0.file == file }) else { return }
        changeKept { $0.tests.removeAll { $0.file == file } }
    }

    /// Not Now: nothing is written, the group is left without a focus, and
    /// its prompt doesn't come back today. One already tagged stays off the
    /// cards until you leave.
    func declineOffer(_ list: TaskList) {
        guard let offer = list.offer else { return }
        answerOffer(list)
        if let candidate = offer.candidate, candidate.item.isFocus { notNow.insert(TaskList.Key(candidate)) }
    }

    private func answerOffer(_ list: TaskList) {
        guard let offer = list.offer, let id = list.promptID else { return }
        offers[offer.group] = nil
        if leadOffer == offer.group { leadOffer = nil }
        saveOffers()
        putAway(id)
        putAway(offer.group)
    }

    /// Focus joins the group's queue. With a focus already on the group's
    /// card, the row asks where: Focus Now or Focus Next. Without one, it's
    /// one write with no choice (docs/design/focus.md, Focusing adds to the
    /// queue).
    func focus(_ item: IndexedItem, behind current: IndexedItem?) {
        guard let current, TaskList.Key(current) != TaskList.Key(item) else {
            return write("Focus", item, .focus)
        }
        refusal = nil
        confirmingBlock = nil
        confirmingFocus = TaskList.Key(item)
    }

    /// Cancel, or Esc. False when nothing was asking.
    @discardableResult
    func cancelFocus() -> Bool {
        guard confirmingFocus != nil || confirmingBlock != nil else { return false }
        confirmingFocus = nil
        confirmingBlock = nil
        return true
    }

    /// Focus Next: tagged, and right behind the focus on the card, which
    /// stays. Its place is kept app-side; the file only gets the tag.
    func focusNext(_ item: IndexedItem, behind current: IndexedItem) {
        confirmingFocus = nil
        prompts.place(TaskList.Key(item), behind: TaskList.Key(current), on: FocusPrompts.day(Date()))
        savePrompts()
        write("Focus", item, .focus)
    }

    // MARK: Peek and skip

    /// Where the card is in `list`'s queue: 0, the front, unless ‹ › have
    /// stepped it on today. Kept within the queue as items leave it.
    func peekIndex(in list: TaskList) -> Int {
        var at = peek.day == FocusPrompts.day(Date()) ? peek.at : 0
        #if DEBUG
        // --peek <n>: the card starts at the queue's nth item, for --snapshot.
        if at == 0, let n = Self.debugPeek { at = n - 1 }
        #endif
        guard at > 0, list.queue.count > 1 else { return 0 }
        return min(at, list.queue.count - 1)
    }

    #if DEBUG
    private static let debugPeek: Int? = {
        let arguments = CommandLine.arguments
        guard let at = arguments.firstIndex(of: "--peek"), at + 1 < arguments.count else { return nil }
        return Int(arguments[at + 1])
    }()
    #endif

    /// The item the card shows: the front, or the one peeked at.
    func cardItem(in list: TaskList) -> IndexedItem? {
        let at = peekIndex(in: list)
        return at > 0 ? list.queue[at] : list.focus
    }

    /// The item peeked at, when the card isn't at the front.
    func peeked(in list: TaskList) -> IndexedItem? {
        let at = peekIndex(in: list)
        return at > 0 ? list.queue[at] : nil
    }

    /// ‹ or ›, or ⌥← ⌥→: the card steps through its queue, no wrapping.
    /// Only the card changes; nothing is written.
    @discardableResult
    func step(_ by: Int, in list: TaskList) -> Bool {
        guard list.offer == nil, list.queue.count > 1 else { return false }
        let at = max(0, min(list.queue.count - 1, peekIndex(in: list) + by))
        guard at != peekIndex(in: list) else { return false }
        peek = (at, FocusPrompts.day(Date()))
        return true
    }

    /// Esc: back to the front. False when the card was already there.
    @discardableResult
    func endPeek() -> Bool {
        guard peek.at > 0 else { return false }
        let peeking = peek.day == FocusPrompts.day(Date())
        peek = (0, "")
        return peeking
    }

    /// Skip: the item goes to the back of the scope's queue until
    /// tomorrow, behind any skipped before it. The tag stays, nothing is
    /// written, and the card goes back to the front.
    func skip(_ item: IndexedItem) {
        prompts.skip(TaskList.Key(item), on: FocusPrompts.day(Date()))
        promptsChanged += 1
        savePrompts()
        peek = (0, "")
    }

    /// Focus Now on a peeked item: it's the front, the old front right
    /// behind it, as Focus Now on a row places them. It's tagged already,
    /// so nothing is written, and a skip is taken back.
    func bringForward(_ item: IndexedItem, ahead current: IndexedItem) {
        let day = FocusPrompts.day(Date())
        prompts.unskip(TaskList.Key(item))
        prompts.place(TaskList.Key(item), behind: nil, on: day)
        prompts.place(TaskList.Key(current), behind: TaskList.Key(item), on: day)
        prompts.chose(TaskList.Key(item), on: day)
        promptsChanged += 1
        savePrompts()
        peek = (0, "")
    }

    /// A peeked item's box: ticked off where it lives, with no offer, since
    /// the front isn't finished. The card stays at its place in the queue.
    func finishPeeked(_ item: IndexedItem, in list: TaskList) {
        holdInPlace(list, flipping: item)
        toggle(item)
    }

    /// Focus Now: tagged, and at the front, with the old focus right behind
    /// it, still tagged. In Today and All tasks it leads, as a focus set
    /// today does. Nothing is untagged, so ⌘Z takes back the one write.
    func focusNow(_ item: IndexedItem, ahead current: IndexedItem) {
        confirmingFocus = nil
        let day = FocusPrompts.day(Date())
        prompts.place(TaskList.Key(item), behind: nil, on: day)
        prompts.place(TaskList.Key(current), behind: TaskList.Key(item), on: day)
        prompts.chose(TaskList.Key(item), on: day)
        savePrompts()
        write("Focus", item, .focus)
    }

    /// A task focused by its heading, with no `#focus` of its own to take
    /// off: it's put aside with Snooze, in Remove Focus's place, so the
    /// heading's other tasks get the focus. The heading is never changed
    /// (docs/design/focus.md, Putting aside a task focused by its heading).
    /// Nil where Snooze can't be written (its heading snoozes it too).
    func asideTitle(_ item: IndexedItem) -> String? {
        guard item.item.isFocus, !item.item.tags.contains(where: { $0.role == .focus }) else { return nil }
        return snoozeTitle(item)
    }

    func unfocus(_ item: IndexedItem) {
        if item.fileFocus?.p0s == true { return unfocusP0s() }
        if item.fileFocus?.tests != nil { return unfocusTests(item.file) }
        if item.fileFocus?.isProject == true, let project = item.project { return unfocusProject(project) }
        if let heading = item.fileFocus?.heading { return unfocusBlock(.section(item.file, heading)) }
        if item.fileFocus != nil { return unfocusFile(item.file) }
        write("Remove Focus", item, .unfocus)
    }

    // MARK: A focus's detail

    func openDetail(_ item: IndexedItem, state: PanelState) {
        detailItem = item
        askingTickAll = nil
        detailMetaOpen = TaggedText.unfolds
        state.openFocusDetail(placeName(item, state: state))
    }

    /// The focus's project, or its folder, as the detail's header names it.
    /// The #p0s' is Today's or All tasks', from wherever it was opened.
    func placeName(_ item: IndexedItem, state: PanelState? = nil) -> String {
        if item.fileFocus?.p0s == true {
            return state.map { $0.tab == .tasks && scope(named: $0.tasksScope) == .all } == true ? "All" : "Today"
        }
        if let project = item.project, let name = library.snapshot?.project(project)?.project.name { return name }
        return library.roots.first { $0.id == item.root }?.info.name ?? ""
    }

    /// The detail's focus as the index has it now: its counts and Next
    /// follow ticks made in the detail.
    func detailFocus() -> IndexedItem? {
        guard let item = detailItem, let snapshot = library.snapshot else { return detailItem }
        let key = TaskList.Key(item)
        if item.fileFocus == nil { return snapshot.items.first { TaskList.Key($0) == key } ?? item }
        return list(.all)?.queue.first { TaskList.Key($0) == key } ?? item
    }

    /// The tasks a focus covers, done or open.
    func blockTasks(_ item: IndexedItem) -> [IndexedItem] {
        library.snapshot.map { TaskList.blockTasks(item, since: item.fileFocus?.p0s == true ? focusSince(item) : nil, in: $0) } ?? []
    }

    /// Those its box would tick.
    func openTasks(_ item: IndexedItem) -> [IndexedItem] {
        blockTasks(item).filter { SectionFocus.isOpenTask($0.item) }
    }

    /// When it became the focus, as the app first saw it.
    func focusSince(_ item: IndexedItem) -> Date? {
        guard let day = prompts.firstSeenDay(TaskList.Key(item)) else { return nil }
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// A section's own prose, under its heading (question 25).
    func prose(_ item: IndexedItem) -> String {
        guard let heading = item.fileFocus?.heading, let url = url(of: item.file) else { return "" }
        let changed = library.snapshot?.changed[item.file]?.timeIntervalSince1970 ?? 0
        let key = "\(item.file.root)/\(item.file.path)#\(heading.line)@\(changed)"
        if let cached = proseCache[key] { return cached }
        let text = (try? String(contentsOf: url, encoding: .utf8)).map {
            SectionFocus.prose(of: heading.title, near: heading.line, in: $0)
        } ?? ""
        if proseCache.count > 40 { proseCache = [:] }
        proseCache[key] = text
        return text
    }

    /// A section's, a file's or a project's box (questions 8, 18, 20, 24):
    /// it ticks every open task the focus covers, asking first when that's
    /// more than one; with none open, it ends the focus. A task's box, or
    /// failed tests', ticks as before.
    func tickBox(_ item: IndexedItem, in list: TaskList?) {
        guard let facts = item.fileFocus, facts.tests == nil else {
            if let list { finishFocus(item, in: list) } else { toggle(item) }
            return
        }
        let open = openTasks(item)
        if open.isEmpty { return unfocus(item) }
        if open.count > 1 {
            askingTickAll = TaskList.Key(item)
            return
        }
        tickAll(item)
    }

    #if DEBUG
    /// `--tick-focus`: the ask, whatever the count, so it draws.
    func askTickAllForSnapshot(_ item: IndexedItem) {
        askingTickAll = TaskList.Key(item)
    }
    #endif

    /// The ask's Cancel, or Esc. False when nothing was asked.
    @discardableResult
    func cancelTickAll() -> Bool {
        guard askingTickAll != nil else { return false }
        askingTickAll = nil
        return true
    }

    /// "Tick 4 open tasks and end the focus?", or a project's "Tick 14
    /// open tasks in 6 files and end the focus?".
    func tickAllQuestion(_ item: IndexedItem) -> String {
        let open = openTasks(item)
        let files = Set(open.map(\.file)).count
        return "Tick \(open.count) open tasks" + (files > 1 ? " in \(files) files" : "") + " and end the focus?"
    }

    /// Tick All: every open task the focus covers ticked, and the focus
    /// ended (a heading's or a file's `#focus` taken off, a project's let
    /// go), in one ⌘Z. Then its card offers what's next, as a tick does.
    func tickAll(_ item: IndexedItem) {
        askingTickAll = nil
        guard let facts = item.fileFocus else { return }
        let open = openTasks(item)
        let key = TaskList.Key(item)
        var changes: [FileChange] = open.map { task in
            .item(task.item, in: task.root, isPost(task.file) ? .completeInPost : .complete)
        }
        // Each file's focused sections and its `#focus` line end with it.
        for file in Set(open.map(\.file)).sorted() {
            let path = file.path
            changes.append(FileChange(file, .edit { text in .success(SectionFocus.finishing(text, path: path)) }))
            if !facts.isProject, library.snapshot?.focusFiles[file] != nil, !isPost(file) {
                changes.append(FileChange(file, .edit { text in .success(FileFocus.removing(from: text) ?? text) }))
            }
        }
        let project = item.project ?? RootPath(root: item.root, path: "")
        let group = TaskList.promptID(.project(project))
        let ended = TaskList.EndedBlock(key: key, group: group, file: open.first?.file ?? item.file,
                                        line: facts.heading?.line ?? 0, failed: [])
        for task in open { finished.insert(TaskList.Key(task)) }
        perform("Tick All", key: key, changes, onDone: { [weak self] in
            guard let self else { return }
            if facts.isProject, let ref = item.project, kept.projects.contains(ref) {
                changeKept(withWrite: true) { $0.projects.remove(ref) }
            } else if kept.files.contains(item.file), facts.heading == nil {
                changeKept(withWrite: true) { $0.files.remove(item.file) }
            }
            offers[group] = Finished(key: key, fromRow: false, ended: ended)
            leadOffer = group
            saveOffers()
            closeDetail()
        })
    }

    /// Ticked while the view's been open, so it stays, struck through.
    func isFinishedHere(_ item: IndexedItem) -> Bool { finished.contains(TaskList.Key(item)) }

    /// Remove Focus, at the detail's foot: the focus ends, its tasks stay
    /// open, and the detail goes back.
    func removeDetailFocus(_ item: IndexedItem) {
        unfocus(item)
        closeDetail()
    }

    // MARK: A file as the focus

    /// Whether a bare `#focus` line, or a post's title, makes `file` the
    /// focus. A published post never is (question 42).
    func isFocusFile(_ file: RootPath) -> Bool {
        guard let snapshot = library.snapshot, snapshot.focusFiles[file] != nil || kept.files.contains(file) else { return false }
        return snapshot.post(at: file)?.isDraft ?? true
    }

    func isPost(_ file: RootPath) -> Bool {
        library.snapshot?.post(at: file) != nil
    }

    /// Kept by the app, nothing written (question 85); ⌘Z takes it back.
    func focusFile(_ file: RootPath) {
        guard !isFocusFile(file) else { return }
        changeKept { $0.files.insert(file) }
    }

    /// Kept, it's let go; a `#focus` line in the file (typed, or written by
    /// an older build) is taken out (question 103).
    func unfocusFile(_ file: RootPath) {
        if kept.files.contains(file) { changeKept { $0.files.remove(file) } }
        guard library.snapshot?.focusFiles[file] != nil else { return }
        perform("Remove Focus", key: Self.fileKey(file), [FileChange(file, .edit { text in
            FileFocus.removing(from: text).map { .success($0) } ?? .failure(.notApplicable("It isn't the focus."))
        })])
    }

    /// A file's focus card, by its `#focus` line, for a refusal to land on.
    nonisolated static func fileKey(_ file: RootPath) -> TaskList.Key {
        TaskList.fileKey(file)
    }

    /// A kept file's focus ended by the write just made (Publish and End
    /// Focus), so one ⌘Z takes back both.
    func endKeptFocus(_ file: RootPath) {
        guard kept.files.contains(file) else { return }
        changeKept(withWrite: true) { $0.files.remove(file) }
    }

    /// A kept file's focus following its file, moved by the write just
    /// made (Publish on Jekyll or Hexo), so one ⌘Z takes back both.
    func moveKeptFocus(from file: RootPath, to target: RootPath) {
        guard kept.files.contains(file) else { return }
        changeKept(withWrite: true) {
            $0.files.remove(file)
            $0.files.insert(target)
        }
    }

    // MARK: A project as the focus

    func isFocusProject(_ project: RootPath) -> Bool { kept.projects.contains(project) }

    /// The project's focus, while it's the project that's the focus: its
    /// page carries the box and Remove Focus, and lists every task (T251,
    /// docs/design/focus.md › A project's focus is its project page).
    func focus(of project: RootPath) -> IndexedItem? {
        guard let focus = list(.project(project))?.focus, focus.fileFocus?.isProject == true,
              focus.project == project || focus.file == project else { return nil }
        return focus
    }

    /// The project as its page counts it: its focus while it's the focus,
    /// else the same item made for it, so the page, its Next link and the
    /// Tasks tab's lead count the same tasks (T254).
    func projectTally(_ project: RootPath) -> IndexedItem? {
        if let focus = focus(of: project) { return focus }
        guard let snapshot = library.snapshot else { return nil }
        return TaskList.projectFocus(project, others: [], in: snapshot)
    }

    /// A click on a project's focus card: its page, the project picked on
    /// Today, rather than the focus's detail (T251).
    func showFocusPage(_ item: IndexedItem) {
        guard let project = item.project else { return }
        showPage(project)
    }

    /// A project's name, on Today or All tasks, and Go to Project: its
    /// page on Today, as the focus card's click (T253, docs/design/tasks.md
    /// › One place for a project). Nil in that project's own scope, where
    /// it's just the name.
    func pageLink(_ project: RootPath?, from scope: TaskList.Scope) -> RootPath? {
        guard let project, scope != .project(project) else { return nil }
        return project
    }

    /// Focus Project: kept by the app, nothing written (question 76). It
    /// joins the queue as a block does, asking Focus Now or Focus Next
    /// under the group's line when its card has a focus already.
    func focusProject(_ project: RootPath, from group: String, behind current: IndexedItem?) {
        focusBlock(.project(project), from: group, behind: current)
    }

    func unfocusProject(_ project: RootPath) {
        guard kept.projects.contains(project) else { return }
        changeKept { $0.projects.remove(project) }
    }

    // MARK: The #p0s as the focus

    /// Where Focus on Today's p0 card asks Focus Now or Focus Next.
    nonisolated static let p0CardID = "p0card"

    /// Focus, from Today's p0 card or the menu bar mark's menu: kept by the
    /// app, nothing written, and live. It joins the queue as a block does,
    /// the p0 card asking Focus Now or Focus Next when Today's card has a
    /// focus already (questions 48–51).
    func focusP0s(behind current: IndexedItem?) {
        focusBlock(.p0s, from: Self.p0CardID, behind: current)
    }

    /// Today's card focus, which the menu bar's Focus Now and Focus Next
    /// place it against; nil when there's none, or it's the #p0s already.
    func todayFocus() -> IndexedItem? {
        list(.today)?.focus.flatMap { TaskList.Key($0) == TaskList.p0Key ? nil : $0 }
    }

    func unfocusP0s() {
        guard kept.p0s else { return }
        changeKept { $0.p0s = false }
    }

    /// A kept focus changed and saved, with ⌘Z to put it back; `withWrite`
    /// when it ends with the write just made, so one ⌘Z takes back both.
    func changeKept(withWrite: Bool = false, _ change: (inout KeptFocus) -> Void) {
        let before = kept
        change(&kept)
        saveKept()
        library.recordAppSide(withWrite: withWrite) { [weak self] in
            self?.kept = before
            self?.saveKept()
        }
    }

    private func saveKept() {
        UserDefaults.app.set(try? JSONEncoder().encode(kept), forKey: Self.keptKey)
    }

    /// The section, file, failed-tests or #p0s focus this change leaves
    /// with nothing open, read before it's written. Lowering or snoozing
    /// the last #p0 ends that focus too (question 54); a `#p0` the line
    /// keeps from its heading isn't lowered by clearing its own.
    func endedBlock(_ item: IndexedItem, _ mutation: Mutation) -> TaskList.EndedBlock? {
        guard let snapshot = library.snapshot else { return nil }
        let test: TestState?
        switch mutation {
        case .complete, .completeInPost: test = nil
        case .setTest(let state): test = state
        case .setPriority(let priority) where (priority ?? Item.priority(in: item.item.inheritedTags)) != .p0:
            return TaskList.endingP0s(item, kept: kept, in: snapshot)
        case .snooze:
            return TaskList.endingP0s(item, kept: kept, in: snapshot)
        default: return nil
        }
        return TaskList.ending(item, test: test, kept: kept, in: snapshot)
    }

    /// A block focus ended through its rows: its group's card offers what's
    /// next (question 21), unless the tick already made an offer there. A
    /// failed-tests focus is let go, in the same ⌘Z as the write.
    func blockEnded(_ ended: TaskList.EndedBlock) {
        if ended.key == TaskList.testsKey(ended.file) {
            changeKept(withWrite: true) { $0.tests.removeAll { $0.file == ended.file } }
        }
        // The #p0s end with their last, and Today's card offers what's next.
        let p0s = ended.key == TaskList.p0Key
        if p0s, kept.p0s { changeKept(withWrite: true) { $0.p0s = false } }
        // A file's focus moves on with no what's-next offer (question 183):
        // to the next focus, or, with none, back to "What is your focus
        // today?". Only a test file's failed tests are still offered.
        if ended.key == TaskList.fileKey(ended.file) {
            for id in ["today", "all", ended.group] { prompts.reopen(id) }
            promptsChanged += 1
            savePrompts()
            if ended.failed.isEmpty { return }
        }
        guard offers[ended.group] == nil else { return }
        offers[ended.group] = Finished(key: ended.key, fromRow: true, ended: ended)
        if p0s {
            leadOffer = ended.group
            if detailItem.map(TaskList.Key.init) == TaskList.p0Key { closeDetail() }
        }
        saveOffers()
    }

    /// Ticking a kept file's last open task ends its focus, unless it's a
    /// post, whose focus lasts until it's published (question 85).
    func endsKeptFile(_ item: IndexedItem, _ mutation: Mutation) -> Bool {
        let ends = switch mutation {
        case .complete, .completeInPost: true
        case .setTest(let state): state != .notRun
        default: false
        }
        guard ends, kept.files.contains(item.file), !isPost(item.file), let snapshot = library.snapshot else { return false }
        let key = TaskList.Key(item)
        return !snapshot.items.contains { $0.file == item.file && TaskList.Key($0) != key && SectionFocus.isOpenTask($0.item) }
    }

    /// Ticking a task in a file that's the focus: once the file has no open
    /// tasks, the same write takes its `#focus` line out, so one ⌘Z undoes
    /// both (question 23). Not a post's: its focus lasts until it's
    /// published or removed (question 42). A section that's the focus ends
    /// the same way, its heading's `#focus` taken off, a post's included;
    /// in a test file, once every test in it has run (Focus a block, 52).
    func finishingFocus(_ item: IndexedItem, _ mutation: Mutation) -> [FileChange] {
        let ends = switch mutation {
        case .complete, .completeInPost: true
        case .setTest(let state): state != .notRun
        default: false
        }
        guard ends else { return [] }
        let path = item.item.path
        var changes: [FileChange] = []
        if library.snapshot?.headings[item.file]?.contains(where: { $0.focus && $0.contains(item.item.line) }) == true {
            changes.append(FileChange(item.file, .edit { text in .success(SectionFocus.finishing(text, path: path)) }))
        }
        if isFocusFile(item.file), !isPost(item.file) {
            changes.append(FileChange(item.file, .edit { text in
                let open = DocumentParser.parse(text, path: path).items.contains(where: SectionFocus.isOpenTask)
                return .success(open ? text : FileFocus.removing(from: text) ?? text)
            }))
        }
        return changes
    }

    // MARK: A section or file as the focus

    /// What Focus Section and Focus File tag (docs/design/focus.md, Focus a block).
    enum Block: Equatable {
        case section(RootPath, SectionFocus.Heading)
        case file(RootPath)
        case project(RootPath)
        /// Every open `#p0`, from Today's p0 card or the menu bar mark.
        case p0s

        var key: TaskList.Key {
            switch self {
            case .section(let file, let heading): TaskList.sectionKey(file, heading: heading.title)
            case .file(let file): TasksController.fileKey(file)
            case .project(let project): TaskList.projectKey(project)
            case .p0s: TaskList.p0Key
            }
        }
    }

    /// Focus Section or Focus File, from a section heading's menu. It joins
    /// the queue as a task does: with a focus already on the group's card,
    /// the heading asks Focus Now or Focus Next; without one, it's one write.
    func focusBlock(_ block: Block, from section: String, behind current: IndexedItem?) {
        guard let current, TaskList.Key(current) != block.key else { return writeBlock(block) }
        refusal = nil
        confirmingFocus = nil
        confirmingBlock = (section, block, current)
    }

    func focusBlockNext(_ block: Block, behind current: IndexedItem) {
        confirmingBlock = nil
        prompts.place(block.key, behind: TaskList.Key(current), on: FocusPrompts.day(Date()))
        savePrompts()
        writeBlock(block)
    }

    func focusBlockNow(_ block: Block, ahead current: IndexedItem) {
        confirmingBlock = nil
        let day = FocusPrompts.day(Date())
        prompts.place(block.key, behind: nil, on: day)
        prompts.place(TaskList.Key(current), behind: block.key, on: day)
        prompts.chose(block.key, on: day)
        savePrompts()
        writeBlock(block)
    }

    private func writeBlock(_ block: Block) {
        confirmingBlock = nil
        switch block {
        case .section(let file, let heading):
            perform("Focus", key: block.key, [FileChange(file, .edit { text in
                SectionFocus.adding(to: text, heading: heading.title, near: heading.line).map { .success($0) }
                    ?? .failure(.notApplicable("It's the focus already."))
            })])
        case .file(let file):
            focusFile(file)
        case .project(let project):
            if !kept.projects.contains(project) { changeKept { $0.projects.insert(project) } }
        case .p0s:
            if !kept.p0s { changeKept { $0.p0s = true } }
        }
    }

    /// Copy (docs/design/tasks.md, Copy on everything that can be focused):
    /// `body` on the clipboard after a `␣⌘ Copy · in <scope>` line, which
    /// files it under its project on the Clipboard tab.
    func copy(_ body: String, project: RootPath?) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(CopyText.filed(body, in: project.map(projectName)), forType: .string)
    }

    /// An item's text as its row shows it, tags out.
    func copy(_ item: IndexedItem) {
        copy(CopyText.untagged(item.item.displayText), project: item.project)
    }

    /// The #p0s focus: "#p0 tasks", then each open one, unfiled, since
    /// they're from every project.
    func copyP0s() {
        guard let snapshot = library.snapshot else { return }
        copy(title: "#p0 tasks", items: TaskList.p0s(in: snapshot), project: nil)
    }

    /// A section, file, phase or project: its title, then its open items.
    func copy(title: String, items: [IndexedItem], project: RootPath?) {
        copy(CopyText.group(title: title, items: items.filter { !$0.item.isDone }.map(\.item.displayText)), project: project)
    }

    /// A section heading's focus items: Focus Section (Remove Focus once
    /// it's the focus) when it's a `##` or deeper heading, then Focus File
    /// (Remove Focus from File), which a published post never offers; then
    /// Copy, in its own group.
    func blockActions(_ section: TaskList.Section, in group: TaskList.Group) -> [HeadingAction] {
        var actions: [HeadingAction] = []
        if let heading = section.block {
            let block = Block.section(section.file, heading)
            actions.append(heading.focus ? HeadingAction(title: "Remove Focus") { [weak self] in self?.unfocusBlock(block) }
                : HeadingAction(title: "Focus Section") { [weak self] in
                    self?.focusBlock(block, from: section.id, behind: group.focus)
                })
        }
        let file = section.file
        if isFocusFile(file) {
            actions.append(HeadingAction(title: "Remove Focus from File") { [weak self] in self?.unfocusFile(file) })
        } else if library.snapshot?.post(at: file)?.isDraft != false {
            actions.append(HeadingAction(title: "Focus File") { [weak self] in
                self?.focusBlock(.file(file), from: section.id, behind: group.focus)
            })
        }
        actions.append(HeadingAction(title: "Copy", perform: { [weak self] in
            self?.copy(title: section.title, items: section.rows, project: group.project)
        }, divided: !actions.isEmpty))
        return actions
    }

    /// Where a phase's Focus Now or Focus Next is asked.
    nonisolated static func phaseID(_ index: Int, of section: TaskList.Section) -> String {
        "\(section.id)#phase\(index)"
    }

    /// A phase line's menu: Focus Phase (Remove Focus once it's the focus),
    /// which tags the phase's `##` heading as Focus Section does, then
    /// Squash Done for the phase's finished items (questions 79 and 80).
    func phaseActions(_ index: Int, of section: TaskList.Section, in group: TaskList.Group) -> [HeadingAction] {
        guard let phases = section.phases, phases.indices.contains(index),
              let heading = library.snapshot?.headings[section.file]?.first(where: { $0.line == phases[index].line }) else { return [] }
        let block = Block.section(section.file, heading)
        var actions = [heading.focus ? HeadingAction(title: "Remove Focus") { [weak self] in self?.unfocusBlock(block) }
            : HeadingAction(title: "Focus Phase") { [weak self] in
                self?.focusBlock(block, from: Self.phaseID(index, of: section), behind: group.focus)
            }]
        let rows = (section.rows + section.folded).filter { section.phase(of: $0) == index }
        actions.append(HeadingAction(title: "Copy", perform: { [weak self] in
            self?.copy(title: phases[index].name, items: rows, project: group.project)
        }, divided: true))
        let finished = rows.filter(\.item.isDone)
        if !finished.isEmpty {
            actions.append(HeadingAction(title: "Squash Done", perform: { [weak self] in self?.squash(finished) }, divided: true))
        }
        // Once it's all done, for as long as it has more than one done line.
        if Self.canSquash(phases[index]) {
            actions.append(HeadingAction(title: "Squash Phase…", perform: { [weak self] in self?.openPhaseSquash(index, of: section) },
                                         divided: finished.isEmpty))
        }
        return actions
    }

    /// Remove Focus: the heading's `#focus`, or the file's line.
    func unfocusBlock(_ block: Block) {
        switch block {
        case .section(let file, let heading):
            perform("Remove Focus", key: block.key, [FileChange(file, .edit { text in
                SectionFocus.removing(from: text, heading: heading.title, near: heading.line).map { .success($0) }
                    ?? .failure(.notApplicable("It isn't the focus."))
            })])
        case .file(let file):
            unfocusFile(file)
        case .project(let project):
            unfocusProject(project)
        case .p0s:
            unfocusP0s()
        }
    }

    /// ⌘Z. A refusal shows on a row from the file it would have changed,
    /// when one is in view; otherwise `elsewhere` takes it to the row's
    /// view, and with nowhere to show it, it beeps.
    /// `shown` is the list in view, held while the undo is read back, and
    /// longer if it reopens or finishes a row that then moves.
    func undo(visible: [IndexedItem], shown: TaskList? = nil, elsewhere: @escaping (RootPath, RefusalText) -> Void) {
        unsnoozed = nil
        refusal = nil
        retryOnLine = nil
        if let shown { holdInPlace(shown, flipping: nil) }
        Task {
            guard let refused = await library.undoLast() else { return undid() }
            hold = nil
            guard let text = RefusalText(refused, rootName: rootName, rootURL: rootURL), let file = refused.file else { return NSSound.beep() }
            if let row = visible.first(where: { $0.file == file }) {
                refusal = (TaskList.Key(row), text)
            } else {
                elsewhere(file, text)
            }
        }
    }

    /// Where a refusal for `file` can show: an open row from it (a done one
    /// otherwise), and the scope that lists it.
    func rowForRefusal(in file: RootPath) -> (scope: String, item: IndexedItem)? {
        guard let snapshot = library.snapshot else { return nil }
        let rows = snapshot.items.filter { $0.file == file && $0.item.kind != .principle }
        guard let item = rows.first(where: { !$0.item.isDone }) ?? rows.first else { return nil }
        let scope: TaskList.Scope = item.project.map { .project($0) } ?? .all
        return (scopeName(scope) ?? PanelState.allTasks, item)
    }

    /// Shows a refusal on a row, after the view has switched to it.
    func show(_ text: RefusalText, on item: IndexedItem) {
        refusal = (TaskList.Key(item), text)
    }

    /// Squash Done on a section, a group or the whole list: its finished
    /// rows roll off now. Nothing is written; ⌘Z brings them back.
    func squash(_ items: [IndexedItem]) {
        refusal = nil
        retryOnLine = nil
        guard let notices else {
            Task { await library.squash(items) }
            return
        }
        let part = SquashNotices.Part(count: items.count, automatic: false, sorted: items.count { $0.item.kind == .triage })
        notices.add(.tasks, part)
        Task {
            if let undo = await library.squash(items, undone: { notices.undid(.tasks, part: part.id) }) {
                notices.attach(.tasks, part: part.id, appSide: undo)
            } else {
                // It didn't happen, so the notice goes.
                notices.undid(.tasks, part: part.id)
            }
        }
    }

    /// Squash in Today: the finished rows, the old copies and the draft
    /// line go together, one notice counting them, and one Undo or ⌘Z
    /// bringing them back (questions 17, 47); also Stale's Finished block,
    /// without the draft.
    func squashToday(_ finished: [IndexedItem], clipboard: ClipboardController,
                     draft: (posts: PostsController, draft: PostsController.Draft)? = nil, in project: RootPath?) {
        guard let notices else { return }
        let copies = clipboard.squashOld(in: project)
        if let draft { draft.posts.squashDraft(draft.draft) }
        let file = draft?.draft.file
        let part = SquashNotices.Part(count: finished.count + copies.count + (draft == nil ? 0 : 1), automatic: false,
                                      copies: copies, draft: file)
        guard part.count > 0 else { return }
        notices.add(.today, part)
        let undone: @MainActor @Sendable () -> Void = { [clipboard, notices, posts = draft?.posts] in
            clipboard.undo(copies: copies)
            if let posts, let file { posts.unsquashDraft(file) }
            notices.undid(.today, part: part.id)
        }
        guard !finished.isEmpty else {
            notices.attach(.today, part: part.id, appSide: library.recordAppSide(undo: undone))
            return
        }
        Task {
            if let undo = await library.squash(finished, undone: undone) {
                notices.attach(.today, part: part.id, appSide: undo)
            } else {
                // The rows stayed, so the copies and draft come back too, and the notice goes.
                undone()
            }
        }
    }

    /// Squash Stale: stale or long-snoozed tasks leave Today and Stale until
    /// their line changes; nothing is written (question 33).
    func squashStale(_ items: [IndexedItem]) {
        guard !items.isEmpty else { return }
        guard let notices else {
            Task { await library.squashStale(items) }
            return
        }
        let part = SquashNotices.Part(count: items.count, automatic: false)
        notices.add(.stale, part)
        Task {
            if let undo = await library.squashStale(items, undone: { notices.undid(.stale, part: part.id) }) {
                notices.attach(.stale, part: part.id, appSide: undo)
            } else {
                notices.undid(.stale, part: part.id)
            }
        }
    }

    /// Snooze All: a snooze on each line, for a length from its menu, one
    /// write and one Undo (question 33; Snooze dates, round 2).
    func snoozeAll(_ items: [IndexedItem], until day: SnoozeDay?) {
        guard let first = items.first else { return }
        perform("Snooze All", key: TaskList.Key(first), items.map { .item($0.item, in: $0.root, .snooze(until: day)) })
    }

    /// Focus on Stale's Failed tests: each test file's failures, kept as
    /// the focus, the first file's leading.
    func focusFailed(_ items: [IndexedItem]) {
        var files: [RootPath] = []
        for item in items where !files.contains(item.file) { files.append(item.file) }
        for file in files.reversed() {
            if let failed = failedTests(in: file) { focusTests(failed) }
        }
    }

    /// Stale's other task block, in Today's scope (or the picked project):
    /// failed tests. Snoozed long moved to Today › Snoozed.
    func failedBlock(within project: RootPath?, now: Date = Date()) -> TaskList? {
        guard let snapshot = library.snapshot else { return nil }
        let list = TaskList.build(snapshot, scope: .all, kept: kept, pick: .failed, within: project, now: now)
        return list.groups.isEmpty ? nil : list
    }

    /// The Snoozed choice's list, in two blocks: Waking (dated, soonest
    /// first), then No date (`noDateBlock`, oldest first). Tasks' lists
    /// every snoozed item in its scope; Today's is a sample, what wakes in
    /// the next week and the undated snoozes past Stale after
    /// (docs/design/tasks.md, Snooze dates, round 2). Nil when nothing's
    /// snoozed there.
    func snoozedList(within project: RootPath?, sample: Bool, search: SearchQuery = SearchQuery(""),
                     now: Date = Date()) -> TaskList? {
        guard let snapshot = library.snapshot else { return nil }
        let stale = Self.staleBefore(now)
        let week = Calendar.current.date(byAdding: .day, value: 7, to: Calendar.current.startOfDay(for: now))
        func build(_ pick: TaskList.Pick) -> TaskList {
            TaskList.build(snapshot, scope: .all, search: search, clearFinished: Preferences.shared.clearFinished, kept: kept,
                           pick: pick, within: project, now: now)
        }
        let waking = build(.waking(before: sample ? week : nil))
        // Nothing snoozed is an empty list, never nil, which reads as the first scan.
        return TaskList.blocks([(nil, waking), (Self.noDateBlock, build(.undated(stale: stale, sample: sample)))]) ?? waking
    }
    static let noDateBlock = "no-date"

    /// Today › New's list, led by its Unsnoozed today block: what woke from
    /// a dated snooze today (Snooze dates, round 2, B).
    func withUnsnoozed(_ new: TaskList?, within project: RootPath?, search: SearchQuery, now: Date = Date()) -> TaskList? {
        guard let snapshot = library.snapshot else { return new }
        let woke = TaskList.build(snapshot, scope: .all, search: search, clearFinished: Preferences.shared.clearFinished,
                                  kept: kept, pick: .unsnoozed, within: project, now: now)
        guard !woke.groups.isEmpty else { return new }
        guard let new, !new.groups.isEmpty else { return TaskList.blocks([(Self.unsnoozedBlock, woke)]) }
        // The first block's list keeps New's own fields; the woken groups lead.
        var merged = TaskList.blocks([(nil, new), (Self.unsnoozedBlock, woke)]) ?? new
        let woken = merged.groups.filter { $0.block == Self.unsnoozedBlock }
        merged.groups = woken + merged.groups.filter { $0.block != Self.unsnoozedBlock }
        return merged
    }
    static let unsnoozedBlock = "unsnoozed"

    /// A list's rows, each once, without the card.
    static func listRows(of list: TaskList) -> [IndexedItem] {
        var seen = Set<TaskList.Key>()
        return list.groups.flatMap { $0.sections.flatMap(\.rows) }.filter { seen.insert(TaskList.Key($0)).inserted }
    }

    /// Today's finished rows, for Stale's Finished block: as the ⋮'s
    /// Squash in Today would take them.
    func todayFinished(within project: RootPath?) -> [IndexedItem] {
        list(.today, within: project)?.finished ?? []
    }

    /// After any undo: a focus reopened takes its offer away with it.
    func undid() {
        let open = Set(library.snapshot?.items.filter { !$0.item.isDone }.map(TaskList.Key.init) ?? [])
        dropOffers { open.contains($0) }
    }
}
