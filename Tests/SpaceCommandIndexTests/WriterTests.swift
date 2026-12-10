import Darwin
import Foundation
import Synchronization
import Testing
@testable import SpaceCommandIndex
import SpaceCommandCore

/// The Writer through the index: in-place writes, exact bytes, refusals,
/// undo, crash recovery and new files, and the ways other apps get in the way.
@Suite(.serialized) struct WriterTests {
    /// A granted root over a temporary folder, not watched, so each test
    /// says exactly when the index reads the disk.
    struct Fixture {
        let tree: TempTree
        let index: IndexService
        let root: RootID

        init(_ files: [String: String] = [:]) async throws {
            tree = try TempTree()
            for (path, text) in files { try tree.write(path, text) }
            index = IndexService(store: try Store(), watching: false)
            root = try await index.addRoot(tree.url)
        }

        func file(_ path: String) -> RootPath { RootPath(root: root, path: path) }

        func item(_ text: String) async throws -> Item {
            let items = try await index.snapshot().items.map(\.item)
            return try #require(items.first { $0.displayText.contains(text) })
        }

        func read(_ path: String) throws -> String { try String(contentsOfFile: tree.absolute(path), encoding: .utf8) }
        func bytes(_ path: String) throws -> Data { try Data(contentsOf: tree.url.appending(path: path)) }
        func setBytes(_ path: String, _ data: Data) throws { try data.write(to: tree.url.appending(path: path)) }

        func perform(_ label: String = "Complete", _ changes: FileChange...) async throws(WriteRefusal) -> WriteReceipt {
            try await index.perform(label, changes)
        }

        func refusal(_ changes: FileChange...) async -> WriteRefusal? {
            do {
                _ = try await index.perform("Change", changes)
                return nil
            } catch {
                return error
            }
        }

        func journal() throws -> [JournalRecord] {
            try index.store.journalEntries()
        }
    }

    func inode(_ path: String) -> UInt64? { FileStat(path: path)?.inode }

    // MARK: - Writing

    @Test func completesInPlaceAndReindexes() async throws {
        let fixture = try await Fixture(["notes.md": "# Notes\n\n- Water plants #todo\n- Call Sam #todo\n"])
        let path = fixture.tree.absolute("notes.md")
        let before = inode(path)
        setxattr(path, "ca.space-command.test", "kept", 4, 0, 0)

        let item = try await fixture.item("Water plants")
        let receipt = try await fixture.perform("Complete", .item(item, in: fixture.root, .complete))

        #expect(try fixture.read("notes.md") == "# Notes\n\n- Water plants #todone\n- Call Sam #todo\n")
        #expect(receipt.files == [WrittenFile(file: fixture.file("notes.md"), lines: [2], changedSinceIndexed: false)])
        #expect(inode(path) == before)
        var value = [UInt8](repeating: 0, count: 4)
        #expect(getxattr(path, "ca.space-command.test", &value, 4, 0, 0) == 4)

        // The index read the write back, so its hash is the file's: the
        // FSEvents echo will find nothing new.
        #expect(try await fixture.item("Water plants").isDone)
        let row = try fixture.index.store.file(fixture.root, "notes.md")
        #expect(row?.hash == FileText.sha256(try fixture.bytes("notes.md")))
    }

    @Test func keepsCRLFBOMAndAMissingFinalNewline() async throws {
        let fixture = try await Fixture()
        let original = Data([0xEF, 0xBB, 0xBF]) + Data("- [ ] One #todo\r\n- [ ] Two #todo\r\n- [ ] Three #todo".utf8)
        try fixture.setBytes("list.md", original)
        try await fixture.index.rebuild()

        try await fixture.perform("Complete", .item(try await fixture.item("Two"), in: fixture.root, .complete))
        let expected = Data([0xEF, 0xBB, 0xBF]) + Data("- [ ] One #todo\r\n- [x] Two #todone\r\n- [ ] Three #todo".utf8)
        #expect(try fixture.bytes("list.md") == expected)
    }

    @Test(arguments: [String.Encoding.utf16LittleEndian, .utf16BigEndian])
    func keepsUTF16(_ encoding: String.Encoding) async throws {
        let fixture = try await Fixture()
        let bom = encoding == .utf16LittleEndian ? Data([0xFF, 0xFE]) : Data([0xFE, 0xFF])
        try fixture.setBytes("wide.txt", bom + "Café list\n- Résumé #todo\n".data(using: encoding)!)
        try await fixture.index.rebuild()

        try await fixture.perform("Priority", .item(try await fixture.item("Résumé"), in: fixture.root, .setPriority(.p1)))
        #expect(try fixture.bytes("wide.txt") == bom + "Café list\n- Résumé #todo #p1\n".data(using: encoding)!)
    }

    @Test func publishesThroughFrontMatter() async throws {
        let fixture = try await Fixture(["post.md": "---\ntitle: Hi\ndraft: true\n---\nBody\n"])
        try await fixture.perform("Publish", FileChange(fixture.file("post.md"), .publish))
        #expect(try fixture.read("post.md") == "---\ntitle: Hi\ndraft: false\n---\nBody\n")
    }

