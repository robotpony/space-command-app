import Foundation

/// New Round for a test file (`TESTING.md`, `TESTS.md`, `TEST.md`): it
/// unticks the passed tests, clears their Result lines, and logs the round
/// that ended under the title; the failures it's asked to can be logged as
/// open bugs (docs/design/mocks/test-rounds.html). Pure: text in, text out,
/// so the Writer runs it on each file as it stands when it writes.
public enum TestRound {
    /// One test, as New Round reads it.
    public struct Test: Equatable, Sendable {
        /// `T28`, when the test leads with one.
        public var id: String?
        /// Its first sentence, without the id or tags.
        public var name: String
        public var state: TestState
        /// What its Result line says, if anything.
        public var result: String?
        public var line: Int

        /// How it's named in a log or a bug: `T28`, or its name.
        public var label: String { id ?? name }
    }

    /// The round that's ending: its tests by state, and the version it was
    /// for, from the last log line ("new round for 0.88.8").
    public struct Summary: Equatable, Sendable {
        public var tests: [Test]
        public var ran: String?

        public var passed: Int { tests.count { $0.state == .pass } }
        public var failed: [Test] { tests.filter { $0.state == .fail } }
        public var notRun: Int { tests.count { $0.state == .notRun } }
    }

    public static func summary(of text: String, path: String) -> Summary {
        let lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        let tests = DocumentParser.parse(document, path: path, format: TaskFormat.resolve(path: path)).items
            .compactMap { item -> Test? in
                guard let state = item.testState else { return nil }
                let (id, name) = idAndName(item)
                return Test(id: id, name: name, state: state, result: result(after: item.line, in: document), line: item.line)
            }
        let ran = document.lines.lazy.compactMap { RoundLog.version(in: $0.text) }.first
        return Summary(tests: tests, ran: ran)
    }

    /// The test file for the next round: passed tests unticked (a failed
    /// one keeps its `#fail` or `[!]` until it passes in a later round),
    /// Result lines emptied if asked, and the ended round logged under the
    /// title, newest first.
    public static func newRound(_ text: String, path: String, version: String, date: String,
                                clearResults: Bool) -> Result<String, Refusal> {
        let summary = summary(of: text, path: path)
        guard !summary.tests.isEmpty else { return .failure(.notApplicable("There are no tests in it.")) }
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        for test in summary.tests where test.state == .pass {
            if let open = LineEdit.settingCheckbox(document[test.line], to: " ") { lines[test.line] = open }
        }
        if clearResults {
            for line in document.lines where line.isBody {
                if let match = line.text.wholeMatch(of: /(\s+)Result:.*/) { lines[line.index] = "\(match.1)Result:" }
            }
        }
        let entry = RoundLog.line(date: date, summary: summary, next: version)
        lines.replace(0..<lines.count, with: RoundLog.inserting(entry, into: lines.contents, document: document))
        return .success(lines.text)
    }

    /// `failures` logged as open bugs in `bugs` (nil: a new file), each the
    /// way the file's open entries are written: at the end of its `## Open`
    /// section, or the file, with a box unless its open entries have none.
    /// One already logged and still open is left out.
    public static func logging(_ failures: [Test], ran: String?, in bugs: String?, path: String) -> String {
        let text = bugs ?? ""
        let fresh = failures.filter { !isLogged($0, in: text, path: path) }
        var lines = text.isEmpty ? [] : TextLines(text).contents
        guard !fresh.isEmpty else { return text }
        let document = MarkdownDocument(lines: lines)
        let open = openSection(in: document)
        let boxed = WellKnownFile.todo.matches(path) || usesBoxes(document, in: open)
        let entries = fresh.map { entry(for: $0, ran: ran, boxed: boxed) }
        if let open {
            // After the section's last line with text, or under its heading.
            let last = (open.lowerBound..<open.upperBound).last { !lines[$0].trimmingWhitespace().isEmpty } ?? open.lowerBound
            var insert = entries
            if last == open.lowerBound { insert.insert("", at: 0) }
            lines.insert(contentsOf: insert, at: last + 1)
        } else {
            while let end = lines.last, end.trimmingWhitespace().isEmpty { lines.removeLast() }
            if let end = lines.last, MarkdownLine(index: 0, text: end, region: .body).listItem == nil { lines.append("") }
            lines.append(contentsOf: entries)
        }
        var file = TextLines(text.isEmpty ? "\n" : text)
        file.replace(0..<file.count, with: lines)
        if !file.endsWithNewline, var last = file.lines.popLast() {
            last.terminator = file.newline
            file.lines.append(last)
        }
        return file.text
    }

    /// Logged and still open: an open item in `bugs` saying "T28 failed".
    public static func isLogged(_ test: Test, in bugs: String, path: String) -> Bool {
        let needle = "\(test.label) failed".lowercased()
        return DocumentParser.parse(bugs, path: path).items.contains { !$0.isDone && $0.text.lowercased().contains(needle) }
    }

