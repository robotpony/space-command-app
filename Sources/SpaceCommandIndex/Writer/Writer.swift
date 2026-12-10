import Darwin
import Foundation
import SpaceCommandCore

/// Every write to the user's files goes through here, once:
///
/// 1. Re-read the file, and note whether it changed since it was indexed.
/// 2. Locate the item by its anchor in a fresh parse, and apply Core's
///    mutation; refuse if it's missing, ambiguous, or doesn't apply.
/// 3. Journal the original bytes (and what will be written) as pending.
/// 4. Re-read just before writing. If another app saved in between, undo
///    nothing, drop the attempt, and start again from step 1.
/// 5. Write in place: same inode, same encoding, BOM and line endings.
/// 6. Mark the journal entry written. The caller re-indexes the file, which
///    records the written hash, so the FSEvents echo finds nothing new.
///
/// A change to several files (moving focus) is one journal change: all of
/// it is written or none of it. The index actor runs the Writer, so writes
/// are serial with each other and with scanning.
struct Writer {
    struct Hooks: Sendable {
        var stat: @Sendable (String) -> FileStat? = { FileStat(path: $0) }
        /// Runs after the journal is committed, before each file is touched.
        var beforeWrite: @Sendable (String) throws -> Void = { _ in }
        /// Runs once an edited file's bytes have been checked through the
        /// descriptor that writes them, just before it writes.
        var afterCheck: @Sendable (String) throws -> Void = { _ in }
        var crash: CrashPoint?

        init() {}
    }

    /// Where a test makes the "app" die, or (`failMidWrite`) a write fail
    /// half done with an I/O error, the app still running.
    enum CrashPoint: Sendable { case afterJournal, midWrite, failMidWrite }

    let store: Store
    let roots: [RootID: RootContext]
    var hooks = Hooks()

    /// Tries before giving up on a file another app keeps saving.
    static let attempts = 3

    /// One file's part of a change.
    struct Step {
        var file: RootPath
        var absolute: String
        /// Nil creates the file.
        var before: Data?
        /// Nil removes it.
        var after: Data?
        var lines: [Int] = []
        var changedSinceIndexed = false
        /// Root-relative folders to make before creating the file.
        var createdFolders: [String] = []
        /// Root-relative folders to remove, if empty, after removing it.
        var tidyFolders: [String] = []
        /// A removed file's attributes, read before it goes and put back on
        /// it when it's made again (undo, roll back, Restore Original).
        var attributes: FileIO.Attributes?
    }

    /// Another app wrote the file between our read and our write.
    private struct Conflict: Error { var file: RootPath }

    // MARK: - Changes

    func perform(_ label: String, _ changes: [FileChange]) throws(WriteRefusal) -> WriteReceipt {
        guard !changes.isEmpty else { throw .failed("Nothing to write.") }
        return try commit(label, undoOf: nil) { () throws(WriteRefusal) in try prepare(changes) }
    }

