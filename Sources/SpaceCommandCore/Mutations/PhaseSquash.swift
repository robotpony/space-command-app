/// Squash Phase: a finished plan phase's done lines folded into one ticked
/// line, "Done (squashed): <item>; <item>; …", where the first one was, as
/// `PLAN.md` is squashed by hand (docs/design/tasks.md, Auto-squash
/// finished phases). The heading and its prose stay; what was removed is
/// left to git. Pure: text in, text out, so the Writer runs it on the file
/// as it stands when it writes.
public enum PhaseSquash {
    /// What Squash would write, for the preview card.
    public struct Preview: Equatable, Sendable {
        /// The squashed line's text, without its `- [x] `.
        public var line: String
        /// How many done lines it replaces, a squashed one among them.
        public var replaces: Int
        /// Lines nested under them that go with them, beside an earlier
        /// squash nested there, whose list is kept.
        public var nested: Int = 0
    }

    /// Where the phase's full text can be read once it's squashed, for the
    /// line's note (Bruce, 2026-12-12: the pointer is always written).
    public enum FullText: Equatable, Sendable {
        /// Not in git: nothing to point to.
        case none
        /// Every done line, as it reads now, is in this commit's copy of the
        /// file, at `path` from the repo's top.
        case commit(String, path: String)
        /// Some of them aren't in any commit yet.
        case uncommitted
    }

    /// Whether the phase's done lines, words as they read now, are all in
    /// `committed` (the file at its repo's last commit, nil when it isn't
    /// there): a box ticked since doesn't matter, changed words do.
    public static func fullText(of name: String, near line: Int, in text: String,
                                commit: String, path: String, committed: String?) -> FullText {
        guard let committed else { return .uncommitted }
        let document = MarkdownDocument(text)
        guard let range = range(of: name, near: line, in: document) else { return .uncommitted }
        let held = Set(MarkdownDocument(committed).lines.map(ItemText.normalized))
        let all = doneBlocks(in: range, of: document).flatMap { $0 }.map { document[$0] }
            .filter { !$0.isBlank }.allSatisfy { held.contains(ItemText.normalized($0)) }
        return all ? .commit(commit, path: path) : .uncommitted
    }

    /// The preview for the phase named `name`, whose heading was at `line`;
    /// nil when it isn't there, has an open box, or has fewer than two done
    /// lines to fold.
    public static func preview(_ text: String, phase name: String, near line: Int,
                               fullText: FullText = .none) -> Preview? {
        let document = MarkdownDocument(text)
        guard let range = range(of: name, near: line, in: document) else { return nil }
        let blocks = doneBlocks(in: range, of: document)
        guard blocks.count > 1, !hasOpenItem(in: range, of: document) else { return nil }
        // A wrapped line's part is all of it.
        let joined = Wrapping.join(document).document
        var parts: [String] = []
        // Every earlier squash's note (its versions, its pointer to the full
        // list in git) carries over, so the line still says where the rest is.
        var notes: [String] = []
        var nested = 0
        for block in blocks {
            for at in block where !document[at].isBlank && !joined[at].isBlank {
                let line = joined[at]
                let isSquash = squashed(in: ItemText.display(line)) != nil
                guard at == block.lowerBound || isSquash else { nested += 1; continue }
                parts.append(part(line))
                if let note = note(of: line) { notes.append(note) }
            }
        }
        let lead = "Done (squashed" + noteText(notes, fullText) + "): "
        return Preview(line: lead + parts.filter { !$0.isEmpty }.joined(separator: "; "),
                       replaces: blocks.count, nested: nested)
    }

