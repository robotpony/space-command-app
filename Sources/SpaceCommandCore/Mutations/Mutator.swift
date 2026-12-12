import Foundation

/// Applies mutations to file text. Pure: the Writer reads the file, calls
/// this, and writes what comes back.
public enum Mutator {
    /// Locates the anchored item in `text` (re-parsed, never by line
    /// number), then applies the change.
    /// `now` and `calendar` say whether a dated snooze has woken, so a
    /// test can fix them (CR-16).
    public static func apply(_ mutation: Mutation, to anchor: Anchor, in text: String,
                             formats: [TaskFormat] = [], now: Date = Date(), calendar: Calendar = .current) -> Result<Edit, Refusal> {
        let parsed = parse(text, path: anchor.path, formats: formats)
        switch Locator.locate(anchor, in: parsed.items) {
        case .missing:
            return .failure(.missing(path: anchor.path))
        case .ambiguous(let candidates):
            return .failure(.ambiguous(candidates))
        case .found(let item):
            return apply(mutation, to: item, lines: parsed.lines, document: parsed.document, format: parsed.format,
                         now: now, calendar: calendar)
        }
    }

    /// Applies the change to the item on `line`, for when the user picked
    /// one of several candidates.
    /// With `expecting`, refused unless the item there still has that
    /// anchor text: the file may have moved since the user picked.
    public static func apply(_ mutation: Mutation, toItemOn line: Int, path: String, in text: String,
                             formats: [TaskFormat] = [], expecting: String? = nil, now: Date = Date(),
                             calendar: Calendar = .current) -> Result<Edit, Refusal> {
        let parsed = parse(text, path: path, formats: formats)
        guard let item = parsed.items.first(where: { $0.line == line }),
              expecting.map({ $0 == item.anchor.text }) ?? true else {
            return .failure(.missing(path: path))
        }
        return apply(mutation, to: item, lines: parsed.lines, document: parsed.document, format: parsed.format,
                     now: now, calendar: calendar)
    }

    private static func parse(_ text: String, path: String, formats: [TaskFormat])
        -> (lines: TextLines, document: MarkdownDocument, items: [Item], format: TaskFormat) {
        let lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        let format = TaskFormat.resolve(path: path, custom: formats)
        let items = DocumentParser.parse(document, path: path, format: format).items
        return (lines, document, items, format)
    }

    static func apply(_ mutation: Mutation, to item: Item, lines: TextLines, document: MarkdownDocument, format: TaskFormat,
                      now: Date = Date(), calendar: Calendar = .current) -> Result<Edit, Refusal> {
        if mutation == .completeInPost {
            guard item.status == .open else { return .failure(.notApplicable("Already done.")) }
            if item.form != .pattern, item.form != .headerNested, item.source != .taggedHeading, item.continuation == nil,
               let removed = CommentTask.removing(line: item.line, in: lines) {
                return .success(Edit(text: removed.text, line: min(item.line, max(removed.count - 1, 0))))
            }
            return apply(.complete, to: item, lines: lines, document: document, format: format, now: now, calendar: calendar)
        }
        if item.form == .pattern, mutation == .complete || mutation == .reopen {
            guard case .pattern(let pattern) = format.reader else {
                return .failure(.notApplicable("Its format has no pattern."))
            }
            return setPatternDone(item, document[item.line], pattern: pattern, done: mutation == .complete)
                .map { newText in
                    var lines = lines
                    lines[item.line] = newText
                    return Edit(text: lines.text, line: item.line)
                }
        }

        if item.form == .headerNested, mutation == .complete || mutation == .reopen {
            return BlockMover.move(item, toClosed: mutation == .complete, in: lines)
        }

        let written = ItemLines(item.lines.map { document[$0] })
        let edited: Result<ItemLines, Refusal>
        switch mutation {
        case .complete, .completeInPost: edited = complete(item, written)
        case .reopen: edited = reopen(item, written)
        case .setPriority(let priority): edited = setPriority(priority, item, written)
        case .snooze(let day): edited = snooze(item, written, until: day, snoozedNow: item.isSnoozed(at: now, calendar: calendar))
        case .unsnooze: edited = unsnooze(item, written, snoozedNow: item.isSnoozed(at: now, calendar: calendar))
        case .focus: edited = focus(item, written)
        case .unfocus: edited = unfocus(item, written)
        case .makeTask: edited = makeTask(item, written)
        case .setTest(let state): edited = setTest(state, item, written)
        case .setTriage(let record):
            edited = item.kind == .triage ? .success(TriageRecord.writing(record, on: written))
                : .failure(.notApplicable("It isn't a triage item."))
        }
        return edited.map { new in
            var lines = lines
            for (offset, index) in item.lines.enumerated() { lines[index] = new.lines[offset].text }
            // A carrying line left with nothing on it (its only tag taken
            // off) goes, so it doesn't leave a blank line in the list.
            for (offset, index) in item.lines.enumerated().reversed() where offset > 0
                && new.lines[offset].isBlank && !written.lines[offset].isBlank {
                lines.lines.remove(at: index)
            }
            return Edit(text: lines.text, line: item.line)
        }
    }