    private func prepare(_ changes: [FileChange]) throws(WriteRefusal) -> [Step] {
        var steps: [Step] = []
        var stepIndex: [RootPath: Int] = [:]
        var texts: [RootPath: TextFile] = [:]

        for change in changes {
            let file = change.file
            let root = try context(file.root)
            try validate(file)
            let absolute = root.absolute(file.path)

            let created: Data? = switch change.kind {
            case .create(let contents): Data(contents.utf8)
            case .createData(let data): data
            default: nil
            }
            if let created {
                guard stepIndex[file] == nil else { throw .failed("A new file can't be edited in the same change.") }
                guard hooks.stat(absolute) == nil else { throw .exists(file) }
                stepIndex[file] = steps.count
                // Folders another new file in this change makes aren't made twice.
                let earlier = Set(steps.flatMap(\.createdFolders))
                steps.append(Step(file: file, absolute: absolute, before: nil, after: created,
                                  createdFolders: missingFolders(for: file.path, in: root).filter { !earlier.contains($0) }))
                continue
            }
            if case .remove = change.kind {
                guard stepIndex[file] == nil else { throw .failed("A file can't be edited and removed in the same change.") }
                guard let stat = hooks.stat(absolute), stat.kind == .file else { throw .missing(file) }
                guard !stat.isDataless else { throw .evicted(file) }
                guard let data = FileIO.read(absolute) else { throw .missing(file) }
                stepIndex[file] = steps.count
                steps.append(Step(file: file, absolute: absolute, before: data, after: nil,
                                  attributes: FileIO.Attributes.of(absolute)))
                continue
            }

            if stepIndex[file] == nil {
                let (data, text) = try readForWriting(file, absolute)
                let indexed = try? store.file(file.root, file.path)?.hash
                stepIndex[file] = steps.count
                steps.append(Step(file: file, absolute: absolute, before: data, after: data,
                                  changedSinceIndexed: indexed.map { $0 != FileText.sha256(data) } ?? false))
                texts[file] = text
            }
            guard let index = stepIndex[file], var text = texts[file] else {
                throw .failed("A new file can't be edited in the same change.")
            }

            let formats = root.config.tasks
            let result: Result<(String, Int?), Refusal>
            switch change.kind {
            case .item(let anchor, let mutation):
                result = Mutator.apply(mutation, to: anchor, in: text.text, formats: formats).map { ($0.text, $0.line) }
            case .itemOnLine(let line, let mutation, let expected):
                result = Mutator.apply(mutation, toItemOn: line, path: file.path, in: text.text, formats: formats, expecting: expected)
                    .map { ($0.text, $0.line) }
            case .setFrontMatter(let key, let value):
                result = FrontMatterEditor.set(key, to: value, in: text.text).map { ($0, nil) }
            case .publish:
                result = FrontMatterEditor.publish(text.text).map { ($0, nil) }
            case .unpublish:
                result = FrontMatterEditor.unpublish(text.text).map { ($0, nil) }
            case .edit(let transform):
                result = transform(text.text).map { ($0, nil) }
            case .create, .createData, .remove:
                preconditionFailure("handled above")
            }

            switch result {
            case .failure(.missing):
                throw .missing(file)
            case .failure(.ambiguous(let candidates)):
                throw .ambiguous(file, candidates)
            case .failure(.notApplicable(let reason)):
                throw .notApplicable(file, reason)
            case .success(let (newText, line)):
                text.text = newText
                texts[file] = text
                guard let data = text.data else { throw .unreadable(file) }
                steps[index].after = data
                if let line { steps[index].lines.append(line) }
            }
        }

        let changed = steps.filter { $0.before != $0.after }
        guard !changed.isEmpty else { throw .notApplicable(changes[0].file, "Nothing to change.") }
        return changed
    }

    /// The bytes and text of a file about to be changed. Text that wouldn't
    /// encode back to the same bytes is refused, so a write can never touch
    /// bytes it didn't mean to.
    private func readForWriting(_ file: RootPath, _ absolute: String) throws(WriteRefusal) -> (Data, TextFile) {
        guard let stat = hooks.stat(absolute), stat.kind == .file else { throw .missing(file) }
        guard !stat.isDataless else { throw .evicted(file) }
        guard let data = FileIO.read(absolute) else { throw .missing(file) }
        guard let text = TextFile(data), text.data == data else { throw .unreadable(file) }
        return (data, text)
    }

    // MARK: - Committing

    /// Journals the steps, writes them, and marks them written. A conflict
    /// rolls back what this attempt wrote and prepares again from scratch.
    private func commit(_ label: String, undoOf: Int64?,
                        prepare: () throws(WriteRefusal) -> [Step]) throws(WriteRefusal) -> WriteReceipt {
        var conflicted: RootPath?
        for _ in 0..<Self.attempts {
            let steps = Self.removesLast(try prepare())
            guard !steps.isEmpty else { return WriteReceipt(change: 0, label: label, files: []) }

            let entries = try database {
                try store.journal(steps.map { journalRecord($0, label: label, undoOf: undoOf) })
            }
            let ids = entries.compactMap(\.id)
            if hooks.crash == .afterJournal { throw .failed("Stopped after the journal (test crash).") }

            var written: [Step] = []
            var saving: Step?
            do {
                for step in steps {
                    saving = step
                    try write(step)
                    written.append(step)
                }
            } catch is FileIO.SimulatedCrash {
                throw .failed("Stopped part way through a write (test crash).")
            } catch {
                // What couldn't be put back waits for the user, like a crash:
                // what this attempt wrote, and the step that failed, which
                // may be half written. A conflict's file is someone else's.
                var stuckSteps = rollBack(written)
                if let saving, !(error is Conflict), !putBack(saving) { stuckSteps.append(saving) }
                let stuck = Set(stuckSteps.map(\.file))
                let stuckIDs = entries.filter { stuck.contains($0.file) }.compactMap(\.id)
                try? store.setJournalState(ids.filter { !stuckIDs.contains($0) }, .abandoned)
                try? store.setJournalState(stuckIDs, .interrupted)
                if !stuck.isEmpty { throw .interrupted(stuck.sorted()) }
                if let conflict = error as? Conflict {
                    conflicted = conflict.file
                    continue
                }
                throw .failed("\(error)", file: saving?.file)
            }
            // If this fails, launch finds the entries pending with the
            // written hash on disk, and marks them written then.
            try? store.setJournalState(ids, .written)
            try? store.pruneJournal()
            return WriteReceipt(change: entries[0].change, label: label,
                                files: steps.map { WrittenFile(file: $0.file, lines: $0.lines,
                                                               changedSinceIndexed: $0.changedSinceIndexed) })
        }
        throw .changedDuringWrite(conflicted ?? RootPath(root: "", path: ""))
    }

