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
            if item.form != .pattern, item.form != .headerNested, item.source != .taggedHeading,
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

        let line = document[item.line]
        let edited: Result<String, Refusal>
        switch mutation {
        case .complete, .completeInPost: edited = complete(item, line)
        case .reopen: edited = reopen(item, line)
        case .setPriority(let priority): edited = setPriority(priority, item, line)
        case .snooze(let day): edited = snooze(item, line, until: day, snoozedNow: item.isSnoozed(at: now, calendar: calendar))
        case .unsnooze: edited = unsnooze(item, line, snoozedNow: item.isSnoozed(at: now, calendar: calendar))
        case .focus: edited = focus(item, line)
        case .unfocus: edited = unfocus(item, line)
        case .makeTask: edited = makeTask(item, line)
        case .setTest(let state): edited = setTest(state, item, line)
        case .setTriage(let record):
            edited = item.kind == .triage ? .success(TriageRecord.writing(record, on: line.text))
                : .failure(.notApplicable("It isn't a triage item."))
        }
        return edited.map { newText in
            var lines = lines
            lines[item.line] = newText
            return Edit(text: lines.text, line: item.line)
        }
    }

    // MARK: - Done

    static func complete(_ item: Item, _ line: MarkdownLine) -> Result<String, Refusal> {
        guard item.status == .open else { return .failure(.notApplicable("Already done.")) }
        if item.source == .taggedHeading, !item.childLines.isEmpty {
            return .failure(.notApplicable("Complete the items under this heading one by one."))
        }
        switch item.form {
        case .headerStandalone:
            return .success(LineEdit.appending(line.text, text: "✅ RESOLVED"))
        default:
            break
        }

        var text = line.text
        var changed = false
        // A failed test that's ticked has passed.
        let fails = line.tags.filter { $0.role == .fail }
        if item.testState == .fail, !fails.isEmpty {
            text = LineEdit.removing(text, tags: fails)
            changed = true
        }
        let current = MarkdownLine(index: line.index, text: text, region: .body)
        if current.listItem?.checkbox != nil, let checked = LineEdit.settingCheckbox(current, to: "x") {
            text = checked
            changed = true
        }
        // Re-read: removing a fail tag moved every range after it.
        for tag in MarkdownLine(index: line.index, text: text, region: .body).tags.reversed() where tag.role == .todo {
            text = LineEdit.renaming(text, tag: tag, to: tag.name == "todos" ? "todones" : "todone")
            changed = true
        }
        if changed { return .success(text) }

        // A TODO line with no box or tag of its own is struck through,
        // which reads as done everywhere (question 112).
        if TodoMarker.isMarked(line) { return .success(LineEdit.strikingThrough(line)) }
        if item.form == .plainBullet, item.kind == .todo || item.kind == .bug,
           let boxed = LineEdit.insertingCheckbox(line, checked: true) {
            return .success(boxed)
        }
        if item.kind == .idea || item.kind == .principle || item.form == .plainBullet {
            // Let Go: the idea stays, struck through.
            return .success(LineEdit.strikingThrough(line))
        }
        return .failure(.notApplicable("Nothing on this line marks it as a task."))
    }

    static func reopen(_ item: Item, _ line: MarkdownLine) -> Result<String, Refusal> {
        guard item.status == .done else { return .failure(.notApplicable("Already open.")) }
        if item.source == .taggedHeading, !item.childLines.isEmpty, !line.tags.contains(where: { $0.role == .todone }) {
            return .failure(.notApplicable("It's done because everything under it is. Reopen one of those."))
        }
        switch item.form {
        case .headerStandalone:
            // Only the marker Complete appends, at the heading's end: never
            // "resolved" inside its title ("Unresolved crash").
            guard let range = line.text.firstRange(of: /\s*✅?\s*(\*\*)?\bRESOLVED(\*\*)?\s*$/.ignoresCase()) else {
                return .failure(.notApplicable("Its heading doesn't say it's resolved."))
            }
            var text = line.text
            text.removeSubrange(range)
            return .success(text)
        default:
            break
        }

        var text = line.text
        var changed = false
        if line.listItem?.checkbox?.isDone == true, let open = LineEdit.settingCheckbox(line, to: " ") {
            text = open
            changed = true
        }
        if changed {
            // Re-read so tag ranges match the edited line.
            let reread = MarkdownLine(index: line.index, text: text, region: .body)
            text = renamingTodone(in: reread)
            if let unstruck = LineEdit.unstriking(MarkdownLine(index: line.index, text: text, region: .body)) {
                text = unstruck
            }
            return .success(text)
        }
        let renamed = renamingTodone(in: line)
        if renamed != line.text {
            if let unstruck = LineEdit.unstriking(MarkdownLine(index: line.index, text: renamed, region: .body)) {
                return .success(unstruck)
            }
            return .success(renamed)
        }
        if let unstruck = LineEdit.unstriking(line) { return .success(unstruck) }
        return .failure(.notApplicable("It's done because of the section it's in. Move it to reopen it."))
    }

    private static func renamingTodone(in line: MarkdownLine) -> String {
        var text = line.text
        for tag in line.tags.reversed() where tag.role == .todone {
            text = LineEdit.renaming(text, tag: tag, to: tag.name == "todones" ? "todos" : "todo")
        }
        return text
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

    static func setPriority(_ priority: Priority?, _ item: Item, _ line: MarkdownLine) -> Result<String, Refusal> {
        let existing = line.tags.filter { if case .priority = $0.role { true } else { false } }
        guard let priority else {
            guard !existing.isEmpty else {
                return .failure(.notApplicable(item.priority == nil
                    ? "It has no priority." : "Its priority comes from its heading."))
            }
            return .success(LineEdit.removing(line.text, tags: existing))
        }
        guard let first = existing.first else {
            return .success(LineEdit.appending(line.text, tag: priority.tag))
        }
        if existing.count == 1, first.name == priority.tag {
            return .failure(.notApplicable("Already #\(priority.tag)."))
        }
        // Replace the first in place, drop any others.
        let others = LineEdit.removing(line.text, tags: Array(existing.dropFirst()))
        return .success(LineEdit.renaming(others, tag: first, to: priority.tag))
    }

    static func snooze(_ item: Item, _ line: MarkdownLine, until day: SnoozeDay?, snoozedNow: Bool) -> Result<String, Refusal> {
        let name = day?.tag ?? "snooze"
        let existing = line.tags.filter { $0.role == .snooze }
        guard let first = existing.first else {
            // Under a heading or file that's snoozed now, the line has
            // nothing of its own to change.
            guard !snoozedNow else { return .failure(.notApplicable("Its heading is snoozed.")) }
            return .success(LineEdit.appending(line.text, tag: name))
        }
        // Bare for bare, any alias, or the same day already written so.
        if day == nil, existing.allSatisfy({ !$0.raw.contains("/") }) {
            return .failure(.notApplicable("Already snoozed."))
        }
        if let day, existing.count == 1, first.name == name {
            return .failure(.notApplicable("Already snoozed until \(day)."))
        }
        // Replace the first in place, drop any others; always written as
        // `#snooze`, whatever alias was there.
        let others = LineEdit.removing(line.text, tags: Array(existing.dropFirst()))
        return .success(LineEdit.replacing(others, utf16: first.range, with: "#" + name))
    }

    static func unsnooze(_ item: Item, _ line: MarkdownLine, snoozedNow: Bool) -> Result<String, Refusal> {
        let snoozes = line.tags.filter { $0.role == .snooze }
        guard !snoozes.isEmpty else {
            return .failure(.notApplicable(snoozedNow ? "Its heading is snoozed." : "It isn't snoozed."))
        }
        // A spent date is the record that it was snoozed: it stays.
        guard snoozedNow else { return .failure(.notApplicable("It isn't snoozed.")) }
        return .success(LineEdit.removing(line.text, tags: snoozes))
    }

    static func focus(_ item: Item, _ line: MarkdownLine) -> Result<String, Refusal> {
        guard !item.isFocus else { return .failure(.notApplicable("Already the focus.")) }
        return .success(LineEdit.appending(line.text, tag: "focus"))
    }

    static func unfocus(_ item: Item, _ line: MarkdownLine) -> Result<String, Refusal> {
        let focus = line.tags.filter { $0.role == .focus }
        guard !focus.isEmpty else {
            guard item.isFocus else { return .failure(.notApplicable("It isn't the focus.")) }
            // Named, so you can find the heading to change.
            return .failure(.notApplicable(item.section.map { "Its focus comes from its heading, \($0)." }
                ?? "Its focus comes from its heading."))
        }
        return .success(LineEdit.removing(line.text, tags: focus))
    }

    // MARK: - Tests

    static func setTest(_ state: TestState, _ item: Item, _ line: MarkdownLine) -> Result<String, Refusal> {
        guard let current = item.testState, let box = line.listItem?.checkbox else {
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
        let fails = line.tags.filter { $0.role == .fail }
        var text = state == .fail ? line.text : LineEdit.removing(line.text, tags: fails)
        let reread = MarkdownLine(index: line.index, text: text, region: .body)
        switch state {
        case .pass:
            text = LineEdit.settingCheckbox(reread, to: "x") ?? text
        case .notRun:
            text = LineEdit.settingCheckbox(reread, to: " ") ?? text
        case .fail:
            if box.isDone { text = LineEdit.settingCheckbox(reread, to: " ") ?? text }
            if fails.isEmpty { text = LineEdit.appending(text, tag: "fail") }
        }
        return .success(text)
    }

    static func makeTask(_ item: Item, _ line: MarkdownLine) -> Result<String, Refusal> {
        guard item.kind == .idea else { return .failure(.notApplicable("It isn't an idea.")) }
        let ideas = line.tags.filter { $0.role == .idea }
        guard !ideas.isEmpty else {
            // An idea under an #idea heading carries no tag; an explicit #todo wins.
            return .success(LineEdit.appending(line.text, tag: "todo"))
        }
        var text = line.text
        for tag in ideas.reversed() {
            text = LineEdit.renaming(text, tag: tag, to: tag.name == "ideas" ? "todos" : "todo")
        }
        return .success(text)
    }
}
