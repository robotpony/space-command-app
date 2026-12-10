import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

extension TasksController {
    // MARK: New Round

    /// New Round's confirm row, open on one test file (docs/design/mocks/test-rounds.html).
    struct RoundDraft {
        let file: RootPath
        /// For the next round, from the top CHANGELOG.md entry; editable.
        var version: String
        let fromChangelog: Bool
        var clearResults = true
        let summary: TestRound.Summary
        /// Where failures are logged: BUGS.md (or ISSUES.md), else TODO.md.
        let bugs: RootPath
        let bugsExists: Bool
        /// Failures already logged there and still open, by label.
        let logged: Set<String>
        /// The failures to log, by label: all but the logged ones, at first.
        var picked: Set<String>
        var refusal: RefusalText?
    }

    /// Opens New Round on a test file, reading it and its neighbours as they stand.
    func openRound(_ file: RootPath) {
        guard let url = url(of: file), let text = try? String(contentsOf: url, encoding: .utf8) else { return NSSound.beep() }
        let summary = TestRound.summary(of: text, path: file.path)
        guard !summary.tests.isEmpty else { return NSSound.beep() }
        let folder = url.deletingLastPathComponent()
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
        func existing(_ known: WellKnownFile) -> String? { names.first { known.matches($0) } }
        let bugsName = existing(.bugs) ?? existing(.todo)
        let dir = (file.path as NSString).deletingLastPathComponent
        let bugs = RootPath(root: file.root, path: (dir as NSString).appendingPathComponent(bugsName ?? "TODO.md"))
        let bugsText = bugsName.flatMap { try? String(contentsOf: folder.appending(path: $0), encoding: .utf8) }
        let logged = Set(summary.failed.filter { test in bugsText.map { TestRound.isLogged(test, in: $0, path: bugs.path) } ?? false }
            .map(\.label))
        let changelog = Self.changelogVersion(above: folder, root: library.url(of: file.root))
        round = RoundDraft(file: file, version: changelog ?? summary.ran ?? "", fromChangelog: changelog != nil,
                           summary: summary, bugs: bugs, bugsExists: bugsName != nil, logged: logged,
                           picked: Set(summary.failed.map(\.label)).subtracting(logged))
    }

    /// The top CHANGELOG.md entry's version, from the folder or the nearest one above it in the root.
    private static func changelogVersion(above folder: URL, root: URL?) -> String? {
        var folder = folder.standardizedFileURL
        let top = root?.standardizedFileURL.path(percentEncoded: false)
        while true {
            if let text = try? String(contentsOf: folder.appending(path: "CHANGELOG.md"), encoding: .utf8),
               let version = ChangelogEntry.latest(in: text)?.version { return version }
            guard let top, folder.path(percentEncoded: false).count > top.count else { return nil }
            folder = folder.deletingLastPathComponent()
        }
    }

    func editRound(_ change: (inout RoundDraft) -> Void) {
        guard var draft = round else { return }
        change(&draft)
        round = draft
    }

    func cancelRound() {
        round = nil
    }

    /// One write, one undo: the test file for the next round, and the picked
    /// failures logged as open bugs, both or neither.
    func confirmRound() {
        guard let draft = round else { return }
        let version = draft.version.trimmingCharacters(in: .whitespaces)
        let date = Self.roundDate.string(from: .now)
        let (clear, path) = (draft.clearResults, draft.file.path)
        var changes = [FileChange(draft.file, .edit { text in
            TestRound.newRound(text, path: path, version: version, date: date, clearResults: clear)
        })]
        let failures = draft.summary.failed.filter { draft.picked.contains($0.label) && !draft.logged.contains($0.label) }
        if !failures.isEmpty {
            let (ran, bugsPath) = (draft.summary.ran, draft.bugs.path)
            changes.append(draft.bugsExists
                ? FileChange(draft.bugs, .edit { .success(TestRound.logging(failures, ran: ran, in: $0, path: bugsPath)) })
                : FileChange(draft.bugs, .create(TestRound.logging(failures, ran: ran, in: nil, path: bugsPath))))
        }
        Task {
            if let refused = await library.perform("New Round", changes) {
                editRound { $0.refusal = RefusalText(refused, rootName: rootName, rootURL: rootURL) }
            } else {
                round = nil
            }
        }
    }

