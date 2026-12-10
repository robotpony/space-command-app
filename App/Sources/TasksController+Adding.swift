import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

extension TasksController {
    // MARK: Adding

    /// The + on a group line opens its new-task row, or closes it.
    func toggleAdding(_ group: TaskList.Group) {
        refusal = nil
        addingHere = nil
        addingPhase = nil
        addingSeed += 1
        adding = adding == group.id ? nil : group.id
    }

    /// Rename…: its card opens under the project's card or in its group, and
    /// any new-task row gives way to it.
    func startRenaming(_ project: RootPath, inGroup: Bool) {
        stopAdding()
        renaming = RenameTarget(project: project, inGroup: inGroup)
    }

    /// A group line's Add Task Here: its + row, opened (never closed).
    func startAdding(_ group: TaskList.Group) {
        guard adding != group.id || addingHere != nil else { return }
        refusal = nil
        addingHere = nil
        addingPhase = nil
        addingSeed += 1
        adding = group.id
    }

    /// Right-click's Add Task Here: the group's row, on that section.
    func addHere(_ group: TaskList.Group, _ section: TaskList.Section, phase: String? = nil) {
        refusal = nil
        addingHere = section
        addingPhase = phase
        addingSeed += 1
        adding = group.id
    }

    /// The section last used in a file, by its heading; `.top` the first time.
    func lastPlacement(_ file: RootPath) -> NewTask.Placement {
        let used = UserDefaults.app.dictionary(forKey: Self.newTaskSectionsKey) as? [String: String] ?? [:]
        return used["\(file.root)/\(file.path)"].map { $0.isEmpty ? .top : .section($0) } ?? .top
    }

    private func remember(_ placement: NewTask.Placement, for file: RootPath) {
        // Only Add Task Here reaches a tagged heading; the file's default stands.
        if case .heading = placement { return }
        var used = UserDefaults.app.dictionary(forKey: Self.newTaskSectionsKey) as? [String: String] ?? [:]
        used["\(file.root)/\(file.path)"] = switch placement {
        case .top: ""
        case .section(let name): name
        case .heading: nil
        }
        UserDefaults.app.set(used, forKey: Self.newTaskSectionsKey)
    }

    /// Esc. False when no row was open.
    @discardableResult
    func stopAdding() -> Bool {
        guard adding != nil else { return false }
        adding = nil
        addingHere = nil
        addingPhase = nil
        return true
    }

    /// Where a group's + writes, and whether the file is there yet.
    struct NewTaskTarget: Equatable {
        var file: RootPath
        var exists: Bool
        var name: String { (file.path as NSString).lastPathComponent }
    }

    /// A project's tasks go to the file the setting names, in its top
    /// folder, made only once you say so. A vault or a folder's loose items
    /// get the + only when that file is already there; a tag's group, never.
    func newTaskTarget(_ group: TaskList.Group) -> NewTaskTarget? {
        guard let folder = group.project ?? group.folder else { return nil }
        let name = Preferences.shared.newTasksName
        let file = RootPath(root: folder.root, path: folder.path.isEmpty ? name : folder.path + "/" + name)
        let exists = url(of: file).map { FileManager.default.fileExists(atPath: $0.path) } ?? false
        let isVault = group.project.flatMap { library.snapshot?.project($0) }?.project.isVaultOnly ?? false
        guard exists || group.project != nil && !isVault else { return nil }
        return NewTaskTarget(file: file, exists: exists)
    }

    /// The files a group's tasks come from, for sending one task elsewhere.
    func taskFiles(_ group: TaskList.Group) -> [RootPath] {
        var seen = Set<RootPath>()
        return group.sections.map(\.file).filter { seen.insert($0).inserted }
    }

    /// Writes `- [ ] text #todo` to the file, where `placement` says when
    /// it has sections, making it when `creating`. Nil when it was
    /// written; otherwise why not, naming the section as `named`. A
    /// section that's used is remembered.
    func addTask(_ line: String, to file: RootPath, at placement: NewTask.Placement?, named: String?,
                 creating: Bool) async -> RefusalText? {
        refusal = nil
        let gone = "No such section."
        let change = creating
            ? FileChange(file, .create(NewTask.appending(line, to: "") ?? line + "\n"))
            : FileChange(file, .edit { text in
                NewTask.appending(line, to: text, at: placement ?? .top).map { .success($0) } ?? .failure(.notApplicable(gone))
            })
        guard let refused = await library.perform("Add Task", [change]) else {
            if let placement { remember(placement, for: file) }
            return nil
        }
        if case .notApplicable(_, gone) = refused, let name = named {
            return RefusalText(message: "\((file.path as NSString).lastPathComponent) has no “\(name)” section now. Nothing was added.")
        }
        return RefusalText(refused, rootName: rootName, rootURL: rootURL)
            ?? RefusalText(message: "Couldn't add it to \((file.path as NSString).lastPathComponent).", open: file)
    }