    @Test func findsItsItemInAFileEditedSinceIndexing() async throws {
        let fixture = try await Fixture(["todo.md": "- Buy milk #todo\n"])
        let item = try await fixture.item("Buy milk")
        try fixture.tree.write("todo.md", "# Today\n\nAdded in an editor.\n\n- Buy milk #todo\n")

        let receipt = try await fixture.perform("Complete", .item(item, in: fixture.root, .complete))
        #expect(receipt.files.first?.changedSinceIndexed == true)
        #expect(receipt.files.first?.lines == [4])
        #expect(try fixture.read("todo.md") == "# Today\n\nAdded in an editor.\n\n- Buy milk #todone\n")
    }

    // MARK: - Refusals

    @Test func refusesAnItemThatsGone() async throws {
        let fixture = try await Fixture(["todo.md": "Intro\n- Buy milk #todo\nOutro\n"])
        let item = try await fixture.item("Buy milk")
        try fixture.tree.write("todo.md", "Intro\nSomething else\n")
        #expect(await fixture.refusal(.item(item, in: fixture.root, .complete)) == .missing(fixture.file("todo.md")))
        #expect(try fixture.read("todo.md") == "Intro\nSomething else\n")
        #expect(try fixture.journal().isEmpty)
    }

    @Test func refusesADeletedFile() async throws {
        let fixture = try await Fixture(["todo.md": "- Buy milk #todo\n"])
        let item = try await fixture.item("Buy milk")
        try fixture.tree.remove("todo.md")
        #expect(await fixture.refusal(.item(item, in: fixture.root, .complete)) == .missing(fixture.file("todo.md")))
        #expect(!FileManager.default.fileExists(atPath: fixture.tree.absolute("todo.md")))
    }

