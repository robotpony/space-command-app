import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

extension TasksController {
    // MARK: Keys

    /// The list's keys, taught by the right-click menu, not shown on rows.
    enum ListKey {
        case up, down, complete, priority(Priority), focus, snooze, open, peekBack, peekAhead

        /// Plain keys only: anything with ⌘, ⌥, ⌃ or ⇧ is the panel's or the app's.
        init?(_ event: NSEvent) {
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                .subtracting([.numericPad, .function, .capsLock])
            // ⌥← ⌥→ step the focus card, since plain arrows move through the rows.
            if modifiers == .option, event.keyCode == 123 || event.keyCode == 124 {
                self = event.keyCode == 123 ? .peekBack : .peekAhead
                return
            }
            guard modifiers.isEmpty else { return nil }
            switch event.keyCode {
            case 126: self = .up
            case 125: self = .down
            case 49: self = .complete
            case 36, 76: self = .open
            default:
                switch event.charactersIgnoringModifiers?.lowercased() {
                case "f": self = .focus
                case "s": self = .snooze
                case let digit?:
                    guard let priority = Int(digit).flatMap(Priority.init(rawValue:)) else { return nil }
                    self = .priority(priority)
                case nil: return nil
                }
            }
        }
    }

    /// The list's rows in order, each with its group.
    private func rows(of list: TaskList) -> [(item: IndexedItem, group: TaskList.Group)] {
        let card = list.p0Group
        return list.p0.map { ($0, card) } + list.groups.flatMap { group in group.sections.flatMap(\.rows).map { ($0, group) } }
    }

    /// The selected row, or the one now in its place when it has left the
    /// list (snoozed, or out of Today).
    func selection(in list: TaskList) -> Row? {
        selectedRow(in: rows(of: list)).map { Row($0.row.item, in: $0.row.group) }
    }

    private func selectedRow(in rows: [(item: IndexedItem, group: TaskList.Group)])
        -> (index: Int, row: (item: IndexedItem, group: TaskList.Group))? {
        guard let selected, !rows.isEmpty else { return nil }
        let index = selected.index(in: rows) ?? min(selectedIndex, rows.count - 1)
        return (index, rows[index])
    }

    /// A click on a row selects it, as the arrow keys do.
    func select(_ item: IndexedItem, in group: TaskList.Group, of list: TaskList) {
        let row = Row(item, in: group)
        selectedIndex = rows(of: list).firstIndex { Row($0.item, in: $0.group) == row } ?? selectedIndex
        selected = row
    }

    /// The progress line's counts: tasks in the list and on its cards, each once, done over
    /// all. Ideas aren't progress, nor are a test file's items (a checklist
    /// worked through in a sitting), and snoozed items are set aside.
    /// Finished rows count until they roll off.
    static func progress(of list: TaskList) -> (done: Int, total: Int) {
        var seen = Set<TaskList.Key>()
        var done = 0
        let cards = ([list.focus] + list.groups.map(\.focus)).compactMap(\.self)
        // A plan's other phases aren't listed, but they're still the scope's tasks.
        for item in cards + list.groups.flatMap({ $0.sections.flatMap { $0.rows + $0.folded } })
        where item.item.kind != .idea && !item.item.isSnoozed && !ShowFile.tests.matches(item.item.path)
            && seen.insert(TaskList.Key(item)).inserted {
            if item.item.isDone { done += 1 }
        }
        return (done, seen.count)
    }

    /// Esc. False when nothing was selected.
    @discardableResult
    func clearSelection() -> Bool {
        guard selected != nil else { return false }
        selected = nil
        return true
    }

    /// Arrows move, starting from the top or the bottom; Space completes;
    /// 0–4 set priority, and the current one clears it; F focuses or takes
    /// focus away; S snoozes or unsnoozes; Return opens, or picks while picking a focus.
    /// False leaves the key to the panel, which beeps.
    func press(_ key: ListKey, in live: TaskList) -> Bool {
        // The list as drawn: during a completion's hold, the held one, so
        // ↓ and Space act on the rows the highlight is among.
        let list = displayed(live)
        let rows = rows(of: list)
        let current = selectedRow(in: rows)
        switch key {
        case .up, .down:
            guard !rows.isEmpty else { return false }
            let next = switch (key, current?.index) {
            case (.up, let index?): max(index - 1, 0)
            case (_, let index?): min(index + 1, rows.count - 1)
            case (.up, nil): rows.count - 1
            default: 0
            }
            selectedIndex = next
            selected = Row(rows[next].item, in: rows[next].group)
            return true
        case .peekBack, .peekAhead:
            if case .peekBack = key { return step(-1, in: list) }
            return step(1, in: list)
        default:
            break
        }
        // While a row asks where its focus goes, Return is Focus Next, the
        // primary.
        if case .open = key, let asking = confirmingBlock {
            focusBlockNext(asking.block, behind: asking.current)
            return true
        }
        if case .open = key, let asking = confirmingFocus,
           let (item, group) = rows.first(where: { TaskList.Key($0.item) == asking }), let focus = group.focus {
            focusNext(item, behind: focus)
            return true
        }
        guard let (index, (item, row)) = current else { return false }
        selectedIndex = index
        selected = Row(item, in: row)
        // A row on the p0 card acts as its row in its group does.
        let group = home(of: item, in: row, of: list)
        // Tracked in another project: Return goes there; nothing changes here.
        if let project = trackedElsewhere(item, in: group) {
            guard case .open = key else { return false }
            goTo(item, in: project)
            return true
        }
        let isIdea = item.item.kind == .idea
        switch key {
        case .complete:
            // Let Go on an idea holds as a tick does.
            finishRow(item, in: group, of: list)
        case .priority(let priority):
            setPriority(item, item.item.priority == priority ? nil : priority)
        case .focus:
            // An idea is never the focus; make it a task first.
            guard !isIdea else { return false }
            if asideTitle(item) != nil {
                toggleSnooze(item)
            } else {
                item.item.isFocus ? unfocus(item) : focus(item, behind: group.focus)
            }
        case .snooze:
            guard snoozeTitle(item) != nil else { return false }
            toggleSnooze(item)
        case .open:
            if picking != nil, !isIdea, !item.item.isDone { pick(item) } else { open(item) }
        case .up, .down, .peekBack, .peekAhead:
            break
        }
        return true
    }
}
