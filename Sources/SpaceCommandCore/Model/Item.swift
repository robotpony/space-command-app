import Foundation

/// What an item is.
public enum ItemKind: String, Sendable, Codable, CaseIterable {
    case todo, idea, principle, bug
    /// A line to sort into the plan, Future, or away, under a `#triage`
    /// heading (docs/design/clipboard.md, Triage lists). Decided is done.
    case triage
}

public enum ItemStatus: String, Sendable, Codable {
    case open, done
}

/// A test's state, in a test file (`TESTING.md`, `TESTS.md`, `TEST.md`):
/// three, where every other file's box has two (docs/design/mocks/test-rounds.html).
public enum TestState: String, Sendable, CaseIterable {
    case notRun, pass, fail

    /// A click's step: not run, pass, fail, then pass again, since ticking a
    /// failed test passes it; only ⌥-click clears a fail (question 27).
    public var next: TestState {
        switch self {
        case .notRun: .pass
        case .pass: .fail
        case .fail: .pass
        }
    }
}

/// Where in a file an item came from.
public enum ItemSource: Equatable, Sendable {
    /// A heading carrying `#todo`, `#idea` or `#principle`.
    case taggedHeading
    /// A list item under a tagged heading, which needs no tag of its own.
    case sectionChild
    /// A line carrying its own tag.
    case taggedLine
    /// A line or block in a task file, which needs no tags.
    case taskFile(TaskShape)
}

/// How an item is written, which decides how it's changed.
public enum ItemForm: String, Sendable, Codable {
    /// A list item with a checkbox.
    case checkbox
    /// A list item without one.
    case plainBullet
    /// Any other line: a paragraph or a tagged heading.
    case line
    /// A `##` item heading with no status section around it (`## Issue: ...`).
    case headerStandalone
    /// A `###` item heading inside a `## Open` or `## Fixed` style section.
    case headerNested
    /// A line matched by a custom format's pattern.
    case pattern
}

/// One task, idea, principle or bug, as read from a file.
///
/// Items are values: a re-parse makes new ones. The anchor is what lets the
/// app find the same item again after the file has changed.
public struct Item: Sendable, Equatable {
    /// Path relative to the root it was found in.
    public var path: String
    /// Zero-based line index.
    public var line: Int
    /// The line as written, without its terminator.
    public var text: String
    public var kind: ItemKind
    public var status: ItemStatus
    public var source: ItemSource
    public var form: ItemForm
    /// Tags on the item itself (on a header-report item, anywhere in its block).
    public var tags: [Tag]
    /// Tags on the heading a section child sits under.
    public var inheritedTags: [Tag]
    /// The nearest heading's label, or the tagged heading's for a child.
    public var section: String?
    /// For a tagged heading, the lines of its children.
    public var childLines: [Int]
    /// For a header-report item, its whole block (heading through body).
    public var block: Range<Int>?
    public var anchor: Anchor
    /// For a pattern item, what its `text` group captured.
    public var patternText: String? = nil
    /// The lines after `line` that carry a wrapped item on, when it wraps
    /// (`Wrapping`). `text` and `tags` are then its lines joined with a
    /// space, as Markdown renders them.
    public var continuation: Range<Int>? = nil

    /// Public so the index can store items and read them back.
    public init(path: String, line: Int, text: String, kind: ItemKind, status: ItemStatus,
                source: ItemSource, form: ItemForm, tags: [Tag], inheritedTags: [Tag],
                section: String?, childLines: [Int], block: Range<Int>?, anchor: Anchor,
                patternText: String? = nil, continuation: Range<Int>? = nil) {
        self.path = path
        self.line = line
        self.text = text
        self.kind = kind
        self.status = status
        self.source = source
        self.form = form
        self.tags = tags
        self.inheritedTags = inheritedTags
        self.section = section
        self.childLines = childLines
        self.block = block
        self.anchor = anchor
        self.patternText = patternText
        self.continuation = continuation
    }

    /// Every line the item is written on: its first, then any that carry it on.
    public var lines: Range<Int> { line..<(continuation?.upperBound ?? line + 1) }

    /// One-based, for display.
    public var lineNumber: Int { line + 1 }

    public var isDone: Bool { status == .done }

    /// The item's own priority, else its heading's.
    public var priority: Priority? {
        Self.priority(in: tags) ?? Self.priority(in: inheritedTags)
    }

    /// The focus itself, or under a `### heading #focus`, which makes every
    /// item under it a focus item.
    public var isFocus: Bool { (tags + inheritedTags).contains { $0.role == .focus } }

