import Foundation

/// The three ways a triage item goes (docs/design/clipboard.md, Triage
/// lists, decided 2026-10-29): into the plan as a new phase, under Future,
/// or away.
public enum TriageChoice: String, CaseIterable, Sendable, Codable {
    case plan, later, drop

    /// The chip's name.
    public var title: String {
        switch self {
        case .plan: "Plan"
        case .later: "Later"
        case .drop: "Drop"
        }
    }

    /// "plan", "later" or "drop" as a session writes it, ignoring case.
    public init?(word: String) {
        switch word.trimmingCharacters(in: .whitespaces).lowercased() {
        case "plan": self = .plan
        case "later": self = .later
        case "drop": self = .drop
        default: return nil
        }
    }
}

/// A session's `␣⌘ Triage` copy, for the Clipboard tab's triage card
/// (docs/design/clipboard.md, Triage lists): the marker, a `# Title` line
/// naming the list, then one numbered item a line, its reason in brackets
/// and, optionally, `; recommended: plan|later|drop`. Read, never changed.
///
///     ␣⌘ Triage · commander · 2026-10-29 · in space-command
///     # Beta requests
///     1. Settings search finds a pane's notes (three people missed Squash; recommended: plan)
public struct TriageList: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        /// Its own number, which Copy Summary goes back under.
        public var number: Int
        public var text: String
        /// The words in its closing brackets, without the recommendation.
        public var reason: String?
        /// Outlined in Sage, never picked to start with.
        public var recommended: TriageChoice?
    }

    public static let kind = "Triage"

    public var marker: CopyMarker
    /// The marker line as written.
    public var caption: String
    /// The `# Title` line's text, which names the phase Plan starts.
    public var title: String?
    public var items: [Item]

    /// The list in `text`, or nil when its first line isn't a `␣⌘ Triage`
    /// marker or no numbered item follows.
    public static func parse(_ text: String) -> TriageList? {
        guard let marker = CopyMarker.parse(text), marker.kind == kind else { return nil }
        var lines = QuestionList.dedented(text.components(separatedBy: .newlines))
        guard let first = lines.firstIndex(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) else { return nil }
        let caption = lines[first].trimmingCharacters(in: .whitespaces)
        lines.removeSubrange(...first)
        var list = TriageList(marker: marker, caption: caption, title: nil, items: [])
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            let indented = line.hasPrefix(" ") || line.hasPrefix("\t")
            if !indented, let (number, rest) = QuestionList.numbered(trimmed) {
                list.items.append(item(number, rest))
            } else if list.items.isEmpty, list.title == nil, trimmed.hasPrefix("# ") {
                list.title = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces).nilIfEmpty
            } else if let last = list.items.indices.last, indented {
                // A soft wrap carries the item on.
                let joined = list.items[last]
                list.items[last] = item(joined.number, written(joined) + " " + trimmed)
            }
        }
        return list.items.isEmpty ? nil : list
    }

    /// An item read back as it was written, to join a wrapped line to.
    private static func written(_ item: Item) -> String {
        var parts = [item.reason, item.recommended.map { "recommended: \($0.rawValue)" }].compactMap(\.self)
        parts = parts.filter { !$0.isEmpty }
        return parts.isEmpty ? item.text : "\(item.text) (\(parts.joined(separator: "; ")))"
    }

    /// "Text (reason; recommended: plan)": the text, the reason and the pick.
    static func item(_ number: Int, _ rest: String) -> Item {
        let rest = QuestionList.unbolded(rest)
        var item = Item(number: number, text: rest, reason: nil, recommended: nil)
        guard rest.hasSuffix(")"), let open = closingBracketStart(rest) else { return item }
        let inside = rest[rest.index(after: open)..<rest.index(before: rest.endIndex)]
        var reasons: [String] = []
        for part in inside.split(separator: ";") {
            let part = part.trimmingCharacters(in: .whitespaces)
            if let pick = part.wholeMatch(of: /(?i)recommended:?\s*(\w+)/), let choice = TriageChoice(word: String(pick.1)) {
                item.recommended = choice
            } else if !part.isEmpty {
                reasons.append(part)
            }
        }
        item.text = rest[..<open].trimmingCharacters(in: .whitespaces)
        item.reason = reasons.isEmpty ? nil : reasons.joined(separator: "; ")
        if item.text.isEmpty { item.text = rest }
        return item
    }

    /// Where the bracket closing `text` opens, matching nested ones.
    private static func closingBracketStart(_ text: String) -> String.Index? {
        var depth = 0
        var at = text.endIndex
        while at > text.startIndex {
            at = text.index(before: at)
            if text[at] == ")" { depth += 1 }
            if text[at] == "(" {
                depth -= 1
                if depth == 0 { return at }
            }
        }
        return nil
    }

    /// Copy Summary: "N. Plan" lines in the items' own numbers, by index
    /// into `items`, skipping those undecided.
    public func summary(_ decided: [Int: TriageChoice]) -> String {
        items.indices.compactMap { index in
            decided[index].map { "\(items[index].number). \($0.title)" }
        }.joined(separator: "\n")
    }
}