    /// The notes as one: their other remarks (a range of versions) each
    /// once, then one "in full with …" naming every commit, the new one
    /// last, or that the full text isn't committed yet.
    static func noteText(_ notes: [String], _ fullText: FullText) -> String {
        var remarks: [String] = []
        var refs: [String] = []
        for note in notes {
            for remark in note.split(separator: ";").map({ $0.trimmingWhitespace() }) where !remark.isEmpty {
                let found = remark.matches(of: /`git show [^`]+`/).map { String($0.output) }
                if remark.hasPrefix("in full with"), !found.isEmpty {
                    refs += found.filter { !refs.contains($0) }
                } else if remark != uncommitted, !remarks.contains(remark) {
                    remarks.append(remark)
                }
            }
        }
        switch fullText {
        case .none: break
        case .commit(let hash, let path):
            let ref = "`git show \(hash):\(path)`"
            if !refs.contains(ref) { refs.append(ref) }
        case .uncommitted: remarks.append(uncommitted)
        }
        if !refs.isEmpty {
            let list = refs.count == 1 ? refs[0] : refs.dropLast().joined(separator: ", ") + " and " + refs.last!
            remarks.append("in full with " + list)
        }
        return remarks.map { "; " + $0 }.joined()
    }

    static let uncommitted = "full text not committed yet"

    /// The text with the phase's done lines, and what's nested under them,
    /// replaced by `- [x] <squashed>` at the first one's place, its indent
    /// and marker kept. Refused when the phase is gone or not all done.
    public static func squash(_ text: String, phase name: String, near line: Int,
                              to squashed: String) -> Result<String, Refusal> {
        let written = squashed.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingWhitespace()
        guard !written.isEmpty else { return .failure(.notApplicable("The squashed line is empty.")) }
        var lines = TextLines(text)
        let document = MarkdownDocument(lines: lines.contents)
        guard let range = range(of: name, near: line, in: document) else {
            return .failure(.notApplicable("The phase \(name) isn't in the file any more."))
        }
        guard !hasOpenItem(in: range, of: document) else {
            return .failure(.notApplicable("\(name) has an open task again."))
        }
        let blocks = doneBlocks(in: range, of: document)
        guard let first = blocks.first, blocks.count > 1 else {
            return .failure(.notApplicable("\(name) has nothing left to squash."))
        }
        let head = document[first.lowerBound]
        // Its indent and marker, up to the box's "[".
        let marker = head.listItem?.checkboxOffset.flatMap { String(head.text.utf16.prefix($0 - 1)) } ?? "- "
        for block in blocks.dropFirst().reversed() {
            lines.replace(block, with: [])
            // One blank line where two now meet.
            let at = block.lowerBound
            if at > 0, at < lines.count, lines[at - 1].trimmingWhitespace().isEmpty, lines[at].trimmingWhitespace().isEmpty {
                lines.replace(at..<(at + 1), with: [])
            }
        }
        lines.replace(first, with: ["\(marker)[x] \(written)"])
        return .success(lines.text)
    }

    /// An earlier squash's note, as written after "squashed" inside its
    /// parentheses ("; 0.94.0–0.100.0; in full with `git show …`"), or nil
    /// for a plain done line or a squash without one.
    static func note(of line: MarkdownLine) -> String? {
        let content = ItemText.display(line)
        guard let found = squashed(in: content) else { return nil }
        let note = String(found.note)
        return note.trimmingWhitespace().isEmpty ? nil : note
    }

    /// "Done (squashed…)" in `content`: its note, up to the `)` that closes
    /// it (a `(…)` or code span inside the note doesn't), and where the
    /// line goes on after it.
    static func squashed(in content: String) -> (note: Substring, end: String.Index)? {
        guard let open = content.firstMatch(of: /(?i)\bdone \(squashed/) else { return nil }
        var depth = 0
        var inCode = false
        var at = open.range.upperBound
        while at < content.endIndex {
            let character = content[at]
            if character == "`" { inCode.toggle() }
            else if !inCode, character == "(" { depth += 1 }
            else if !inCode, character == ")" {
                if depth == 0 { return (content[open.range.upperBound..<at], content.index(after: at)) }
                depth -= 1
            }
            at = content.index(after: at)
        }
        return nil
    }

    /// One done line's part: an earlier squash's list as it stands, else its
    /// text without tags, cut at its first colon.
    static func part(_ line: MarkdownLine) -> String {
        let content = ItemText.display(line)
        if let squashed = squashed(in: content) {
            var rest = content[squashed.end...].drop { $0 == " " || $0 == "\t" }
            if rest.first == ":" { rest = rest.dropFirst() }
            let list = String(rest).trimmingWhitespace()
            return droppingStop(list.isEmpty ? content.trimmingWhitespace() : list)
        }
        return shortForm(ItemText.label(content))
    }

    /// One item's short form, the same for every item (Bruce, 2026-12-12):
    /// up to its first colon or semicolon outside code and brackets, then
    /// without trailing bracketed remarks ("(0.170.1, T249)", a doc link)
    /// or a full stop. A trailing Markdown link, `[text](url)`, isn't a
    /// remark: it stays whole, as a link earlier in the line does, and the
    /// row shows its text.
    static func shortForm(_ text: String) -> String {
        var cut = text.endIndex
        var depth = 0
        var inCode = false
        var at = text.startIndex
        while at < text.endIndex {
            let character = text[at]
            let next = text.index(after: at)
            if character == "`" { inCode.toggle() }
            else if !inCode, character == "(" || character == "[" { depth += 1 }
            else if !inCode, character == ")" || character == "]" { depth = max(0, depth - 1) }
            else if !inCode, depth == 0, character == ":" || character == ";",
                    next == text.endIndex || text[next].isWhitespace {
                cut = at
                break
            }
            at = next
        }
        var short = String(text[..<cut]).trimmingWhitespace()
        while true {
            short = droppingStop(short)
            guard short.hasSuffix(")"), let open = openingBracket(of: short), open != short.startIndex,
                  short[short.index(before: open)] != "]" else { break }
            short = String(short[..<open]).trimmingWhitespace()
        }
        return short
    }

