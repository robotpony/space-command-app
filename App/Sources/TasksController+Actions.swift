import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

extension TasksController {
    // MARK: Actions

    func toggle(_ item: IndexedItem) {
        // A file's focus has no box: it's done when its tasks are.
        guard item.fileFocus == nil else { return }
        if let state = item.item.testState { return stepTest(item, from: state) }
        let key = TaskList.Key(item)
        if item.item.isDone {
            finished.remove(key)
            dropOffers { $0 == key }
            write("Reopen", item, .reopen)
        } else {
            finished.insert(key)
            // In a post, a task kept in an HTML comment is taken out (`CommentTask`),
            // so the post's count remembers it.
            if isPost(item.file) {
                takenOut.insert(key)
                saveTakenOut()
            }
            // Refused, it isn't finished: its row goes back to open.
            write("Complete", item, isPost(item.file) ? .completeInPost : .complete,
                  onRefusal: { [weak self] in self?.finished.remove(key) })
        }
    }

    /// A test's box: a click steps through not run, pass and fail, and a
    /// fail's click passes it; ⌥-click fails it in one go, or clears a fail
    /// (docs/design/mocks/test-rounds.html, question 27).
    /// ⌥ as the click had it, not the keyboard's state now.
    private func stepTest(_ item: IndexedItem, from state: TestState) {
        let option = (NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags).contains(.option)
        let next = option ? (state == .fail ? .notRun : .fail) : state.next
        let key = TaskList.Key(item)
        // A passed test stays in view, as a finished task does, until it rolls off.
        if next == .pass { finished.insert(key) } else { finished.remove(key) }
        let title = switch next {
        case .notRun: "Clear Test"
        case .pass: "Pass Test"
        case .fail: "Fail Test"
        }
        write(title, item, .setTest(next), onRefusal: { [weak self] in
            if next == .pass { self?.finished.remove(key) }
        })
    }

    // MARK: Triage

    func openTriage(_ item: IndexedItem) {
        triageOpened.insert(TaskList.Key(item))
    }

    /// A `#triage` line's chip (docs/design/clipboard.md, Triage lists,
    /// decided): the line is copied into its project's PLAN.md, into the
    /// phase named for its heading (made after the plan's last phase the
    /// first time) for Plan, or under `## Future` for Later, and keeps
    /// where it went after it; Drop strikes it through. Another chip moves
    /// it, and the one picked takes it back. One ⌘Z, both files.
    func sortTriage(_ item: IndexedItem, as choice: TriageChoice) {
        let current = TriageRecord.read(item.item.text)
        let was = current?.choice
        let now: TriageChoice? = was == choice ? nil : choice
        let words = TriageRecord.itemText(item.item.text)
        let title = item.item.section
        let key = TaskList.Key(item)
        guard let project = item.project ?? library.snapshot?.project(containing: item.file) else {
            refusal = (key, RefusalText(message: "It isn't in a project, so there's no plan to sort it into."))
            return
        }
        let planFile = RootPath(root: project.root, path: project.path.isEmpty ? "PLAN.md" : project.path + "/PLAN.md")
        var record: TriageRecord? = switch now {
        case .later?: .later
        case .drop?: .dropped
        case .plan?, nil: nil
        }
        var changes: [FileChange] = []
        if [was, now].contains(where: { $0 == .plan || $0 == .later }) {
            let existing = url(of: planFile).flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            let from: String? = if case .planned(let phase)? = current { phase } else { nil }
            let edit: @Sendable (String) -> String? = { text in
                var text = text
                if was == .plan || was == .later {
                    guard let out = TriagePlan.removing(words, phase: from, in: text) else { return nil }
                    text = out
                }
                switch now {
                case .plan?: text = TriagePlan.plan(words, title: title, in: text).text
                case .later?: text = TriagePlan.later(words, in: text)
                case .drop?, nil: break
                }
                return text
            }
            if now == .plan {
                record = .planned(TriagePlan.record(TriagePlan.plan(words, title: title, in: existing ?? ClipboardController.newPlan).phase))
            }
            if existing != nil {
                changes.append(FileChange(planFile, .edit { text in
                    edit(text).map { .success($0) } ?? .failure(.notApplicable("It's no longer in the plan."))
                }))
            } else if let created = edit(ClipboardController.newPlan) {
                changes.append(FileChange(planFile, .create(created)))
            }
        }
        triageOpened.remove(key)
        let label = now.map { "Triage \($0.title)" } ?? "Triage"
        perform(label, key: key, [.item(item.item, in: item.root, .setTriage(record))] + changes)
    }
}
