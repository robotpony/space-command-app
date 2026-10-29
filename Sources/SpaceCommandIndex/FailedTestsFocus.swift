import Foundation
import SpaceCommandCore

/// Failed tests as the focus, and the block focus a tick ends
/// (docs/design/focus.md, Focus the failed tests, decided, questions 18–22).
extension TaskList {
    /// A failed-tests focus's card key: one per test file.
    public static func testsKey(_ file: RootPath) -> Key {
        Key(file: file, text: "#focus", heading: "\u{0}failed tests")
    }

    /// A test file's failed tests, by label, in file order.
    public static func failedTests(in file: RootPath, of snapshot: IndexSnapshot) -> [String] {
        tests(in: file, of: snapshot).filter { $0.item.testState == .fail }.map { TestRound.label(of: $0.item) }
    }

    static func tests(in file: RootPath, of snapshot: IndexSnapshot) -> [IndexedItem] {
        snapshot.items.filter { $0.file == file && $0.item.testState != nil }.sorted { $0.item.line < $1.item.line }
    }

    /// Failed tests made the focus, as the item its card shows: "3 failed
    /// tests", the labels not yet passed, and Next the first of them. Nil
    /// once each has passed; a test taken out of the file drops out.
    public static func testsFocus(_ kept: FailedTests, in snapshot: IndexSnapshot) -> IndexedItem? {
        let wanted = Set(kept.tests)
        let present = tests(in: kept.file, of: snapshot).filter { wanted.contains(TestRound.label(of: $0.item)) }
        let left = present.filter { $0.item.testState != .pass }
        guard let first = left.first else { return nil }
        let file = kept.file
        let key = testsKey(file)
        let item = Item(path: file.path, line: first.item.line, text: key.text, kind: .todo, status: .open, source: .taggedLine,
                        form: .line, tags: TagExtractor.tags(in: "#focus"), inheritedTags: [], section: nil, childLines: [],
                        block: nil, anchor: Anchor(path: file.path, text: key.text, heading: key.heading, neighbours: 0))
        let project = first.project ?? snapshot.project(containing: file)
        let place = project.flatMap { snapshot.project($0)?.project.name } ?? snapshot.roots.first { $0.id == file.root }?.name ?? ""
        var focus = IndexedItem(root: file.root, item: item, project: project)
        focus.fileFocus = FileFocusFacts(title: "\(present.count) failed \(present.count == 1 ? "test" : "tests")", place: place,
                                         open: left.count, next: first.item.displayText, nextLine: first.item.lineNumber)
        focus.fileFocus?.source = source(file, project: project)
        focus.fileFocus?.tests = left.map { TestRound.label(of: $0.item) }
        return focus
    }

    /// A section, file or failed-tests focus a change has just ended: what
    /// the "what's next" offer needs once the write lands (question 21).
    public struct EndedBlock: Codable, Equatable, Sendable {
        /// The ended focus's card key.
        public var key: Key
        /// Its group's id, whose card makes the offer.
        public var group: String
        public var file: RootPath
        /// Its heading's or `#focus` line, or the first test's: the next
        /// open item is looked for from here.
        public var line: Int
        /// Its tests that failed, by label: the offer's "Focus the N failed
        /// tests". Empty for a failed-tests focus, which ends once they pass.
        public var failed: [String]

        public init(key: Key, group: String, file: RootPath, line: Int, failed: [String]) {
            (self.key, self.group, self.file, self.line, self.failed) = (key, group, file, line, failed)
        }
    }

    /// The block focus that `item` going to `test` (or, with nil, being
    /// ticked) leaves with nothing open: a section or a file whose last
    /// open task it was (a test counts once it's run, failed or passed),
    /// or a failed-tests focus whose last test passes, or the #p0s focus
    /// whose last `#p0` is ticked, which goes first. A post's file focus
    /// lasts until it's published, so it's never one. Nil when none ends.
    public static func ending(_ item: IndexedItem, test: TestState?, kept: KeptFocus, in snapshot: IndexSnapshot) -> EndedBlock? {
        if test == nil, let ended = endingP0s(item, kept: kept, in: snapshot) { return ended }
        let file = item.file
        let key = Key(item)
        let group = id(item.project ?? snapshot.project(containing: file) ?? RootPath(root: file.root, path: ""))
        func state(_ other: IndexedItem) -> TestState? { Key(other) == key ? test : other.item.testState }
        func failed(_ range: (Int) -> Bool) -> [String] {
            tests(in: file, of: snapshot).filter { range($0.item.line) && state($0) == .fail }.map { TestRound.label(of: $0.item) }
        }
        // The failed tests' focus: its last test passes.
        if test == .pass, let set = kept.tests.first(where: { $0.file == file }),
           set.tests.contains(TestRound.label(of: item.item)),
           tests(in: file, of: snapshot).filter({ set.tests.contains(TestRound.label(of: $0.item)) })
               .allSatisfy({ state($0) == .pass }) {
            return EndedBlock(key: testsKey(file), group: group, file: file, line: item.item.line, failed: [])
        }
        // A section or a file: only a change that runs or ticks its last open task.
        let resolves = test.map { $0 != .notRun } ?? true
        guard resolves, SectionFocus.isOpenTask(item.item) else { return nil }
        let others = snapshot.items.filter { $0.file == file && Key($0) != key && SectionFocus.isOpenTask($0.item) }
        if snapshot.focusFiles[file] != nil || kept.files.contains(file), snapshot.post(at: file) == nil, others.isEmpty {
            return EndedBlock(key: fileKey(file), group: group, file: file, line: snapshot.focusFiles[file] ?? 0,
                              failed: failed { _ in true })
        }
        let headings = (snapshot.headings[file] ?? []).filter { $0.focus && $0.contains(item.item.line) }
        if let heading = headings.first(where: { heading in !others.contains { heading.contains($0.item.line) } }) {
            return EndedBlock(key: sectionKey(file, heading: heading.title), group: group, file: file, line: heading.line,
                              failed: failed(heading.contains))
        }
        return nil
    }
}