    // MARK: - Done

    static func complete(_ item: Item, _ written: ItemLines) -> Result<ItemLines, Refusal> {
        guard item.status == .open else { return .failure(.notApplicable("Already done.")) }
        if item.source == .taggedHeading, !item.childLines.isEmpty {
            return .failure(.notApplicable("Complete the items under this heading one by one."))
        }
        var new = written
        switch item.form {
        case .headerStandalone:
            new.set(0, LineEdit.appending(written.head.text, text: "✅ RESOLVED"))
            return .success(new)
        default:
            break
        }

        var changed = false
        // A failed test that's ticked has passed.
        let fails = new.tags { $0.role == .fail }
        if item.testState == .fail, !fails.isEmpty {
            new.removing(fails)
            changed = true
        }
        if new.head.listItem?.checkbox != nil, let checked = LineEdit.settingCheckbox(new.head, to: "x") {
            new.set(0, checked)
            changed = true
        }
        // Each line re-read: removing a fail tag moved every range after it.
        for found in new.tags(where: { $0.role == .todo }).reversed() {
            new.renaming(found, to: found.tag.name == "todos" ? "todones" : "todone")
            changed = true
        }
        if changed { return .success(new) }

        // A TODO line with no box or tag of its own is struck through,
        // which reads as done everywhere (question 112).
        if TodoMarker.isMarked(written.head) { return .success(written.struckThrough()) }
        if item.form == .plainBullet, item.kind == .todo || item.kind == .bug,
           let boxed = LineEdit.insertingCheckbox(written.head, checked: true) {
            new.set(0, boxed)
            return .success(new)
        }
        if item.kind == .idea || item.kind == .principle || item.form == .plainBullet {
            // Let Go: the idea stays, struck through.
            return .success(written.struckThrough())
        }
        return .failure(.notApplicable("Nothing on this line marks it as a task."))
    }

    static func reopen(_ item: Item, _ written: ItemLines) -> Result<ItemLines, Refusal> {
        guard item.status == .done else { return .failure(.notApplicable("Already open.")) }
        let head = written.head
        if item.source == .taggedHeading, !item.childLines.isEmpty, !head.tags.contains(where: { $0.role == .todone }) {
            return .failure(.notApplicable("It's done because everything under it is. Reopen one of those."))
        }
        var new = written
        switch item.form {
        case .headerStandalone:
            // Only the marker Complete appends, at the heading's end: never
            // "resolved" inside its title ("Unresolved crash").
            guard let range = head.text.firstRange(of: /\s*✅?\s*(\*\*)?\bRESOLVED(\*\*)?\s*$/.ignoresCase()) else {
                return .failure(.notApplicable("Its heading doesn't say it's resolved."))
            }
            var text = head.text
            text.removeSubrange(range)
            new.set(0, text)
            return .success(new)
        default:
            break
        }

        var changed = false
        if head.listItem?.checkbox?.isDone == true, let open = LineEdit.settingCheckbox(head, to: " ") {
            new.set(0, open)
            changed = true
        }
        let todones = new.tags { $0.role == .todone }
        for found in todones.reversed() {
            new.renaming(found, to: found.tag.name == "todones" ? "todos" : "todo")
        }
        if changed || !todones.isEmpty { return .success(new.unstruck() ?? new) }
        if let unstruck = written.unstruck() { return .success(unstruck) }
        return .failure(.notApplicable("It's done because of the section it's in. Move it to reopen it."))
    }

    /// Only a one-character `done` group (`[ ]` style) can be flipped in place.
    private static func setPatternDone(_ item: Item, _ line: MarkdownLine, pattern: LinePattern,
                                       done: Bool) -> Result<String, Refusal> {
        guard item.isDone != done else { return .failure(.notApplicable(done ? "Already done." : "Already open.")) }
        guard let match = pattern.match(line.text, using: pattern.regex), let group = match.done,
              group.value.count == 1 else {
            return .failure(.notApplicable("Its format has no one-character done mark to change."))
        }
        return .success(LineEdit.replacing(line.text, utf16: group.range, with: done ? "x" : " "))
    }

    // MARK: - Tags