    /// In a test file, a checkbox line's state: failed with `#fail` or a
    /// `[!]` box (an open box either way, so it counts as open), passed
    /// when ticked, otherwise not run. `#fail` wins over a tick. nil for
    /// anything else.
    public var testState: TestState? {
        guard form == .checkbox, WellKnownFile.tests.matches(path) else { return nil }
        if tags.contains(where: { $0.role == .fail }) || Self.box(of: text) == "!" { return .fail }
        return isDone ? .pass : .notRun
    }

    /// The character in a list item's box, if it has one.
    static func box(of text: String) -> Character? {
        guard case .other(let character)? = MarkdownLine(index: 0, text: text, region: .body).listItem?.checkbox else {
            return nil
        }
        return character
    }

    /// Snoozed itself, or under a snoozed heading, and not yet woken: a
    /// bare `#snooze` holds until it's taken off, a dated one until the
    /// start of its day (docs/design/tasks.md, Snooze dates).
    public var isSnoozed: Bool { isSnoozed(at: Date()) }

    public func isSnoozed(at now: Date, calendar: Calendar = .current) -> Bool {
        guard let tag = snoozeTag else { return false }
        guard let day = tag.snoozeDay else { return true }
        return now < day.start(calendar)
    }

    /// The snooze tag that rules the item: its own, else the nearest
    /// heading's or the file's. Its own wins, spent or not.
    public var snoozeTag: Tag? {
        tags.first { $0.role == .snooze } ?? inheritedTags.first { $0.role == .snooze }
    }

    /// The day a dated snooze wakes, past or to come; nil when the item
    /// isn't snoozed with a date.
    public var snoozeDay: SnoozeDay? { snoozeTag?.snoozeDay }

    /// Whether the item's dated snooze wakes on the day `now` falls on: it
    /// counts as open from that morning, and shows in Today › New's
    /// Unsnoozed today block for the day.
    public func wakesToday(_ now: Date = Date(), calendar: Calendar = .current) -> Bool {
        snoozeDay == SnoozeDay(now, calendar: calendar)
    }

    /// The `@handle`s on the item's line, each once, as first written.
    public var mentions: [String] {
        var seen: Set<String> = []
        return MentionExtractor.mentions(in: text).filter { seen.insert($0.lowercased()).inserted }
    }

    /// Project and category tags, own first, without repeats.
    public var categoryTags: [String] {
        var seen: Set<String> = []
        return (tags + inheritedTags).compactMap { tag in
            guard tag.role == .category, seen.insert(tag.name).inserted else { return nil }
            return tag.name
        }
    }

    /// The text to show: markers, checkbox and strike-through removed. Tags
    /// stay inline, where they were written.
    public var displayText: String {
        if let patternText { return patternText }
        if case .taskFile(.headerReport) = source {
            return MarkdownLine.parseHeading(text)?.text ?? text.trimmingWhitespace()
        }
        return ItemText.display(MarkdownLine(index: line, text: text, region: .body))
    }

    public static func priority(in tags: [Tag]) -> Priority? {
        tags.compactMap { tag -> Priority? in
            if case .priority(let priority) = tag.role { return priority }
            return nil
        }.min()
    }
}

extension Item {
    /// What a task asks, for a list of a file's tasks (docs/design/posts.md,
    /// Tasks in a post): a `#todo` written inside brackets in prose, "(#todo
    /// find link)" or "[#todo GAP: …]", is its bracket's words, without the
    /// tag, each such bracket on the line joined with " · ". Any other item
    /// is its display text.
    public var taskText: String {
        let units = Array(text.utf16)
        let opening: [UInt16: UInt16] = [UInt16(UInt8(ascii: "(")): UInt16(UInt8(ascii: ")")),
                                         UInt16(UInt8(ascii: "[")): UInt16(UInt8(ascii: "]"))]
        let closing = Set(opening.values)
        var parts: [String] = []
        for tag in tags where [.todo, .todone].contains(tag.role) && tag.range.upperBound <= units.count {
            var at = tag.range.lowerBound - 1
            var open: Int?
            while at >= 0 {
                if opening[units[at]] != nil { open = at; break }
                if closing.contains(units[at]) { break }
                at -= 1
            }
            guard let open, let close = opening[units[open]],
                  let end = units[tag.range.upperBound...].firstIndex(of: close) else { continue }
            let words = String(decoding: units[(open + 1)..<tag.range.lowerBound], as: UTF16.self) + " "
                + String(decoding: units[tag.range.upperBound..<end], as: UTF16.self)
            let part = words.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if !part.isEmpty { parts.append(part) }
        }
        return parts.isEmpty ? displayText : parts.joined(separator: " · ")
    }
}
