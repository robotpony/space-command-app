/// The built-in shapes a task file can have.
public enum TaskShape: String, Equatable, Sendable, Codable, CaseIterable {
    /// Top-level bullets, one item each (`TODO.md`).
    case checkboxList = "checkbox-list"
    /// `###` items under `## Open` / `## Fixed` style sections (`BUGS.md`).
    case headerReport = "header-report"
    /// Items come from tags: the default for any Markdown file.
    case taggedLines = "tagged-lines"
    /// Phases (`##`) with checkboxes (`PLAN.md`).
    case plan
    /// A custom format's regex.
    case pattern
}

/// Words that mark a section heading as closed or open. Used to read the
/// status of items that carry none of their own. They match whole words, so
/// "Reopened" isn't "open"; a closed word after "not", or one that starts
/// with "un" ("Unresolved", "not fixed"), reads as open.
enum SectionStatus {
    static let closedWords: Set<String> = ["fixed", "resolved", "completed", "done", "closed"]
    static let openWords: Set<String> = ["open", "todo", "todos", "active", "future", "enhancement", "enhancements"]
    private static let negators: Set<String> = ["not"]

    /// The heading's words, lowercased, split at anything but letters and digits.
    private static func words(_ heading: String) -> [Substring] {
        heading.lowercased().split { !$0.isLetter && !$0.isNumber }
    }

    /// A word's status: closed, open, or `nil`, with "un…" and "not" before
    /// a closed word reading as open.
    private static func status(of word: Substring, after previous: Substring?) -> Bool? {
        let word = String(word)
        if closedWords.contains(word) { return previous.map { negators.contains(String($0)) } == true ? false : true }
        if word.hasPrefix("un"), closedWords.contains(String(word.dropFirst(2))) { return false }
        if openWords.contains(word) { return false }
        return nil
    }

    /// `true` for a closed section, `false` for an open one, `nil` when the
    /// heading doesn't say. A closed word wins over an open one, as before.
    static func classify(_ heading: String) -> Bool? {
        let words = words(heading)
        var found: Bool?
        for (i, word) in words.enumerated() {
            guard let status = status(of: word, after: i > 0 ? words[i - 1] : nil) else { continue }
            if status { return true }
            found = false
        }
        return found
    }

    /// Stricter: a heading that is only a status word (`## Open`,
    /// `## Completed ✓`, `## Not fixed`). `## Issue: crash on save ✅ RESOLVED`
    /// has a real title, so it's an item heading, not a section.
    static func sectionStatus(_ heading: String) -> Bool? {
        guard let status = classify(heading) else { return nil }
        let words = words(heading)
        let onlyStatus = words.enumerated().allSatisfy { i, word in
            negators.contains(String(word)) || self.status(of: word, after: i > 0 ? words[i - 1] : nil) != nil
        }
        let rest = heading.filter { !$0.isLetter && !$0.isNumber }
        guard onlyStatus, rest.allSatisfy({ "✓✅*:._- \t".contains($0) }) else { return nil }
        return status
    }
}

/// `TODO.md`-style files: each top-level bullet is an item. Done is a
/// checked box, a strike-through (with a box or without), a leading `✓`,
/// or a closed section (`## Done`) for bullets without a box. Indented bullets belong to the
/// item above.
enum CheckboxListParser {
    public static func parse(_ document: MarkdownDocument, path: String, kind defaultKind: ItemKind) -> [Item] {
        var items: [Item] = []
        var section: String?
        var sectionClosed: Bool?
        for line in document.lines where line.isBody {
            if let heading = line.heading {
                section = ItemText.label(heading.text).nilIfEmpty
                sectionClosed = SectionStatus.classify(heading.text)
                continue
            }
            // A numbered line is an item only with a box (`1. [ ] Ship`):
            // without one it's a step in prose.
            guard let listItem = line.listItem, listItem.indent == 0, !listItem.ordered || listItem.checkbox != nil,
                  ItemText.hasContent(line) else { continue }
            // A test file's round log isn't a list of tests.
            if listItem.checkbox == nil, RoundLog.matches(line.text), WellKnownFile.tests.matches(path) { continue }

            let done: Bool
            if let checkbox = listItem.checkbox {
                // A strike-through is done in every file, an empty box or not
                // (docs/design/tasks.md › A strike-through means done everywhere).
                done = checkbox.isDone || ItemText.isStruckThrough(content: line.content)
            } else if line.content.hasPrefix("✓") || ItemText.isStruckThrough(content: line.content) {
                done = true
            } else {
                done = sectionClosed ?? false
            }
            let roles = line.tags.map(\.role)
            // A failed test is open, ticked or not: it needs a fix and another run.
            let failed = roles.contains(.fail) && WellKnownFile.tests.matches(path)
            var item = TaggedLinesParser.makeItem(
                line, document: document, path: path,
                kind: explicitKind(roles) ?? defaultKind,
                status: (done || roles.contains(.todone)) && !failed ? .done : .open,
                source: .taskFile(.checkboxList), section: section)
            item.form = listItem.checkbox == nil ? .plainBullet : .checkbox
            items.append(item)
        }
        return items
    }