    private func journalRecord(_ step: Step, label: String, undoOf: Int64?) -> JournalRecord {
        JournalRecord(id: nil, change: 0, label: label, rootID: step.file.root, path: step.file.path,
                      original: step.before, originalHash: step.before.map(FileText.sha256),
                      written: step.after, writtenHash: step.after.map(FileText.sha256) ?? Data(),
                      removesFile: step.after == nil, createdFolders: step.createdFolders,
                      undoOf: undoOf, state: .pending, createdAt: Date(),
                      originalAttributes: step.after == nil ? step.attributes.flatMap { try? JSONEncoder().encode($0) } : nil)
    }

    /// The bytes on disk now: nil if there's no file. An evicted file reads
    /// as a conflict, so the retry refuses it.
    private func current(_ step: Step) throws -> Data? {
        guard let stat = hooks.stat(step.absolute) else { return nil }
        guard !stat.isDataless, stat.kind == .file else { throw Conflict(file: step.file) }
        return FileIO.read(step.absolute)
    }

    private func write(_ step: Step) throws {
        try hooks.beforeWrite(step.absolute)
        guard try current(step) == step.before else { throw Conflict(file: step.file) }
        do {
            switch (step.before, step.after) {
            case (.some(let before), .some(let after)):
                // Checked again through the descriptor that writes it, so
                // another app's save in between is never overwritten.
                try FileIO.overwrite(step.absolute, with: after, expecting: before, afterCheck: hooks.afterCheck,
                                     stopHalfway: hooks.crash == .midWrite, failHalfway: hooks.crash == .failMidWrite)
            case (nil, .some(let after)):
                // The folders this made, so a failed create takes them back
                // rather than leaving empty ones behind.
                var made: [String] = []
                do {
                    for folder in step.createdFolders {
                        let path = absolute(folder, step.file.root)
                        if mkdir(path, 0o755) == 0 { made.append(path); continue }
                        guard errno == EEXIST else { throw FileIO.Failure(path: path, code: errno) }
                    }
                    try FileIO.create(step.absolute, with: after, attributes: step.attributes,
                                      failHalfway: hooks.crash == .failMidWrite)
                } catch {
                    for path in made.reversed() { rmdir(path) }
                    throw error
                }
            case (.some, nil):
                try FileIO.remove(step.absolute)
                FileIO.removeEmptyFolders(step.tidyFolders.map { absolute($0, step.file.root) })
            case (nil, nil):
                break
            }
        } catch let failure as FileIO.Failure where [ENOENT, EEXIST].contains(failure.code) {
            // Deleted or created under us: prepare again, which refuses it.
            throw Conflict(file: step.file)
        } catch is FileIO.Changed {
            // Saved by another app while this wrote: prepare again from its bytes.
            throw Conflict(file: step.file)
        }
    }

    /// Edits and new files before removals, in their order otherwise, so a
    /// change cut off part way (Make It a Folder Post) never has removed a
    /// file before its replacement is written.
    static func removesLast(_ steps: [Step]) -> [Step] {
        steps.filter { $0.after != nil } + steps.filter { $0.after == nil }
    }

    /// The step that failed back as it was before, when it isn't already:
    /// a half-written file gets its old bytes, a half-made one goes. False
    /// when that couldn't be done.
    private func putBack(_ step: Step) -> Bool {
        let now: Data?
        do { now = try current(step) } catch { return false }
        if now == step.before { return true }
        do {
            if let before = step.before {
                try FileIO.overwrite(step.absolute, with: before)
            } else {
                try FileIO.remove(step.absolute)
                FileIO.removeEmptyFolders(step.createdFolders.map { absolute($0, step.file.root) })
            }
            return true
        } catch {
            return false
        }
    }