    /// `- [ ] **T28 failed: The Dock badge (0.88.8).** Its Result note`
    static func entry(for test: Test, ran: String?, boxed: Bool) -> String {
        let version = ran.map { " (\($0))" } ?? ""
        let note = test.result.map { " \($0)" } ?? ""
        return "- \(boxed ? "[ ] " : "")**\(test.label) failed: \(test.name)\(version).**\(note)"
    }

    // MARK: - Reading

    /// `T28. The Dock badge (0.83.1). Run /debug …` → (`T28`, `The Dock badge (0.83.1)`).
    /// How a test is known across rounds: its T-number, else its name
    /// (docs/design/focus.md, Focus the failed tests, question 18).
    public static func label(of item: Item) -> String {
        let (id, name) = idAndName(item)
        return id ?? name
    }

    static func idAndName(_ item: Item) -> (String?, String) {
        var text = ItemText.label(item.displayText)
        var id: String?
        if let match = text.prefixMatch(of: /(T\d+)\.?\s*/) {
            id = String(match.1)
            text = String(text[match.range.upperBound...])
        }
        if let end = text.firstRange(of: ". ") { text = String(text[..<end.lowerBound]) }
        text = text.trimmingWhitespace()
        if text.hasSuffix(".") { text.removeLast() }
        return (id, text.isEmpty ? (id ?? item.displayText) : text)
    }

    /// The text of the first `Result:` line under the test's line, before the next top-level line.
    static func result(after line: Int, in document: MarkdownDocument) -> String? {
        for next in document.lines.dropFirst(line + 1) {
            if next.text.trimmingWhitespace().isEmpty { continue }
            guard next.text.first == " " || next.text.first == "\t" else { return nil }
            if let match = next.text.wholeMatch(of: /\s+Result:\s*(.*)/) {
                let note = String(match.1).trimmingWhitespace()
                return note.isEmpty ? nil : note
            }
        }
        return nil
    }

    /// The `## Open` section's lines, heading first, up to the next `##` or `#`.
    static func openSection(in document: MarkdownDocument) -> Range<Int>? {
        guard let start = document.lines.first(where: {
            guard let heading = $0.heading, heading.level == 2 else { return false }
            return SectionStatus.sectionStatus(heading.text) == false
        })?.index else { return nil }
        let end = document.lines.dropFirst(start + 1).first { ($0.heading?.level ?? 9) <= 2 }?.index ?? document.lines.count
        return start..<end
    }

    /// Whether the open entries carry boxes: yes when any does, or there are none.
    static func usesBoxes(_ document: MarkdownDocument, in open: Range<Int>?) -> Bool {
        let entries = document.lines.filter { line in
            (open?.contains(line.index) ?? true) && line.isBody && line.listItem?.indent == 0
        }
        return entries.isEmpty || entries.contains { $0.listItem?.checkbox != nil }
    }
}

/// A test file's round log: one line per round under the title, newest
/// first, set off by blank lines (questions 41 and the commander's wording):
/// `- 2026-10-21 · 0.88.8: 30 passed, 2 failed (T28, T37), 4 not run · new round for 0.88.9`.
/// Its lines aren't tests.
public enum RoundLog {
    /// Whether a line is one of the log's.
    public static func matches(_ text: String) -> Bool {
        text.prefixMatch(of: #/- \d{4}-\d{2}-\d{2} · /#) != nil && text.contains(" · new round for ")
    }

    /// The version a log line's new round was for.
    static func version(in text: String) -> String? {
        guard matches(text), let match = text.firstMatch(of: #/ · new round for (\S+)\s*$/#) else { return nil }
        return String(match.1)
    }

    static func line(date: String, summary: TestRound.Summary, next: String) -> String {
        var parts = ["\(summary.passed) passed"]
        let failed = summary.failed
        if !failed.isEmpty {
            let ids = failed.compactMap(\.id)
            parts.append("\(failed.count) failed" + (ids.isEmpty ? "" : " (\(ids.joined(separator: ", ")))"))
        }
        if summary.notRun > 0 { parts.append("\(summary.notRun) not run") }
        let ran = summary.ran.map { "\($0): " } ?? ""
        return "- \(date) · \(ran)\(parts.joined(separator: ", ")) · new round for \(next)"
    }

    /// `entry` at the top of the log under the title (the first `#`
    /// heading), starting the log if there isn't one.
    static func inserting(_ entry: String, into lines: [String], document: MarkdownDocument) -> [String] {
        var lines = lines
        let title = document.lines.first { $0.heading?.level == 1 }?.index
        var next = (title ?? -1) + 1
        while next < lines.count, lines[next].trimmingWhitespace().isEmpty { next += 1 }
        if next < lines.count, matches(lines[next]) {
            lines.insert(entry, at: next)
            return lines
        }
        let head = title.map { Array(lines[...$0]) + [""] } ?? []
        return head + [entry, ""] + lines[next...]
    }
}