    static func setPriority(_ priority: Priority?, _ item: Item, _ written: ItemLines) -> Result<ItemLines, Refusal> {
        let existing = written.tags { if case .priority = $0.role { true } else { false } }
        var new = written
        guard let priority else {
            guard !existing.isEmpty else {
                return .failure(.notApplicable(item.priority == nil
                    ? "It has no priority." : "Its priority comes from its heading."))
            }
            new.removing(existing)
            return .success(new)
        }
        guard let first = existing.first else {
            new.appending(tag: priority.tag)
            return .success(new)
        }
        if existing.count == 1, first.tag.name == priority.tag {
            return .failure(.notApplicable("Already #\(priority.tag)."))
        }
        // Replace the first in place, drop any others.
        new.removing(Array(existing.dropFirst()))
        new.renaming(first, to: priority.tag)
        return .success(new)
    }

    static func snooze(_ item: Item, _ written: ItemLines, until day: SnoozeDay?, snoozedNow: Bool) -> Result<ItemLines, Refusal> {
        let name = day?.tag ?? "snooze"
        let existing = written.tags { $0.role == .snooze }
        var new = written
        guard let first = existing.first else {
            // Under a heading or file that's snoozed now, the line has
            // nothing of its own to change.
            guard !snoozedNow else { return .failure(.notApplicable("Its heading is snoozed.")) }
            new.appending(tag: name)
            return .success(new)
        }
        // Bare for bare, any alias, or the same day already written so.
        if day == nil, existing.allSatisfy({ !$0.tag.raw.contains("/") }) {
            return .failure(.notApplicable("Already snoozed."))
        }
        if let day, existing.count == 1, first.tag.name == name {
            return .failure(.notApplicable("Already snoozed until \(day)."))
        }
        // Replace the first in place, drop any others; always written as
        // `#snooze`, whatever alias was there.
        new.removing(Array(existing.dropFirst()))
        new.replacing(first, with: "#" + name)
        return .success(new)
    }

    static func unsnooze(_ item: Item, _ written: ItemLines, snoozedNow: Bool) -> Result<ItemLines, Refusal> {
        let snoozes = written.tags { $0.role == .snooze }
        guard !snoozes.isEmpty else {
            return .failure(.notApplicable(snoozedNow ? "Its heading is snoozed." : "It isn't snoozed."))
        }
        // A spent date is the record that it was snoozed: it stays.
        guard snoozedNow else { return .failure(.notApplicable("It isn't snoozed.")) }
        var new = written
        new.removing(snoozes)
        return .success(new)
    }

    static func focus(_ item: Item, _ written: ItemLines) -> Result<ItemLines, Refusal> {
        guard !item.isFocus else { return .failure(.notApplicable("Already the focus.")) }
        var new = written
        new.appending(tag: "focus")
        return .success(new)
    }

    static func unfocus(_ item: Item, _ written: ItemLines) -> Result<ItemLines, Refusal> {
        let focus = written.tags { $0.role == .focus }
        guard !focus.isEmpty else {
            guard item.isFocus else { return .failure(.notApplicable("It isn't the focus.")) }
            // Named, so you can find the heading to change.
            return .failure(.notApplicable(item.section.map { "Its focus comes from its heading, \($0)." }
                ?? "Its focus comes from its heading."))
        }
        var new = written
        new.removing(focus)
        return .success(new)
    }

    // MARK: - Tests

    static func setTest(_ state: TestState, _ item: Item, _ written: ItemLines) -> Result<ItemLines, Refusal> {
        guard let current = item.testState, let box = written.head.listItem?.checkbox else {
            return .failure(.notApplicable("It isn't a test in a test file."))
        }
        guard current != state else {
            let already: String = switch state {
            case .notRun: "Not run yet."
            case .pass: "Already passed."
            case .fail: "Already failed."
            }
            return .failure(.notApplicable(already))
        }
        let fails = written.tags { $0.role == .fail }
        var new = written
        if state != .fail { new.removing(fails) }
        switch state {
        case .pass:
            if let checked = LineEdit.settingCheckbox(new.head, to: "x") { new.set(0, checked) }
        case .notRun:
            if let open = LineEdit.settingCheckbox(new.head, to: " ") { new.set(0, open) }
        case .fail:
            if box.isDone, let open = LineEdit.settingCheckbox(new.head, to: " ") { new.set(0, open) }
            if fails.isEmpty { new.appending(tag: "fail") }
        }
        return .success(new)
    }