    /// Puts back what this attempt wrote, file by file, where nothing else
    /// has written since. Returns the steps it couldn't put back.
    private func rollBack(_ steps: [Step]) -> [Step] {
        var stuck: [Step] = []
        for step in steps.reversed() {
            guard (try? current(step)) == step.after else {
                stuck.append(step)
                continue
            }
            do {
                switch (step.before, step.after) {
                case (.some(let before), .some):
                    try FileIO.overwrite(step.absolute, with: before)
                case (nil, .some):
                    try FileIO.remove(step.absolute)
                    FileIO.removeEmptyFolders(step.createdFolders.map { absolute($0, step.file.root) })
                case (.some(let before), nil):
                    try FileIO.create(step.absolute, with: before, attributes: step.attributes)
                case (nil, nil):
                    break
                }
            } catch {
                stuck.append(step)
            }
        }
        return stuck
    }

    // MARK: - Undo

    func lastUndoable() throws(WriteRefusal) -> UndoableChange? {
        try database {
            guard let change = try store.lastUndoableChange() else { return nil }
            let entries = try store.journalEntries(change: change).filter { $0.state == .written }
            guard let first = entries.first else { return nil }
            return UndoableChange(change: change, label: first.label, files: entries.map(\.file), at: first.createdAt)
        }
    }

    /// Takes a change back. Where a file is as we left it, its original
    /// bytes return exactly. Where it's been edited since, only our lines are
    /// put back, if they can be found unchanged; otherwise it's refused.
    func undo(_ change: Int64) throws(WriteRefusal) -> WriteReceipt {
        let entries = try database { try store.journalEntries(change: change) }
        let written = entries.filter { $0.state == .written }
        guard let first = written.first, first.undoOf == nil else { throw .nothingToUndo }
        let receipt = try commit("Undo " + first.label, undoOf: change) { () throws(WriteRefusal) in
            var steps: [Step] = []
            for entry in written.reversed() {
                if let step = try undoStep(entry) { steps.append(step) }
            }
            return steps
        }
        try database { try store.setJournalState(written.compactMap(\.id), .undone) }
        return receipt
    }

    private func undoStep(_ entry: JournalRecord) throws(WriteRefusal) -> Step? {
        let root = try context(entry.rootID)
        let file = entry.file
        let absolute = root.absolute(file.path)
        let now = try bytesNow(file, absolute)
        var step = Step(file: file, absolute: absolute, before: now, after: nil)

        guard let original = entry.original else {
            // Created: removed only if it's still exactly what we wrote.
            guard let now else { return nil }
            guard FileText.sha256(now) == entry.writtenHash else { throw .changedSince(file) }
            step.tidyFolders = entry.createdFolders
            return step
        }
        if entry.removesFile {
            // Removed: back as it was, unless something has taken its place.
            guard now == nil else { throw .changedSince(file) }
            step.after = original
            step.createdFolders = missingFolders(for: file.path, in: root)
            step.attributes = Self.attributes(of: entry)
            return step
        }
        guard let now else { throw .missing(file) }
        let hash = FileText.sha256(now)
        if hash == entry.originalHash { return nil }
        if hash == entry.writtenHash {
            step.after = original
            return step
        }
        guard let written = entry.written, let old = TextFile(original), let ours = TextFile(written),
              let theirs = TextFile(now), theirs.data == now,
              let reversed = UndoHunk.reverse(original: old.text, written: ours.text, current: theirs.text),
              let after = theirs.encoded(reversed) else { throw .changedSince(file) }
        step.after = after
        return step
    }

    /// The attributes a journal entry kept for the file it removed.
    private static func attributes(of entry: JournalRecord) -> FileIO.Attributes? {
        entry.originalAttributes.flatMap { try? JSONDecoder().decode(FileIO.Attributes.self, from: $0) }
    }

    private func bytesNow(_ file: RootPath, _ absolute: String) throws(WriteRefusal) -> Data? {
        guard let stat = hooks.stat(absolute) else { return nil }
        guard !stat.isDataless else { throw .evicted(file) }
        guard stat.kind == .file, let data = FileIO.read(absolute) else { throw .unreadable(file) }
        return data
    }