    // MARK: Squash Phase

    /// Squash Phase's card, open under one phase's line: the line it would
    /// write, to edit first (docs/design/tasks.md, Auto-squash finished phases).
    struct PhaseSquashDraft {
        let file: RootPath
        let phase: String
        /// The phase heading's line when the card opened.
        let line: Int
        var text: String
        let replaces: Int
        var refusal: RefusalText?
    }

    /// A finished phase with more than one done line to fold.
    static func canSquash(_ phase: Plan.Phase) -> Bool {
        phase.isComplete && phase.done > 1
    }

    /// Opens the card on a phase, from the file as it stands.
    func openPhaseSquash(_ index: Int, of section: TaskList.Section) {
        guard let phases = section.phases, phases.indices.contains(index), let url = url(of: section.file),
              let text = try? String(contentsOf: url, encoding: .utf8),
              let preview = PhaseSquash.preview(text, phase: phases[index].name, near: phases[index].line)
        else { return NSSound.beep() }
        squashing = PhaseSquashDraft(file: section.file, phase: phases[index].name, line: phases[index].line,
                                     text: preview.line, replaces: preview.replaces)
    }

    func editPhaseSquash(_ text: String) {
        squashing?.text = text
        squashing?.refusal = nil
    }

    func cancelPhaseSquash() {
        squashing = nil
    }

    /// One write, one undo: ⌘Z takes it back in turn, and the notice's
    /// Undo out of turn.
    func confirmPhaseSquash() {
        guard let draft = squashing, !draft.text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let (phase, line, written) = (draft.phase, draft.line, draft.text)
        let change = FileChange(draft.file, .edit { text in PhaseSquash.squash(text, phase: phase, near: line, to: written) })
        Task {
            switch await library.performing("Squash Phase", [change]) {
            case .failure(let refused):
                squashing?.refusal = RefusalText(refused, rootName: rootName, rootURL: rootURL)
            case .success(let id):
                squashing = nil
                guard let notices else { return }
                let part = SquashNotices.Part(count: draft.replaces, automatic: false, change: id, phase: phase)
                notices.add(.phase, part)
                // On the undo list as the write is, so ⌘Z takes the notice too.
                let undo = library.recordAppSide(withWrite: true) { [notices] in notices.undid(.phase, part: part.id) }
                notices.attach(.phase, part: part.id, appSide: undo)
            }
        }
    }

    private static let roundDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    /// Checking off the card's focus, which then offers the next one, on
    /// its group's card and, from Today or All tasks, on theirs.
    func finishFocus(_ item: IndexedItem, in list: TaskList) {
        holdInPlace(list, flipping: item)
        if let group = list.focusGroup, !item.item.isDone {
            offers[group] = Finished(key: TaskList.Key(item), fromRow: false)
            if list.promptID == "today" || list.promptID == "all" { leadOffer = group }
            saveOffers()
        }
        toggle(item)
    }

    /// Checking off a row that's its group's focus offers too, on the
    /// group's card, as checking off the card does, and in All tasks on
    /// its card. A second focus offers nothing, since the card has one.
    func finishRow(_ item: IndexedItem, in group: TaskList.Group, of list: TaskList) {
        // From the p0 card: as from the item's row in its group.
        if group.id == TaskList.p0GroupID, case let home = home(of: item, in: group, of: list), home.id != group.id {
            return finishRow(item, in: home, of: list)
        }
        // The card's own item, as a row: the same tick as the card's, so
        // the pause and the offer run once.
        if let focus = list.focus, TaskList.Key(focus) == TaskList.Key(item) { return finishFocus(item, in: list) }
        holdInPlace(list, flipping: item)
        if let focus = group.focus, TaskList.Key(focus) == TaskList.Key(item), !item.item.isDone {
            offers[group.id] = Finished(key: TaskList.Key(item), fromRow: true)
            if list.promptID == "all" { leadOffer = group.id }
            saveOffers()
        }
        toggle(item)
    }