    /// An explicit kind tag wins over the file's default kind.
    static func explicitKind(_ roles: [TagRole]) -> ItemKind? {
        for role in roles {
            switch role {
            case .todo, .todone: return .todo
            case .idea: return .idea
            case .bug: return .bug
            case .principle: return .principle
            default: continue
            }
        }
        return nil
    }
}

/// `BUGS.md`-style write-ups: a `###` heading under a `## Open` or `## Fixed`
/// section is one item, its block running to the next `##` or `###`. A `##`
/// heading that isn't a status section is an item of its own
/// (`## Issue: ...`), and the `###`s under it are its body.
enum HeaderReportParser {
    public static func parse(_ document: MarkdownDocument, path: String, kind defaultKind: ItemKind) -> [Item] {
        var items: [Item] = []
        var sectionClosed: Bool?
        var section: String?
        var inStatusSection = false

        for line in document.lines where line.isBody {
            guard let heading = line.heading, heading.level == 2 || heading.level == 3 else { continue }
            if heading.level == 2 {
                if let status = SectionStatus.sectionStatus(heading.text) {
                    inStatusSection = true
                    sectionClosed = status
                    section = ItemText.label(heading.text).nilIfEmpty
                    continue
                }
                inStatusSection = false
                section = nil
                let block = blockRange(document, from: line.index, boundaryLevels: 1...2)
                let done = SectionStatus.classify(heading.text) == true
                items.append(makeItem(line, block: block, document: document, path: path,
                                      kind: defaultKind, done: done, form: .headerStandalone, section: nil))
            } else if inStatusSection {
                let block = blockRange(document, from: line.index, boundaryLevels: 1...3)
                items.append(makeItem(line, block: block, document: document, path: path,
                                      kind: defaultKind, done: sectionClosed ?? false,
                                      form: .headerNested, section: section))
            }
        }
        return items
    }

    /// True when the file reads as a header report: it has `###` items
    /// outside code, no top-level checkboxes, and either a status section
    /// (`## Open`) or no top-level bullets. `###` alone isn't enough: an
    /// `IDEAS.md` with checkboxes under `### History essays` is a list with
    /// headings, not a report, and so is a `BUGS.md` whose `## Open` groups
    /// its checkboxes under `###`s (a tick there would move the whole group
    /// to `## Fixed`). A write-up with plain bullets inside one item's body
    /// is still a report.
    public static func matches(_ document: MarkdownDocument) -> Bool {
        var hasItemHeading = false
        var hasStatusSection = false
        var hasTopLevelBullet = false
        for line in document.lines where line.isBody {
            if let heading = line.heading {
                if heading.level == 3 { hasItemHeading = true }
                if heading.level == 2, SectionStatus.sectionStatus(heading.text) != nil { hasStatusSection = true }
            } else if let item = line.listItem, item.indent == 0, !item.ordered {
                if item.checkbox != nil { return false }
                hasTopLevelBullet = true
            }
        }
        return hasItemHeading && (hasStatusSection || !hasTopLevelBullet)
    }

    /// True when a header report's items are only headings: none starts
    /// with a T-number (`### T12. …`) and the file has no checkbox at all.
    /// In a test file that's a guide, such as cargo commands under
    /// `## Unit testing`, not a list of tests (T255).
    public static func isGuide(_ document: MarkdownDocument, items: [Item]) -> Bool {
        let numbered = items.contains { ItemText.label($0.displayText).prefixMatch(of: /T\d+\b/) != nil }
        if numbered { return false }
        return !document.lines.contains { $0.isBody && $0.listItem?.checkbox != nil }
    }

    static func blockRange(_ document: MarkdownDocument, from start: Int, boundaryLevels: ClosedRange<Int>) -> Range<Int> {
        var end = start + 1
        while end < document.count {
            if let level = document[end].heading?.level, boundaryLevels.contains(level) { break }
            end += 1
        }
        return start..<end
    }

    static func makeItem(_ line: MarkdownLine, block: Range<Int>, document: MarkdownDocument, path: String,
                         kind defaultKind: ItemKind, done: Bool, form: ItemForm, section: String?) -> Item {
        let tags = block.flatMap { document[$0].tags }
        let roles = tags.map(\.role)
        return Item(path: path,
                    line: line.index,
                    text: line.text,
                    kind: CheckboxListParser.explicitKind(roles) ?? defaultKind,
                    status: done || roles.contains(.todone) ? .done : .open,
                    source: .taskFile(.headerReport),
                    form: form,
                    tags: tags,
                    inheritedTags: [],
                    section: section,
                    childLines: [],
                    block: block,
                    anchor: Anchor.make(path: path, document: document, index: line.index, heading: section))
    }
}