    // MARK: - Crash recovery

    /// At launch: sorts out entries a crash left pending. A file still as
    /// it was never got written; one that matches what we meant to write
    /// was finished. Anything else was cut off part way, and waits for the
    /// user. Roots that aren't available are left for another launch.
    func recover() throws(WriteRefusal) {
        let pending = try database { try store.journalEntries(in: .pending) }
        var states: [Int64: (change: Int64, state: JournalRecord.State)] = [:]
        for entry in pending {
            guard let root = roots[entry.rootID] else { continue }
            let absolute = root.absolute(entry.path)
            let stat = hooks.stat(absolute)
            if stat?.isDataless == true { continue }
            let hash = stat == nil ? nil : FileIO.read(absolute).map(FileText.sha256)
            let state: JournalRecord.State
            if entry.removesFile {
                state = hash == nil ? .written : hash == entry.originalHash ? .abandoned : .interrupted
            } else if hash == entry.writtenHash {
                state = .written
            } else if hash == entry.originalHash {
                state = .abandoned
            } else {
                state = .interrupted
            }
            if let id = entry.id { states[id] = (entry.change, state) }
        }
        // A change of several files written in part (one file done, another
        // not) waits for the user as a whole, file by file, rather than
        // being left half applied.
        var mixed: Set<Int64> = []
        for change in Set(states.values.map(\.change)) {
            let found = Set(states.values.filter { $0.change == change }.map(\.state))
            if found.count > 1 { mixed.insert(change) }
        }
        for (id, entry) in states {
            let state = mixed.contains(entry.change) ? .interrupted : entry.state
            try database { try store.setJournalState([id], state) }
        }
    }

    func interrupted() throws(WriteRefusal) -> [InterruptedWrite] {
        try database {
            try store.journalEntries(in: .interrupted).compactMap { entry in
                entry.id.map { InterruptedWrite(id: $0, file: entry.file, label: entry.label, at: entry.createdAt) }
            }
        }
    }

    /// Keep File leaves it as the crash left it. Restore Original puts the
    /// bytes from before the write back (or removes a file it was creating).
    @discardableResult
    func resolve(_ id: Int64, restore: Bool) throws(WriteRefusal) -> WriteReceipt? {
        guard let entry = try database({ try store.journalEntry(id) }), entry.state == .interrupted else {
            throw .nothingToUndo
        }
        guard restore else {
            try database { try store.setJournalState([id], .kept) }
            return nil
        }
        let root = try context(entry.rootID)
        let absolute = root.absolute(entry.path)
        let receipt = try commit("Restore Original", undoOf: entry.change) { () throws(WriteRefusal) in
            let now = try bytesNow(entry.file, absolute)
            guard now != entry.original else { return [] }
            return [Step(file: entry.file, absolute: absolute, before: now, after: entry.original,
                         createdFolders: now == nil ? missingFolders(for: entry.path, in: root) : [],
                         tidyFolders: entry.original == nil ? entry.createdFolders : [],
                         attributes: now == nil ? Self.attributes(of: entry) : nil)]
        }
        try database { try store.setJournalState([id], .restored) }
        return receipt
    }

    // MARK: - Helpers

    private func context(_ root: RootID) throws(WriteRefusal) -> RootContext {
        guard let context = roots[root] else { throw .rootUnavailable(root) }
        return context
    }

    private func absolute(_ relative: String, _ root: RootID) -> String {
        roots[root]?.absolute(relative) ?? relative
    }

    /// Root-relative paths only, with nothing that climbs out of the root.
    private func validate(_ file: RootPath) throws(WriteRefusal) {
        let parts = file.path.split(separator: "/", omittingEmptySubsequences: false)
        guard !file.path.isEmpty, !parts.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }) else {
            throw .failed("Not a path inside the folder: \(file.path)")
        }
    }

    /// The folders above `path` that don't exist yet, outermost first.
    private func missingFolders(for path: String, in root: RootContext) -> [String] {
        let parts = path.split(separator: "/").dropLast()
        var missing: [String] = []
        for end in parts.indices {
            let folder = parts[...end].joined(separator: "/")
            if missing.isEmpty, hooks.stat(root.absolute(folder)) != nil { continue }
            missing.append(folder)
        }
        return missing
    }

    private func database<T>(_ body: () throws -> T) throws(WriteRefusal) -> T {
        do { return try body() } catch { throw .failed("\(error)") }
    }
}