    func dropOffers(where drop: (TaskList.Key) -> Bool) {
        offers = offers.filter { !drop($0.value.key) }
        if let lead = leadOffer, offers[lead] == nil { leadOffer = nil }
        saveOffers()
    }

    func saveOffers() {
        UserDefaults.app.set(try? JSONEncoder().encode(offers), forKey: Self.offersKey)
        UserDefaults.app.set(leadOffer, forKey: Self.leadOfferKey)
    }

    func setPriority(_ item: IndexedItem, _ priority: Priority?) {
        write("Set Priority", item, .setPriority(priority))
    }

    /// Every open, unsnoozed `#p0` item, a heading's `#p0` included: what
    /// the menu bar's dot and Today's p0 card show, by folder, then file
    /// and line. Test lines aren't counted, as in the #p0s focus
    /// (questions 57 and 74). The tagged heading itself isn't one: it's the section its
    /// items show under, as for focus.
    static func p0(in snapshot: IndexSnapshot) -> [IndexedItem] {
        snapshot.items
            .filter { $0.item.priority == .p0 && !$0.item.isDone && !$0.item.isSnoozed && $0.item.source != .taggedHeading
                && $0.item.testState == nil }
            .sorted { ($0.root, $0.item.path, $0.item.lineNumber) < ($1.root, $1.item.path, $1.item.lineNumber) }
    }

    /// Snooze for Settings › Tasks › Snooze for's length, or Unsnooze on a
    /// snoozed item (S toggles; docs/design/tasks.md, Snooze dates, round 2).
    func toggleSnooze(_ item: IndexedItem) {
        if item.item.isSnoozed {
            unsnooze(item)
        } else {
            snooze(item, for: Preferences.shared.snoozeFor)
        }
    }

    /// Snooze for a length from the Snooze menus.
    func snooze(_ item: IndexedItem, for length: SnoozeLength) {
        snooze(item, until: length.day())
    }

    /// Snooze until the start of `day`, or with nil until it's taken off.
    /// A snooze already on the line is replaced.
    func snooze(_ item: IndexedItem, until day: SnoozeDay?) {
        write("Snooze", item, .snooze(until: day))
    }

    /// Unsnooze: the line's snooze tag goes, its date with it, and the row
    /// leaves the snoozed lists with a line and Undo.
    func unsnooze(_ item: IndexedItem) {
        write("Unsnooze", item, .unsnooze) { [weak self] in
            guard let self else { return }
            unsnoozes += 1
            unsnoozed = (item.item.anchor.text, unsnoozes)
        }
    }

    /// The Unsnoozed line's ✕, or the view it was in left behind.
    func dismissUnsnoozed() { unsnoozed = nil }

    /// The Unsnoozed line's Undo: the snooze back, as ⌘Z would.
    func undoUnsnooze() {
        unsnoozed = nil
        undo(visible: [], elsewhere: { _, _ in NSSound.beep() })
    }

    /// The Snooze menu's lengths, the default (S) among them: Tomorrow, In
    /// a Week, In a Month, then No Date; 2 Days only when it's the default.
    static var snoozeLengths: [SnoozeLength] {
        let fixed: [SnoozeLength] = [.oneDay, .oneWeek, .oneMonth]
        let chosen = Preferences.shared.snoozeFor
        return chosen == .twoDays ? [.oneDay, .twoDays, .oneWeek, .oneMonth] : fixed
    }

    /// The day a length wakes, as the Snooze menus show it: "Tue, Dec 8".
    static func snoozeDayText(_ day: SnoozeDay) -> String {
        day.start().formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// "Snooze" or "Unsnooze", or nil for an item snoozed only by its
    /// heading: the heading's `#snooze` is the one to take off.
    func snoozeTitle(_ item: IndexedItem) -> String? {
        guard item.item.isSnoozed else { return "Snooze" }
        return item.item.tags.contains { $0.role == .snooze } ? "Unsnooze" : nil
    }

    /// Make a Task: `#idea` becomes `#todo` in place, and the ring a box.
    func makeTask(_ item: IndexedItem) {
        write("Make a Task", item, .makeTask)
    }
}