/// Where a triage item went, kept on its line in the file it was sorted
/// from: "→ Phase 25" or "→ Future" after it, or the line struck through
/// (docs/design/clipboard.md, Triage lists, decided: question 28).
public enum TriageRecord: Equatable, Sendable {
    /// Into the plan: the phase's "Phase 25".
    case planned(String)
    case later
    case dropped

    public var choice: TriageChoice {
        switch self {
        case .planned: .plan
        case .later: .later
        case .dropped: .drop
        }
    }

    /// Said on a decided row, folded: "Phase 25", "Future" or "Drop".
    public var place: String {
        switch self {
        case .planned(let phase): phase
        case .later: "Future"
        case .dropped: "Drop"
        }
    }

    /// A triage line's words, as they go into the plan: without its list
    /// marker, its record or its strike-through.
    public static func itemText(_ line: String) -> String {
        ItemText.display(MarkdownLine(index: 0, text: writing(nil, on: line), region: .body))
    }

    /// The record a line carries, if any.
    public static func read(_ line: String) -> TriageRecord? {
        if let match = line.firstMatch(of: pattern) {
            return match.output.1 == "Future" ? .later : .planned(String(match.output.1))
        }
        let content = MarkdownLine(index: 0, text: line, region: .body).content
        return ItemText.isStruckThrough(content: content) ? .dropped : nil
    }