    static func makeTask(_ item: Item, _ written: ItemLines) -> Result<ItemLines, Refusal> {
        guard item.kind == .idea else { return .failure(.notApplicable("It isn't an idea.")) }
        let ideas = written.tags { $0.role == .idea }
        var new = written
        guard !ideas.isEmpty else {
            // An idea under an #idea heading carries no tag; an explicit #todo wins.
            new.appending(tag: "todo")
            return .success(new)
        }
        for found in ideas.reversed() {
            new.renaming(found, to: found.tag.name == "ideas" ? "todos" : "todo")
        }
        return .success(new)
    }
}

/// An item's lines as written: its first, then any that carry it on when it
/// wraps (`Wrapping`). A tag is changed on whichever line it sits on; a new
/// one goes at the end of the last line, and a strike-through runs from the
/// first line's text to the last's.
struct ItemLines {
    private(set) var lines: [MarkdownLine]

    init(_ lines: [MarkdownLine]) {
        self.lines = lines
    }

    var head: MarkdownLine { lines[0] }

    /// The tags that match, in reading order, each with the line it's on.
    func tags(where matches: (Tag) -> Bool) -> [(line: Int, tag: Tag)] {
        lines.indices.flatMap { index in lines[index].tags.filter(matches).map { (index, $0) } }
    }

    mutating func set(_ index: Int, _ text: String) {
        lines[index] = MarkdownLine(index: lines[index].index, text: text, region: .body)
    }

    /// Removes tags found by `tags(where:)` before any other change.
    mutating func removing(_ found: [(line: Int, tag: Tag)]) {
        for index in Set(found.map(\.line)) {
            set(index, LineEdit.removing(lines[index].text, tags: found.filter { $0.line == index }.map(\.tag)))
        }
    }

    /// Renames a tag found by `tags(where:)`; a change earlier on the same
    /// line moves it, so rename right to left.
    mutating func renaming(_ found: (line: Int, tag: Tag), to name: String) {
        set(found.line, LineEdit.renaming(lines[found.line].text, tag: refreshed(found), to: name))
    }

    mutating func replacing(_ found: (line: Int, tag: Tag), with text: String) {
        set(found.line, LineEdit.replacing(lines[found.line].text, utf16: refreshed(found).range, with: text))
    }

    /// The same tag on its line as it now reads, matched by name and order.
    private func refreshed(_ found: (line: Int, tag: Tag)) -> Tag {
        let line = lines[found.line]
        if line.tags.contains(where: { $0.range == found.tag.range && $0.raw == found.tag.raw }) { return found.tag }
        return line.tags.last { $0.raw == found.tag.raw && $0.range.lowerBound <= found.tag.range.lowerBound }
            ?? line.tags.first { $0.raw == found.tag.raw } ?? found.tag
    }

    mutating func appending(tag name: String) {
        set(lines.count - 1, LineEdit.appending(lines[lines.count - 1].text, tag: name))
    }

    mutating func appending(text: String) {
        set(lines.count - 1, LineEdit.appending(lines[lines.count - 1].text, text: text))
    }

    /// The last line with words of its own: where a strike-through ends.
    private var lastWords: Int {
        lines.indices.last { index in
            let (start, end) = LineEdit.textSpan(lines[index])
            return end > start
        } ?? 0
    }

    /// The item's text wrapped in `~~`, from the start of its first line's
    /// text to the end of its last, trailing tags left outside.
    func struckThrough() -> ItemLines {
        guard lines.count > 1 else {
            var new = self
            new.set(0, LineEdit.strikingThrough(head))
            return new
        }
        var new = self
        let last = lastWords
        let end = LineEdit.textSpan(lines[last]).1
        new.set(last, LineEdit.replacing(lines[last].text, utf16: end..<end, with: "~~"))
        let start = LineEdit.textSpan(new.head).0
        new.set(0, LineEdit.replacing(new.head.text, utf16: start..<start, with: "~~"))
        return new
    }

    /// The `~~` around the whole item taken off, or nil when it isn't struck through so.
    func unstruck() -> ItemLines? {
        guard lines.count > 1 else {
            guard let text = LineEdit.unstriking(head) else { return nil }
            var new = self
            new.set(0, text)
            return new
        }
        let tilde: UInt16 = 0x7E
        let last = lastWords
        let (start, _) = LineEdit.textSpan(head)
        let (_, end) = LineEdit.textSpan(lines[last])
        let first = Array(head.text.utf16)
        let final = Array(lines[last].text.utf16)
        guard last > 0, start + 2 <= first.count, first[start] == tilde, first[start + 1] == tilde,
              end >= 2, final[end - 1] == tilde, final[end - 2] == tilde else { return nil }
        var new = self
        new.set(last, LineEdit.replacing(lines[last].text, utf16: (end - 2)..<end, with: ""))
        new.set(0, LineEdit.replacing(head.text, utf16: start..<(start + 2), with: ""))
        return new
    }
}