    /// Where the `(` that the final `)` closes is, outside code.
    private static func openingBracket(of text: String) -> String.Index? {
        var depth = 0
        var inCode = false
        var at = text.endIndex
        while at > text.startIndex {
            at = text.index(before: at)
            switch text[at] {
            case "`": inCode.toggle()
            case ")" where !inCode: depth += 1
            case "(" where !inCode:
                depth -= 1
                if depth == 0 { return at }
            default: break
            }
        }
        return nil
    }

    static func droppingStop(_ text: String) -> String {
        var text = text.trimmingWhitespace()
        if text.hasSuffix("."), !text.hasSuffix("..") { text.removeLast() }
        return text.trimmingWhitespace()
    }

    /// The lines under the phase's heading, up to the next heading that
    /// ends it, as `PlanParser` reads phases: a `##` ends at the next `##`
    /// or `#`; a top-level `###`, at the next heading at its level or above.
    static func range(of name: String, near hint: Int, in document: MarkdownDocument) -> Range<Int>? {
        let headings = document.lines.filter { $0.isBody && $0.heading.map { $0.level == 2 || $0.level == 3 } == true }
        let named = headings.filter { line in
            guard let heading = line.heading, ItemText.label(heading.text) == name else { return false }
            // A `###` is a phase only outside a `##`.
            return heading.level == 2 || !document.lines[..<line.index].contains { $0.isBody && $0.heading?.level == 2 }
        }
        guard let start = named.min(by: { abs($0.index - hint) < abs($1.index - hint) }), let level = start.heading?.level
        else { return nil }
        let end = document.lines.dropFirst(start.index + 1).first { line in
            line.isBody && line.heading.map { $0.level <= level } == true
        }?.index ?? document.lines.count
        return (start.index + 1)..<end
    }

    /// Each done task line not nested under another (a box, or a line
    /// tagged as a task, read wrapped as `PlanParser` reads it), with the
    /// lines nested or continued under it; trailing blank lines stay.
    static func doneBlocks(in range: Range<Int>, of document: MarkdownDocument) -> [Range<Int>] {
        let joined = Wrapping.join(document).document
        var blocks: [Range<Int>] = []
        var at = range.lowerBound
        while at < range.upperBound {
            let line = document[at]
            guard line.isBody, PlanParser.isDone(joined[at]) else { at += 1; continue }
            let headIndent = indent(of: line)
            var end = at + 1
            var last = at
            while end < range.upperBound {
                let next = document[end]
                if next.isBlank { end += 1; continue }
                guard indent(of: next) > headIndent else { break }
                last = end
                end += 1
            }
            blocks.append(at..<(last + 1))
            at = last + 1
        }
        return blocks
    }

    /// An open box, or any line not done that's an item of its own: a
    /// tagged task, idea, principle, bug, failed test or triage line, or a
    /// TODO line, nested under a done one or not. Squash would delete it.
    static func hasOpenItem(in range: Range<Int>, of document: MarkdownDocument) -> Bool {
        // Read wrapped, so a tag on a carrying line counts for its item.
        let joined = Wrapping.join(document).document
        return range.contains { at in
            // A TODO note carried on under a done item is still to do:
            // Squash would delete it (review 2026-12-08).
            if joined[at].isBlank, !document[at].isBlank, TodoMarker.isMarked(document[at]) { return true }
            let line = joined[at]
            guard line.isBody, !PlanParser.isDone(line), ItemText.hasContent(line) else { return false }
            if line.listItem?.checkbox != nil { return true }
            if ItemText.isStruckThrough(content: line.content) { return false }
            let open: [TagRole] = [.todo, .idea, .principle, .bug, .fail, .triage]
            if line.tags.contains(where: { $0.role == .todone }) { return false }
            return line.tags.contains { open.contains($0.role) } || TodoMarker.isMarked(line)
        }
    }

    static func indent(of line: MarkdownLine) -> Int {
        if let item = line.listItem { return item.indent }
        return line.text.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
    }
}