    /// Ignore on "Ignore test folders?": the folders go in the project's
    /// `.spacecommand.toml` ignores, made if it isn't there, through the
    /// Writer. A refusal shows in place of the card's choices.
    func ignore(_ suggestion: TestFolderSuggestion) {
        let ref = suggestion.project
        let file = RootPath(root: ref.root, path: ref.path.isEmpty ? ".spacecommand.toml" : ref.path + "/.spacecommand.toml")
        let entries = suggestion.folders.map { $0 + "/" }
        // A folder's own is a test run's own with --config-dir.
        let at = ref.path.isEmpty ? library.url(of: ref.root).map(Library.configURL(of:)) : url(of: file)
        let exists = at.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
        let kind: FileChange.Kind = exists ? .edit { ConfigEditor.addIgnores(entries, to: $0) }
                                           : .create(ConfigEditor.newFile(ignoring: entries))
        testFoldersRefusal = nil
        Task {
            guard let refused = await library.perform("Ignore Test Folders", [FileChange(file, kind)]) else { return }
            testFoldersRefusal = RefusalText(refused, rootName: rootName, rootURL: rootURL)
        }
    }

    func open(_ item: IndexedItem) {
        opener.open(item.file, line: item.item.lineNumber, anchor: item.item.anchor)
    }

    func open(_ file: RootPath, line: Int? = nil) {
        opener.open(file, line: line)
    }

    /// Wiki links in `root`'s rows: a note opens only when its name matches
    /// one Markdown file in that root, as Obsidian matches it; otherwise the
    /// link is plain text, never a guess.
    func wikiNotes(_ root: RootID) -> WikiNotes? {
        guard let base = library.url(of: root), let notes = library.snapshot?.notes[root] else { return nil }
        return WikiNotes(resolve: { WikiLink.resolve($0, among: notes).map { base.appending(path: $0) } },
                         open: { [opener] in opener.open($0, root: base) })
    }

    func url(of file: RootPath) -> URL? {
        library.url(of: file.root).map { $0.appending(path: file.path) }
    }

    func resolveInterrupted(_ write: InterruptedWrite, restore: Bool) {
        Task { _ = await library.resolveInterrupted(write.id, restore: restore) }
    }

    func write(_ label: String, _ item: IndexedItem, _ mutation: Mutation, onRefusal: (() -> Void)? = nil,
                       written: (() -> Void)? = nil) {
        let key = TaskList.Key(item)
        let after = finishingFocus(item, mutation)
        // A kept file's focus ends with its last task, in the same ⌘Z.
        let ending = endsKeptFile(item, mutation) ? item.file : nil
        let ended = endedBlock(item, mutation)
        let done: () -> Void = { [weak self] in
            if let ending { self?.changeKept(withWrite: true) { $0.files.remove(ending) } }
            if let ended { self?.blockEnded(ended) }
            written?()
        }
        perform(label, key: key, [.item(item.item, in: item.root, mutation)] + after, onRefusal: onRefusal, onDone: done) { [weak self] line in
            // The same change, on the line picked.
            self?.perform(label, key: key, [FileChange(item.file, .itemOnLine(line, mutation, text: item.item.anchor.text))] + after, onRefusal: onRefusal,
                          onDone: done)
        }
    }

    /// The row's picker, after a refusal for several matching lines.
    func pickLine(_ line: Int) {
        let retry = retryOnLine
        retryOnLine = nil
        retry?(line)
    }

    /// Cancel on the picker: nothing is written.
    func cancelPicker() {
        refusal = nil
        retryOnLine = nil
    }

    /// `onLine` re-runs a one-item change on a line the user picks, when
    /// it's refused for matching several.
    func perform(_ label: String, key: TaskList.Key, _ changes: [FileChange], onRefusal: (() -> Void)? = nil,
                         onDone: (() -> Void)? = nil, onLine: ((Int) -> Void)? = nil) {
        refusal = nil
        retryOnLine = nil
        confirmingFocus = nil
        confirmingBlock = nil
        picking = nil
        // Its Undo would take back this write instead.
        unsnoozed = nil
        Task {
            guard let refused = await library.perform(label, changes) else { return onDone?() ?? () }
            hold = nil
            onRefusal?()
            if let text = RefusalText(refused, rootName: rootName, rootURL: rootURL) {
                refusal = (key, text)
                if !text.candidates.isEmpty { retryOnLine = onLine }
            }
        }
    }

    func rootName(_ id: RootID) -> String? {
        library.roots.first { $0.id == id }.map { ($0.info.url.path as NSString).abbreviatingWithTildeInPath }
    }

    func rootURL(_ id: RootID) -> URL? {
        library.roots.first { $0.id == id }?.info.url
    }
}