    @Test func refusesAnAmbiguousMatchThenWritesThePickedLine() async throws {
        let fixture = try await Fixture(["todo.md": "x\n- Same #todo\ny\n"])
        let item = try await fixture.item("Same")
        try fixture.tree.write("todo.md", "a\n- Same #todo\nb\n- Same #todo\nc\n")

        let refusal = await fixture.refusal(.item(item, in: fixture.root, .complete))
        guard case .ambiguous(let file, let candidates) = refusal else {
            Issue.record("expected ambiguous, got \(String(describing: refusal))")
            return
        }
        #expect(file == fixture.file("todo.md"))
        #expect(candidates.map(\.lineNumber) == [2, 4])

        try await fixture.perform("Complete", FileChange(fixture.file("todo.md"), .itemOnLine(3, .complete, text: item.anchor.text)))
        #expect(try fixture.read("todo.md") == "a\n- Same #todo\nb\n- Same #todone\nc\n")
        // Lines moved since the pick: what's on that line now is refused (review 2026-12-08).
        try fixture.tree.write("todo.md", "a\n- Same #todo\n- Other #todo\n")
        #expect(await fixture.refusal(FileChange(fixture.file("todo.md"), .itemOnLine(2, .complete, text: item.anchor.text)))
            == .missing(fixture.file("todo.md")))
        #expect(try fixture.read("todo.md") == "a\n- Same #todo\n- Other #todo\n")
    }

    @Test func refusesAnEvictedFile() async throws {
        let fixture = try await Fixture(["todo.md": "- Buy milk #todo\n"])
        let item = try await fixture.item("Buy milk")
        var hooks = Writer.Hooks()
        hooks.stat = { path in
            guard var stat = FileStat(path: path) else { return nil }
            stat.isDataless = path.hasSuffix("todo.md")
            return stat
        }
        await fixture.index.setWriterHooks(hooks)
        #expect(await fixture.refusal(.item(item, in: fixture.root, .complete)) == .evicted(fixture.file("todo.md")))
    }

    @Test func refusesPathsOutsideTheRoot() async throws {
        let fixture = try await Fixture()
        let refusal = await fixture.refusal(FileChange(fixture.file("../escape.md"), .create("x")))
        guard case .failed = refusal else {
            Issue.record("expected failed, got \(String(describing: refusal))")
            return
        }
    }

    @Test func refusesAnUnavailableRoot() async throws {
        let fixture = try await Fixture()
        let refusal = await fixture.refusal(FileChange(RootPath(root: "elsewhere", path: "a.md"), .create("x")))
        #expect(refusal == .rootUnavailable("elsewhere"))
    }

    // MARK: - Other apps in the way

    @Test func retriesWhenAnotherAppSavesMidWrite() async throws {
        let fixture = try await Fixture(["todo.md": "- Buy milk #todo\n"])
        let item = try await fixture.item("Buy milk")
        let path = fixture.tree.absolute("todo.md")
        let calls = Mutex(0)
        var hooks = Writer.Hooks()
        hooks.beforeWrite = { _ in
            let first = calls.withLock { count in
                count += 1
                return count == 1
            }
            if first { try Data("- Buy milk #todo\n- Added by an editor\n".utf8).write(to: URL(filePath: path)) }
        }
        await fixture.index.setWriterHooks(hooks)

        try await fixture.perform("Complete", .item(item, in: fixture.root, .complete))
        #expect(try fixture.read("todo.md") == "- Buy milk #todone\n- Added by an editor\n")
        #expect(calls.withLock { $0 } == 2)
        #expect(try fixture.journal().map(\.state) == [.abandoned, .written])
    }

    // MARK: - Editors' save styles (PLAN.md › Phase 18, real editors)
    //
    // Obsidian and VS Code write the file in place, as `Data.write` without
    // options does (the tests above). iA Writer, TextEdit and other document
    // apps save safely: a new file renamed over the old, so the inode changes.

    /// An editor's safe save: the bytes go to a new file, renamed over this one.
    func saveByReplacing(_ path: String, _ text: String) throws {
        try Data(text.utf8).write(to: URL(filePath: path), options: .atomic)
    }

    /// An editor's safe save landing after the Writer's check, before its
    /// write: the write went to the file the save replaced, so it's tried
    /// again on the editor's bytes rather than lost or overwriting them (CR-11).
    @Test func retriesWhenAnEditorReplacesTheFileAfterTheCheck() async throws {
        let fixture = try await Fixture(["todo.md": "- Buy milk #todo\n"])
        let item = try await fixture.item("Buy milk")
        let calls = Mutex(0)
        var hooks = Writer.Hooks()
        hooks.afterCheck = { path in
            let first = calls.withLock { count in
                count += 1
                return count == 1
            }
            if first { try saveByReplacing(path, "- Buy milk #todo\n- Added in iA Writer\n") }
        }
        await fixture.index.setWriterHooks(hooks)

        try await fixture.perform("Complete", .item(item, in: fixture.root, .complete))
        #expect(try fixture.read("todo.md") == "- Buy milk #todone\n- Added in iA Writer\n")
        #expect(calls.withLock { $0 } == 2)
        #expect(try fixture.journal().map(\.state) == [.abandoned, .written])
    }

    @Test func retriesWhenAnEditorReplacesTheFileMidWrite() async throws {
        let fixture = try await Fixture(["todo.md": "- Buy milk #todo\n"])
        let item = try await fixture.item("Buy milk")
        let path = fixture.tree.absolute("todo.md")
        let calls = Mutex(0)
        let replaced = Mutex<UInt64?>(nil)
        var hooks = Writer.Hooks()
        hooks.beforeWrite = { path in
            let first = calls.withLock { count in
                count += 1
                return count == 1
            }
            guard first else { return }
            try saveByReplacing(path, "- Buy milk #todo\n- Added in iA Writer\n")
            replaced.withLock { $0 = inode(path) }
        }
        await fixture.index.setWriterHooks(hooks)

        try await fixture.perform("Complete", .item(item, in: fixture.root, .complete))
        #expect(try fixture.read("todo.md") == "- Buy milk #todone\n- Added in iA Writer\n")
        // Written into the editor's new file, not replaced again.
        #expect(inode(path) == replaced.withLock { $0 })
        #expect(try fixture.journal().map(\.state) == [.abandoned, .written])
    }

    @Test func writesIntoAFileAnEditorReplacedSinceIndexing() async throws {
        let fixture = try await Fixture(["todo.md": "- Buy milk #todo\n"])
        let item = try await fixture.item("Buy milk")
        let path = fixture.tree.absolute("todo.md")
        try saveByReplacing(path, "# Shopping\n\n- Buy milk #todo\n")
        let saved = inode(path)

        let receipt = try await fixture.perform("Complete", .item(item, in: fixture.root, .complete))
        #expect(try fixture.read("todo.md") == "# Shopping\n\n- Buy milk #todone\n")
        #expect(inode(path) == saved)
        #expect(receipt.files.first?.changedSinceIndexed == true)
    }

    @Test func undoKeepsWhatAnEditorSavedByReplacing() async throws {
        let fixture = try await Fixture(["todo.md": "- Ship it #todo\n- Rest #todo\n"])
        try await fixture.perform("Complete", .item(try await fixture.item("Ship it"), in: fixture.root, .complete))
        try saveByReplacing(fixture.tree.absolute("todo.md"), "- Ship it #todone\n- Rest #todo\n- Added in iA Writer\n")

        try await fixture.index.undoLast()
        #expect(try fixture.read("todo.md") == "- Ship it #todo\n- Rest #todo\n- Added in iA Writer\n")
    }

    @Test func undoAfterAnEditorSavedOverOurTick() async throws {
        // An editor holding the file unsaved saves its older copy over our
        // tick: the tick is gone, and ⌘Z has nothing of ours left to undo.
        let fixture = try await Fixture(["todo.md": "- Ship it #todo\n"])
        try await fixture.perform("Complete", .item(try await fixture.item("Ship it"), in: fixture.root, .complete))
        try saveByReplacing(fixture.tree.absolute("todo.md"), "- Ship it #todo\n- Typed before the tick\n")

        do {
            try await fixture.index.undoLast()
            Issue.record("undo should have been refused")
        } catch {
            #expect(error == .changedSince(fixture.file("todo.md")))
        }
        #expect(try fixture.read("todo.md") == "- Ship it #todo\n- Typed before the tick\n")
    }

    @Test func givesUpOnAFileThatKeepsChanging() async throws {
        let fixture = try await Fixture(["todo.md": "- Buy milk #todo\n"])
        let item = try await fixture.item("Buy milk")
        let path = fixture.tree.absolute("todo.md")
        let calls = Mutex(0)
        var hooks = Writer.Hooks()
        hooks.beforeWrite = { _ in
            let count = calls.withLock { count in
                count += 1
                return count
            }
            try Data("- Buy milk #todo\n- Edit \(count)\n".utf8).write(to: URL(filePath: path))
        }
        await fixture.index.setWriterHooks(hooks)

        #expect(await fixture.refusal(.item(item, in: fixture.root, .complete)) == .changedDuringWrite(fixture.file("todo.md")))
        #expect(try fixture.read("todo.md") == "- Buy milk #todo\n- Edit 3\n")
        #expect(try fixture.journal().allSatisfy { $0.state == .abandoned })
    }

    @Test func refusesAFileDeletedMidWrite() async throws {
        let fixture = try await Fixture(["todo.md": "- Buy milk #todo\n"])
        let item = try await fixture.item("Buy milk")
        var hooks = Writer.Hooks()
        hooks.beforeWrite = { try? FileManager.default.removeItem(atPath: $0) }
        await fixture.index.setWriterHooks(hooks)

        #expect(await fixture.refusal(.item(item, in: fixture.root, .complete)) == .missing(fixture.file("todo.md")))
        #expect(!FileManager.default.fileExists(atPath: fixture.tree.absolute("todo.md")))
    }

    @Test func refusesAFileEvictedMidWrite() async throws {
        let fixture = try await Fixture(["todo.md": "- Buy milk #todo\n"])
        let item = try await fixture.item("Buy milk")
        let evicted = Mutex(false)
        var hooks = Writer.Hooks()
        hooks.beforeWrite = { _ in evicted.withLock { $0 = true } }
        hooks.stat = { path in
            guard var stat = FileStat(path: path) else { return nil }
            stat.isDataless = evicted.withLock { $0 }
            return stat
        }
        await fixture.index.setWriterHooks(hooks)

        #expect(await fixture.refusal(.item(item, in: fixture.root, .complete)) == .evicted(fixture.file("todo.md")))
        #expect(try fixture.read("todo.md") == "- Buy milk #todo\n")
    }

    // MARK: - Several files, one change

    @Test func movingFocusIsOneChangeAndOneUndo() async throws {
        let fixture = try await Fixture(["a.md": "- Old #todo #focus\n", "b.md": "- New #todo\n"])
        let old = try await fixture.item("Old")
        let new = try await fixture.item("New")

        let receipt = try await fixture.perform("Move Focus",
                                                .item(old, in: fixture.root, .unfocus),
                                                .item(new, in: fixture.root, .focus))
        #expect(try fixture.read("a.md") == "- Old #todo\n")
        #expect(try fixture.read("b.md") == "- New #todo #focus\n")
        #expect(Set(try fixture.journal().map(\.change)) == [receipt.change])

        let last = try await fixture.index.lastUndoable()
        #expect(last?.label == "Move Focus")
        #expect(last?.files.count == 2)
        try await fixture.index.undoLast()
        #expect(try fixture.read("a.md") == "- Old #todo #focus\n")
        #expect(try fixture.read("b.md") == "- New #todo\n")
        #expect(try await fixture.item("Old").isFocus)
    }

    @Test func aRefusalInOneFileWritesNoneOfThem() async throws {
        let fixture = try await Fixture(["a.md": "- One #todo\n", "b.md": "- Two #todone\n"])
        let one = try await fixture.item("One")
        let two = try await fixture.item("Two")
        let refusal = await fixture.refusal(.item(one, in: fixture.root, .complete), .item(two, in: fixture.root, .complete))
        #expect(refusal == .notApplicable(fixture.file("b.md"), "Already done."))
        #expect(try fixture.read("a.md") == "- One #todo\n")
    }

    @Test func aFailedChangeRollsBackTheFilesItWrote() async throws {
        let fixture = try await Fixture(["a.md": "- Old #todo #focus\n", "b.md": "- New #todo\n"])
        let old = try await fixture.item("Old")
        let new = try await fixture.item("New")
        var hooks = Writer.Hooks()
        hooks.beforeWrite = { path in
            if path.hasSuffix("b.md") { throw FileIO.Failure(path: path, code: EACCES) }
        }
        await fixture.index.setWriterHooks(hooks)

        let refusal = await fixture.refusal(.item(old, in: fixture.root, .unfocus), .item(new, in: fixture.root, .focus))
        guard case .failed(_, let file) = refusal else {
            Issue.record("expected failed, got \(String(describing: refusal))")
            return
        }
        // The file it couldn't save, for "Couldn't save b.md." and Open.
        #expect(file == fixture.file("b.md"))
        #expect(try fixture.read("a.md") == "- Old #todo #focus\n")
        #expect(try fixture.read("b.md") == "- New #todo\n")
        #expect(try fixture.journal().map(\.state) == [.abandoned, .abandoned])
    }

    @Test func aRollbackThatCantHappenIsInterrupted() async throws {
        let fixture = try await Fixture(["a.md": "- Old #todo #focus\n", "b.md": "- New #todo\n"])
        let old = try await fixture.item("Old")
        let new = try await fixture.item("New")
        let a = fixture.tree.absolute("a.md")
        var hooks = Writer.Hooks()
        hooks.beforeWrite = { path in
            guard path.hasSuffix("b.md") else { return }
            // An editor saves a.md after our write, then b.md fails.
            try Data("- Old #todo\n- Typed meanwhile\n".utf8).write(to: URL(filePath: a))
            throw FileIO.Failure(path: path, code: EACCES)
        }
        await fixture.index.setWriterHooks(hooks)

        let refusal = await fixture.refusal(.item(old, in: fixture.root, .unfocus), .item(new, in: fixture.root, .focus))
        #expect(refusal == .interrupted([fixture.file("a.md")]))
        #expect(try fixture.read("a.md") == "- Old #todo\n- Typed meanwhile\n")
        #expect(try await fixture.index.interruptedWrites().map(\.file) == [fixture.file("a.md")])
    }

    @Test func twoChangesToOneFileApplyInOrder() async throws {
        let fixture = try await Fixture(["a.md": "- One #todo\n- Two #todo\n"])
        let one = try await fixture.item("One")
        let two = try await fixture.item("Two")
        let receipt = try await fixture.perform("Move Focus", .item(one, in: fixture.root, .focus),
                                                .item(two, in: fixture.root, .setPriority(.p0)))
        #expect(try fixture.read("a.md") == "- One #todo #focus\n- Two #todo #p0\n")
        #expect(receipt.files.map(\.lines) == [[0, 1]])
    }

    // MARK: - Undo

    @Test func undoPutsBackTheExactBytes() async throws {
        let fixture = try await Fixture()
        let original = Data("- [ ] Ship it #todo\r\n- [ ] Rest #todo".utf8)
        try fixture.setBytes("todo.md", original)
        try await fixture.index.rebuild()
        try await fixture.perform("Complete", .item(try await fixture.item("Ship it"), in: fixture.root, .complete))

        let receipt = try await fixture.index.undoLast()
        #expect(receipt.label == "Undo Complete")
        #expect(try fixture.bytes("todo.md") == original)
        #expect(try await fixture.item("Ship it").isDone == false)
        // An undo isn't itself on the undo stack.
        #expect(try await fixture.index.lastUndoable() == nil)
    }

    @Test func undoKeepsEditsMadeElsewhereSince() async throws {
        let fixture = try await Fixture(["todo.md": "# List\n\n- Ship it #todo\n- Rest #todo\n"])
        try await fixture.perform("Complete", .item(try await fixture.item("Ship it"), in: fixture.root, .complete))
        try fixture.tree.write("todo.md", "# List, renamed\n\n- Ship it #todone\n- Rest #todo\n- Added #idea\n")

        try await fixture.index.undoLast()
        #expect(try fixture.read("todo.md") == "# List, renamed\n\n- Ship it #todo\n- Rest #todo\n- Added #idea\n")
    }

    @Test func undoRefusesWhenOurLineWasEditedSince() async throws {
        let fixture = try await Fixture(["todo.md": "- Ship it #todo\n"])
        try await fixture.perform("Complete", .item(try await fixture.item("Ship it"), in: fixture.root, .complete))
        try fixture.tree.write("todo.md", "- Ship it, reworded #todone\n")

        do {
            try await fixture.index.undoLast()
            Issue.record("undo should have been refused")
        } catch {
            #expect(error == .changedSince(fixture.file("todo.md")))
        }
        #expect(try fixture.read("todo.md") == "- Ship it, reworded #todone\n")
        // Still on the stack, for when the user puts the line back.
        #expect(try await fixture.index.lastUndoable() != nil)
    }

    @Test func undoGoesBackOneChangeAtATime() async throws {
        let fixture = try await Fixture(["todo.md": "- One #todo\n- Two #todo\n"])
        try await fixture.perform("Complete", .item(try await fixture.item("One"), in: fixture.root, .complete))
        try await fixture.perform("Snooze", .item(try await fixture.item("Two"), in: fixture.root, .snooze(until: nil)))

        #expect(try await fixture.index.undoLast().label == "Undo Snooze")
        #expect(try await fixture.index.undoLast().label == "Undo Complete")
        #expect(try fixture.read("todo.md") == "- One #todo\n- Two #todo\n")
        do {
            try await fixture.index.undoLast()
            Issue.record("nothing should be left to undo")
        } catch {
            #expect(error == .nothingToUndo)
        }
    }

    @Test func undoOfAMovedBlockInAHeaderReport() async throws {
        let original = "# Bugs\n\n## Open\n\n### Crash on launch\nSteps.\n\n### Slow scan\nDetails.\n\n## Fixed\n\n_None._\n"
        let fixture = try await Fixture(["BUGS.md": original])
        try await fixture.perform("Complete", .item(try await fixture.item("Crash on launch"), in: fixture.root, .complete))
        #expect(try fixture.read("BUGS.md") != original)
        try await fixture.index.undoLast()
        #expect(try fixture.read("BUGS.md") == original)
    }

    // MARK: - Crash recovery

    @Test func aCrashBeforeWritingLeavesNothingToRecover() async throws {
        let fixture = try await Fixture(["todo.md": "- Ship it #todo\n"])
        var hooks = Writer.Hooks()
        hooks.crash = .afterJournal
        await fixture.index.setWriterHooks(hooks)
        _ = await fixture.refusal(.item(try await fixture.item("Ship it"), in: fixture.root, .complete))
        #expect(try fixture.journal().map(\.state) == [.pending])

        await fixture.index.setWriterHooks(Writer.Hooks())
        try await relaunch(fixture)
        #expect(try fixture.journal().map(\.state) == [.abandoned])
        #expect(try await fixture.index.interruptedWrites().isEmpty)
        #expect(try fixture.read("todo.md") == "- Ship it #todo\n")
    }

    @Test func aCrashAfterWritingKeepsTheWriteUndoable() async throws {
        let fixture = try await Fixture(["todo.md": "- Ship it #todo\n"])
        try await fixture.perform("Complete", .item(try await fixture.item("Ship it"), in: fixture.root, .complete))
        // As if the app died before marking the entry written.
        try fixture.index.store.setJournalState(try fixture.journal().compactMap(\.id), .pending)

        try await relaunch(fixture)
        #expect(try fixture.journal().map(\.state) == [.written])
        #expect(try await fixture.index.lastUndoable()?.label == "Complete")
    }

    @Test func aCrashMidWriteOffersRestoreOriginal() async throws {
        let original = "- Ship it #todo\n" + String(repeating: "Some notes that run on.\n", count: 20)
        let fixture = try await Fixture(["todo.md": original])
        var hooks = Writer.Hooks()
        hooks.crash = .midWrite
        await fixture.index.setWriterHooks(hooks)
        _ = await fixture.refusal(.item(try await fixture.item("Ship it"), in: fixture.root, .complete))
        #expect(try fixture.read("todo.md") != original)

        await fixture.index.setWriterHooks(Writer.Hooks())
        try await relaunch(fixture)
        let interrupted = try await fixture.index.interruptedWrites()
        #expect(interrupted.map(\.file) == [fixture.file("todo.md")])
        #expect(interrupted.first?.label == "Change")
        // Interrupted changes aren't undone by ⌘Z; the card decides.
        #expect(try await fixture.index.lastUndoable() == nil)

        try await fixture.index.resolveInterrupted(try #require(interrupted.first?.id), restore: true)
        #expect(try fixture.read("todo.md") == original)
        #expect(try await fixture.index.interruptedWrites().isEmpty)
    }

    @Test func keepFileLeavesTheFileAlone() async throws {
        let fixture = try await Fixture(["todo.md": "- Ship it #todo\nMore text here.\n"])
        var hooks = Writer.Hooks()
        hooks.crash = .midWrite
        await fixture.index.setWriterHooks(hooks)
        _ = await fixture.refusal(.item(try await fixture.item("Ship it"), in: fixture.root, .complete))
        let left = try fixture.bytes("todo.md")

        await fixture.index.setWriterHooks(Writer.Hooks())
        try await relaunch(fixture)
        let id = try #require(try await fixture.index.interruptedWrites().first?.id)
        try await fixture.index.resolveInterrupted(id, restore: false)
        #expect(try fixture.bytes("todo.md") == left)
        #expect(try fixture.journal().map(\.state) == [.kept])
    }

    @Test func anIOErrorMidWritePutsTheFileBack() async throws {
        // A real write error (a full disk, say), the app still running: the
        // half-written file gets its old bytes back (review 2026-12-08).
        let original = "- Ship it #todo\n" + String(repeating: "Some notes that run on.\n", count: 20)
        let fixture = try await Fixture(["todo.md": original])
        var hooks = Writer.Hooks()
        hooks.crash = .failMidWrite
        await fixture.index.setWriterHooks(hooks)
        let refusal = await fixture.refusal(.item(try await fixture.item("Ship it"), in: fixture.root, .complete))
        guard case .failed(_, let file) = refusal else { Issue.record("Not refused as failed: \(String(describing: refusal))"); return }
        #expect(file == fixture.file("todo.md"))
        #expect(try fixture.read("todo.md") == original)
        #expect(try fixture.journal().map(\.state) == [.abandoned])
        #expect(try await fixture.index.interruptedWrites().isEmpty)
    }

    @Test func aFailedCreateLeavesNoFileOrFolders() async throws {
        // A new post that fails to write: neither it nor the folders made
        // for it are left behind (review 2026-12-08).
        let fixture = try await Fixture(["site/content/posts/old.md": "x\n"])
        var hooks = Writer.Hooks()
        hooks.crash = .failMidWrite
        await fixture.index.setWriterHooks(hooks)
        let refusal = await fixture.refusal(FileChange(fixture.file("site/content/posts/hello/deep/index.md"),
                                                       .create("---\ntitle: Hello\n---\n" + String(repeating: "Body.\n", count: 20))))
        guard case .failed = refusal else { Issue.record("Not refused as failed: \(String(describing: refusal))"); return }
        #expect(!FileManager.default.fileExists(atPath: fixture.tree.absolute("site/content/posts/hello")))
        #expect(FileManager.default.fileExists(atPath: fixture.tree.absolute("site/content/posts/old.md")))
    }

    @Test func aChangeCutOffPartWayWaitsForTheUser() async throws {
        // Save to Post written in part when the app died: the post's new
        // copy is there and the old one too. Each file waits, so nothing is
        // left half applied without a word (review 2026-12-08).
        let fixture = try await Fixture(["content/posts/on-notebooks.md": "---\ntitle: On notebooks\n---\nBody\n"])
        let text = try fixture.read("content/posts/on-notebooks.md")
        try await fixture.perform("Save to Post",
            FileChange(fixture.file("content/posts/on-notebooks.md"), .remove),
            FileChange(fixture.file("content/posts/on-notebooks/index.md"), .create(text)))
        try fixture.tree.write("content/posts/on-notebooks.md", text)
        try fixture.index.store.setJournalState(try fixture.journal().compactMap(\.id), .pending)

        try await relaunch(fixture)
        #expect(try fixture.journal().map(\.state) == [.interrupted, .interrupted])
        #expect(Set(try await fixture.index.interruptedWrites().map(\.file))
            == [fixture.file("content/posts/on-notebooks.md"), fixture.file("content/posts/on-notebooks/index.md")])
    }

    @Test func removalsAreWrittenLast() {
        func step(_ path: String, _ before: String?, _ after: String?) -> Writer.Step {
            Writer.Step(file: RootPath(root: "r", path: path), absolute: "/x/" + path,
                        before: before.map { Data($0.utf8) }, after: after.map { Data($0.utf8) })
        }
        let order = Writer.removesLast([step("a.md", "a", nil), step("a/index.md", nil, "a"), step("b.md", "b", "c")])
        #expect(order.map(\.file.path) == ["a/index.md", "b.md", "a.md"])
    }

    /// Stop and start the index, as quitting and launching would.
    func relaunch(_ fixture: Fixture) async throws {
        await fixture.index.stop()
        try await fixture.index.start()
    }

    // MARK: - New files

    @Test func createsAFileAndItsFoldersAndUndoRemovesThem() async throws {
        let fixture = try await Fixture(["site/content/posts/old.md": "x\n"])
        let receipt = try await fixture.perform("New Post", FileChange(fixture.file("site/content/posts/hello/index.md"),
                                                                       .create("---\ntitle: Hello\ndraft: true\n---\n")))
        #expect(try fixture.read("site/content/posts/hello/index.md") == "---\ntitle: Hello\ndraft: true\n---\n")
        #expect(try fixture.journal().first?.createdFolders == ["site/content/posts/hello"])
        #expect(try fixture.index.store.file(fixture.root, "site/content/posts/hello/index.md") != nil)

        try await fixture.index.undo(receipt.change)
        #expect(!FileManager.default.fileExists(atPath: fixture.tree.absolute("site/content/posts/hello")))
        #expect(FileManager.default.fileExists(atPath: fixture.tree.absolute("site/content/posts/old.md")))
    }

    /// Save to Post on a single-file post: the post becomes a folder post and
    /// the image goes beside it, in one change that one undo takes back.
    @Test func movesAPostIntoAFolderWithAnImageAndUndoPutsItBack() async throws {
        let fixture = try await Fixture(["content/posts/on-notebooks.md": "---\ntitle: On notebooks\n---\nBody\n"])
        let image = Data([0x89, 0x50, 0x4E, 0x47, 0x00, 0xFF, 0x10])
        let text = try fixture.read("content/posts/on-notebooks.md")
        let receipt = try await fixture.perform("Save to Post",
            FileChange(fixture.file("content/posts/on-notebooks.md"), .remove),
            FileChange(fixture.file("content/posts/on-notebooks/index.md"), .create(text)),
            FileChange(fixture.file("content/posts/on-notebooks/on-notebooks-1.png"), .createData(image)))
        #expect(!FileManager.default.fileExists(atPath: fixture.tree.absolute("content/posts/on-notebooks.md")))
        #expect(try fixture.read("content/posts/on-notebooks/index.md") == text)
        #expect(try fixture.bytes("content/posts/on-notebooks/on-notebooks-1.png") == image)

        try await fixture.index.undo(receipt.change)
        #expect(try fixture.read("content/posts/on-notebooks.md") == text)
        #expect(!FileManager.default.fileExists(atPath: fixture.tree.absolute("content/posts/on-notebooks")))
    }

    /// Undo brings a removed file back with its permissions, creation date
    /// and extended attributes (a Finder tag), not only its bytes (CR-13).
    @Test func undoOfARemovalBringsBackTheFilesAttributes() async throws {
        let fixture = try await Fixture(["a.md": "Old\n"])
        let path = fixture.tree.absolute("a.md")
        let created = Date(timeIntervalSince1970: 1_600_000_000)
        try FileManager.default.setAttributes([.creationDate: created, .posixPermissions: 0o600], ofItemAtPath: path)
        let tag = Data("bplist00\u{a1}\u{01}UBlue\n\u{08}\u{0a}".utf8)
        #expect(tag.withUnsafeBytes { setxattr(path, "com.apple.metadata:_kMDItemUserTags", $0.baseAddress, tag.count, 0, 0) } == 0)
        #expect(Data("x".utf8).withUnsafeBytes { setxattr(path, "ca.space-command.test", $0.baseAddress, 1, 0, 0) } == 0)
        let before = try #require(FileIO.Attributes.of(path))

        let receipt = try await fixture.perform("Move", FileChange(fixture.file("a.md"), .remove))
        #expect(!FileManager.default.fileExists(atPath: path))
        try await fixture.index.undo(receipt.change)

        #expect(try fixture.read("a.md") == "Old\n")
        let after = try #require(FileIO.Attributes.of(path))
        #expect(after.mode == 0o600)
        #expect(after.created == created)
        #expect(after.xattrs["com.apple.metadata:_kMDItemUserTags"] == tag)
        #expect(after.xattrs["ca.space-command.test"] == Data("x".utf8))
        #expect(after == before)
    }

    @Test func undoOfARemovalKeepsAFileMadeInItsPlace() async throws {
        let fixture = try await Fixture(["a.md": "Old\n"])
        let receipt = try await fixture.perform("Move", FileChange(fixture.file("a.md"), .remove))
        try fixture.tree.write("a.md", "New\n")
        await #expect(throws: WriteRefusal.changedSince(fixture.file("a.md"))) { try await fixture.index.undo(receipt.change) }
        #expect(try fixture.read("a.md") == "New\n")
    }

    @Test func neverOverwritesAnExistingFile() async throws {
        let fixture = try await Fixture(["notes.md": "Mine\n"])
        #expect(await fixture.refusal(FileChange(fixture.file("notes.md"), .create("Theirs\n"))) == .exists(fixture.file("notes.md")))
        #expect(try fixture.read("notes.md") == "Mine\n")
    }

    @Test func undoKeepsANewFileThatWasEditedSince() async throws {
        let fixture = try await Fixture()
        try await fixture.perform("New Post", FileChange(fixture.file("post.md"), .create("Draft\n")))
        try fixture.tree.write("post.md", "Draft, with more\n")
        do {
            try await fixture.index.undoLast()
            Issue.record("undo should have been refused")
        } catch {
            #expect(error == .changedSince(fixture.file("post.md")))
        }
        #expect(try fixture.read("post.md") == "Draft, with more\n")
    }

    // MARK: - Echo

    @Test func theEchoOfOurOwnWriteChangesNothing() async throws {
        let tree = try TempTree()
        try tree.write("todo.md", "- Ship it #todo\n")
        let index = IndexService(store: try Store(), latency: 0.05)
        let root = try await index.addRoot(tree.url)
        let item = try #require(try await index.snapshot().items.first?.item)
        try await Task.sleep(for: .milliseconds(200))

        try await index.perform("Complete", .item(item, in: root, .complete))
        let row = try index.store.file(root, "todo.md")
        try await Task.sleep(for: .milliseconds(500))
        // The event arrived and was stat-checked: the row is the one the write recorded.
        #expect(try index.store.file(root, "todo.md")?.hash == row?.hash)
        #expect(try await index.snapshot().items.first?.item.isDone == true)
        await index.stop()
    }

    // MARK: - New Round

    /// New Round's two files: the test file and the bugs, written together and undone together.
    @Test func aNewRoundAndItsBugsAreOneWriteAndOneUndo() async throws {
        let tests = "# Hand tests\n\n- [x] T1. One\n- [ ] T2. Two #fail\n    Result: Broken.\n"
        let bugs = "# Bugs\n\n## Open\n\n- [ ] **Older.**\n\n## Fixed\n"
        let fixture = try await Fixture(["TESTING.md": tests, "BUGS.md": bugs])
        let failed = TestRound.summary(of: tests, path: "TESTING.md").failed
        _ = try await fixture.perform("New Round",
            FileChange(fixture.file("TESTING.md"), .edit {
                TestRound.newRound($0, path: "TESTING.md", version: "0.90.0", date: "2026-10-21", clearResults: true)
            }),
            FileChange(fixture.file("BUGS.md"), .edit { .success(TestRound.logging(failed, ran: nil, in: $0, path: "BUGS.md")) }))
        #expect(try fixture.read("TESTING.md") == "# Hand tests\n\n- 2026-10-21 · 1 passed, 1 failed (T2) · new round for 0.90.0\n\n"
            + "- [ ] T1. One\n- [ ] T2. Two #fail\n    Result:\n")
        #expect(try fixture.read("BUGS.md").contains("- [ ] **Older.**\n- [ ] **T2 failed: Two.** Broken.\n\n## Fixed"))

        let receipt = try await fixture.index.undoLast()
        #expect(receipt.label == "Undo New Round")
        #expect(try fixture.read("TESTING.md") == tests)
        #expect(try fixture.read("BUGS.md") == bugs)
    }

    @Test func aNewRoundCanStartATodoFile() async throws {
        let tests = "# Hand tests\n\n- [ ] T1. One #fail\n"
        let fixture = try await Fixture(["TESTING.md": tests])
        let failed = TestRound.summary(of: tests, path: "TESTING.md").failed
        _ = try await fixture.perform("New Round",
            FileChange(fixture.file("TESTING.md"), .edit {
                TestRound.newRound($0, path: "TESTING.md", version: "1.0", date: "2026-10-21", clearResults: true)
            }),
            FileChange(fixture.file("TODO.md"), .create(TestRound.logging(failed, ran: nil, in: nil, path: "TODO.md"))))
        #expect(try fixture.read("TODO.md") == "- [ ] **T1 failed: One.**\n")
        try await fixture.index.undoLast()
        #expect(try fixture.read("TESTING.md") == tests)
        #expect(!FileManager.default.fileExists(atPath: fixture.tree.absolute("TODO.md")))
    }
}