    /// " → Phase 25", " → Future", or an unnumbered plan's " → Beta
    /// requests" (question 47) at the end of a line: a capital, then no
    /// tag or arrow.
    nonisolated(unsafe) private static let pattern = /\s→\s(\p{Lu}[^→#]*?)\s*$/

    /// `line` with `record` in place of whatever it carried; nil clears it.
    public static func writing(_ record: TriageRecord?, on line: String) -> String {
        var text = line
        if let match = text.firstMatch(of: pattern) {
            text.removeSubrange(match.range)
        }
        let parsed = MarkdownLine(index: 0, text: text, region: .body)
        if ItemText.isStruckThrough(content: parsed.content), let unstruck = LineEdit.unstriking(parsed) {
            text = unstruck
        }
        switch record {
        case nil: return text
        case .dropped: return LineEdit.strikingThrough(MarkdownLine(index: 0, text: text, region: .body))
        case .planned(let phase): return LineEdit.appending(text, text: "→ " + phase)
        case .later: return LineEdit.appending(text, text: "→ Future")
        }
    }

    /// The record written on a wrapped item's lines: taken off its last
    /// line, a strike-through across all of them (`ItemLines`).
    static func writing(_ record: TriageRecord?, on written: ItemLines) -> ItemLines {
        var new = written
        guard written.lines.count > 1 else {
            new.set(0, writing(record, on: written.head.text))
            return new
        }
        let last = new.lines.count - 1
        var text = new.lines[last].text
        if let match = text.firstMatch(of: pattern) { text.removeSubrange(match.range) }
        new.set(last, text)
        if let unstruck = new.unstruck() { new = unstruck }
        switch record {
        case nil: break
        case .dropped: return new.struckThrough()
        case .planned(let phase): new.appending(text: "→ " + phase)
        case .later: new.appending(text: "→ Future")
        }
        return new
    }
}

/// A triage item written into a project's PLAN.md: Plan into the list's
/// own phase, made after the plan's last phase the first time, and Later
/// under `## Future`, made at the end when missing (docs/design/clipboard.md,
/// Triage lists, decided).
public enum TriagePlan {
    /// The text with `item` planned: under the phase named `joining` when
    /// there is one, else under "Phase N · title" when it's there, else
    /// under a new phase after the last, numbered one past the highest.
    /// A plan whose phases aren't numbered ("## Prototype") gets a plain
    /// "## title" after its last one, before Future (question 47).
    /// Returns the text and the phase's heading as written.
    public static func plan(_ item: String, title: String?, joining: String? = nil,
                            in text: String) -> (text: String, phase: String) {
        let line = "- [ ] " + item
        let document = MarkdownDocument(text)
        let headings = document.lines.filter { $0.isBody && $0.heading?.level == 2 }
        let title = title?.trimmingCharacters(in: .whitespaces).nilIfEmpty
        let isFuture = { (line: MarkdownLine) in line.heading.map { ItemText.label($0.text) == "Future" } ?? false }
        let phases = headings.filter { !isFuture($0) }
        // Unnumbered: it has phases, and none of them carries a number.
        let unnumbered = !phases.isEmpty && phases.allSatisfy { $0.heading.flatMap { phaseNumber($0.text) } == nil }
        let existing = headings.first { heading in
            guard let written = heading.heading?.text else { return false }
            if let joining { return written == joining }
            guard let title else { return false }
            return unnumbered ? ItemText.label(written) == title
                : ItemText.label(written).hasSuffix("· " + title) && phaseNumber(written) != nil
        }
        if let existing, let written = existing.heading?.text,
           let placed = NewTask.appending(line, to: text, at: .heading(line: existing.index, text: existing.text)) {
            return (placed, written)
        }
        let number = (headings.compactMap { $0.heading.flatMap { phaseNumber($0.text) } }.max() ?? 0) + 1
        let heading = unnumbered ? (title ?? "Sorted") : "Phase \(number)" + (title.map { " · " + $0 } ?? "")
        var lines = TextLines(text)
        let lastPhase = unnumbered ? phases.last { $0.index < (headings.first(where: isFuture)?.index ?? .max) }
            : headings.last { $0.heading.flatMap { phaseNumber($0.text) } != nil }
        let future = headings.first(where: isFuture)
        // After the last phase's section; else before Future; else at the end.
        let at: Int
        if let lastPhase {
            at = document.lines[(lastPhase.index + 1)...].first { $0.isBody && ($0.heading?.level ?? 7) <= 2 }?.index ?? document.count
        } else if let future {
            at = future.index
        } else {
            at = document.count
        }
        lines.replace(at..<at, with: block(["## " + heading, "", line], at: at, in: document))
        return (lines.text, heading)
    }

    /// The text with `item` under `## Future`, made at the end when missing.
    public static func later(_ item: String, in text: String) -> String {
        let line = "- [ ] " + item
        let document = MarkdownDocument(text)
        if let future = document.lines.first(where: { $0.isBody && $0.heading?.level == 2 && ItemText.label($0.heading!.text) == "Future" }),
           let placed = NewTask.appending(line, to: text, at: .heading(line: future.index, text: future.text)) {
            return placed
        }
        var lines = TextLines(text)
        let at = document.count
        lines.replace(at..<at, with: block(["## Future", "", line], at: at, in: document))
        return lines.text
    }

    /// The text without `item`'s line, open or ticked, last found first;
    /// a phase left with nothing in it goes too, when it's `phase` (its
    /// heading, or its "Phase 25" record). Nil
    /// when the line isn't there.
    public static func removing(_ item: String, phase: String? = nil, in text: String) -> String? {
        let document = MarkdownDocument(text)
        guard let found = document.lines.last(where: { line in
            line.isBody && line.listItem?.checkbox != nil && ItemText.display(line) == ItemText.display(
                MarkdownLine(index: 0, text: "- [ ] " + item, region: .body))
        }) else { return nil }
        var lines = TextLines(text)
        var range = found.index..<(found.index + 1)
        if let phase, let heading = document.lines[..<found.index].last(where: { $0.isBody && $0.heading != nil }),
           heading.heading?.level == 2, let written = heading.heading?.text, written == phase || record(written) == record(phase) {
            let end = document.lines[(heading.index + 1)...].first { $0.isBody && ($0.heading?.level ?? 7) <= 2 }?.index ?? document.count
            let others = document.lines[(heading.index + 1)..<end].filter { !$0.isBlank && $0.index != found.index }
            if others.isEmpty {
                // The heading and its lines, with one blank line kept between
                // what was either side: its own last, or the one before it at the end.
                let trailing = end > heading.index + 1 && document[end - 1].isBlank && end < document.count
                let start = !trailing && heading.index > 0 && document[heading.index - 1].isBlank ? heading.index - 1 : heading.index
                range = start..<end
            }
        }
        lines.replace(range, with: [])
        return lines.text
    }

    /// "Phase 25" from a phase heading's text, if it's numbered.
    public static func phaseNumber(_ heading: String) -> Int? {
        guard let match = ItemText.label(heading).prefixMatch(of: /Phase\s+(\d+)/) else { return nil }
        return Int(match.1)
    }

    /// "Phase 25", the record a planned line keeps, from its heading.
    public static func record(_ heading: String) -> String {
        phaseNumber(heading).map { "Phase \($0)" } ?? ItemText.label(heading)
    }

    /// A new section's lines, a blank line apart from what's around it.
    private static func block(_ section: [String], at index: Int, in document: MarkdownDocument) -> [String] {
        var contents = section
        if index > 0, !document[index - 1].isBlank { contents.insert("", at: 0) }
        if index < document.count, !document[index].isBlank { contents.append("") }
        return contents
    }
}
