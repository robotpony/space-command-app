import Foundation

/// A copy's numbered questions, for the Clipboard tab's Q&A card
/// (docs/design/clipboard.md, Q&A, answering a session's questions). A copy
/// counts when its first line starts with "␣⌘ Questions", the handoff marker,
/// or when it has two or more "N. … ?" lines. It's read, never changed.
public struct QuestionList: Equatable, Sendable {
    public struct Question: Equatable, Sendable {
        /// Its own number, which an answer goes back under.
        public var number: Int
        public var text: String
        /// The quick answers its shape offers: Yes · No, or A · B (C, D when named).
        public var choices: [String]
        /// The choice marked "(recommended)": outlined in Sage, and picked to start with.
        public var recommended: String?
    }

    public enum Part: Equatable, Sendable {
        /// An unnumbered line between questions: a quiet heading.
        case heading(String)
        /// A question, by its index in `questions`.
        case question(Int)
    }

    public static let marker = "␣⌘ Questions"

    /// The marker line, shown as the card's caption.
    public var caption: String?
    public var questions: [Question]
    public var parts: [Part]
    /// Q&A starts on for a copy with the marker.
    public var isMarked: Bool { caption != nil }

    /// The questions in `text`, or nil when it doesn't hold any as above.
    public static func parse(_ text: String) -> QuestionList? {
        // A terminal's copy indents every line; the indent they all share goes.
        let raw = text.components(separatedBy: .newlines)
        var lines = dedented(raw)
        // Each line's indent as copied, before the shared one goes, since a
        // flush first line keeps the rest's: "deeper" is judged on these.
        var indents = raw.map(indent)
        var caption: String?
        if let first = lines.firstIndex(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }),
           lines[first].trimmingCharacters(in: .whitespaces).hasPrefix(marker) {
            caption = lines[first].trimmingCharacters(in: .whitespaces)
            lines.removeSubrange(...first)
            indents.removeSubrange(...first)
        }
        var list = QuestionList(caption: caption, questions: [], parts: [])
        // A line under a question carries it on, a soft wrap joined with a
        // space: one indented deeper, or one straight after it that the line
        // above broke off mid-sentence, since a terminal wraps flush with the
        // number. After a blank line, or after "…?" when it reads as a
        // heading ("Still open:"), it's a heading. A line of prose indented
        // deeper than the one above, which reads as its wrap, carries that
        // one on too, as Unwrap would join it (T176).
        var above: String?
        var aboveIndent = 0
        for (line, depth) in zip(lines, indents) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else {
                above = nil
                continue
            }
            defer { above = trimmed; aboveIndent = depth }
            let indented = line.hasPrefix(" ") || line.hasPrefix("\t")
            if !indented, let (number, rest) = numbered(trimmed) {
                list.parts.append(.question(list.questions.count))
                list.questions.append(Question(number: number, text: unbolded(rest), choices: [], recommended: nil))
            } else if case .question = list.parts.last, indented || above.map({ isWrapped(trimmed, after: $0) }) == true {
                list.questions[list.questions.count - 1].text += " " + trimmed
            } else if case .heading(let text)? = list.parts.last, let above, depth > aboveIndent,
                      isWrapped(trimmed, after: above) {
                list.parts[list.parts.count - 1] = .heading(heading(text + " " + trimmed))
            } else {
                list.parts.append(.heading(heading(trimmed)))
            }
        }
        // A question may carry on past its "?" ("I recommend A.").
        let asked = list.questions.filter { $0.text.contains("?") }.count
        guard !list.questions.isEmpty, caption != nil || asked >= 2 else { return nil }
        for index in list.questions.indices {
            (list.questions[index].choices, list.questions[index].recommended) = shape(list.questions[index].text)
        }
        return list
    }

    /// Whether `line` reads as the rest of `above`, wrapped by a terminal:
    /// `above` stops mid-sentence, or `line` starts in lower case, or it
    /// doesn't read as a heading, so a wrap that falls just after a "?"
    /// keeps "I recommend A." or "(Yes or no.)" in the question.
    static func isWrapped(_ line: String, after above: String) -> Bool {
        guard !line.hasPrefix("#") else { return false }
        if line.first?.isLowercase == true { return true }
        let end = above.trimmingCharacters(in: CharacterSet(charactersIn: ")\"'”’*_`"))
        if !(end.last.map { ".?!:".contains($0) } ?? false) { return true }
        return !isHeadingShaped(line)
    }

    /// A label ("Still open:"), a bold line, or a few words with no
    /// sentence's end ("Next round").
    static func isHeadingShaped(_ line: String) -> Bool {
        if line.hasSuffix(":") || (line.hasPrefix("**") && line.hasSuffix("**")) { return true }
        let end = line.trimmingCharacters(in: CharacterSet(charactersIn: "\"'”’*_`"))
        return line.split(separator: " ").count <= 6 && !(end.last.map { ".?!)".contains($0) } ?? false)
    }

    /// Claude Code's gutter marks, which start a reply's first line at the
    /// margin where the rest are indented two columns.
    static let gutterMarks: [Character] = ["⏺", "●"]

    /// The lines without the indent every non-empty one shares. A leading
    /// gutter mark ("⏺ ") counts as two columns of indent, so a reply copied
    /// from the terminal loses its indent like the rest. A selection can start
    /// mid-line, leaving the first line flush, so when only it is, the rest's
    /// shared indent goes.
    /// A line's leading spaces and tabs, a gutter mark counting as two.
    static func indent(_ line: String) -> Int {
        if let first = line.first, gutterMarks.contains(first), line.dropFirst().first == " " { return 2 }
        return line.prefix { $0 == " " || $0 == "\t" }.count
    }

    static func dedented(_ lines: [String]) -> [String] {
        let lines = lines.map { line in
            guard let first = line.first, gutterMarks.contains(first), line.dropFirst().first == " " else { return line }
            return "  " + line.dropFirst(2)
        }
        var indents = lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { $0.prefix { $0 == " " || $0 == "\t" }.count }
        if indents.count > 1, indents[0] == 0 { indents.removeFirst() }
        guard let shared = indents.min(), shared > 0 else { return lines }
        return lines.map { line in
            guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { return "" }
            return String(line.dropFirst(min(shared, line.prefix { $0 == " " || $0 == "\t" }.count)))
        }
    }

    /// A lead label's bold markers go: "**Hosting:** this repo" reads "Hosting: this repo".
    static func unbolded(_ text: String) -> String {
        guard text.hasPrefix("**"), let close = text.dropFirst(2).range(of: "**") else { return text }
        return String(text[text.index(text.startIndex, offsetBy: 2)..<close.lowerBound]) + text[close.upperBound...]
    }

    /// A Markdown heading's text, without its #s.
    public static func heading(_ line: String) -> String {
        let hashes = line.prefix { $0 == "#" }
        guard !hashes.isEmpty, line.dropFirst(hashes.count).first == " " else { return unbolded(line) }
        return line.dropFirst(hashes.count).trimmingCharacters(in: .whitespaces)
    }

    /// "12. Text", "12) Text": its number and the rest.
    static func numbered(_ line: String) -> (Int, String)? {
        let digits = line.prefix { $0.isNumber }
        guard !digits.isEmpty, digits.count <= 4, let number = Int(digits) else { return nil }
        let after = line.dropFirst(digits.count)
        guard let mark = after.first, mark == "." || mark == ")" else { return nil }
        let rest = after.dropFirst()
        guard rest.first == " " else { return nil }
        return (number, rest.trimmingCharacters(in: .whitespaces))
    }

    /// The quick answers a question's wording offers, and the recommended
    /// one. Lettered options come first, so "(A), or only yes/no (B)" is
    /// A · B; then yes/no.
    static func shape(_ text: String) -> ([String], String?) {
        // (A) … (B), A: … B: …, A (what) … B (what), "as A, what, or B, what", or "A or B".
        var letters: [(letter: String, at: Int)] = matches(#"\(([A-D])(?:,[^)]*)?\)"#, in: text)
        if letters.count < 2 { letters = matches(#"(?:^|[\s(])([A-D]):"#, in: text) }
        if letters.count < 2 { letters = matches(#"\b([A-D])\s+\([^)]+\)"#, in: text) }
        if letters.count < 2 { letters = matches(#"(?:^|\s)([A-D]),\s"#, in: text) }
        if letters.count < 2 {
            letters = matches(#"\b([A-D])\s+or\s+\(?([A-D])\b"#, in: text, groups: 2)
        }
        let unique = letters.reduce(into: [String]()) { if !$0.contains($1.letter) { $0.append($1.letter) } }
        if unique.count >= 2, unique.first == "A" {
            let options = ["A", "B", "C", "D"].prefix { unique.contains($0) }
            // "(B, recommended)", "I recommend B" or "Recommended: B", or
            // the option named nearest "recommended". When the letters lead
            // their options, after the question ("…? (A) no, it only costs
            // steps (recommended) (B) yes"), it's the letter before it.
            var recommended = firstMatch(#"\(([A-D]),\s*recommended\)"#, in: text)
                ?? firstMatch(#"\b([A-D])\s+\([^)]*\brecommended\b[^)]*\)"#, in: text)
                ?? firstMatch(#"[Rr]ecommend(?:ed)?:?\s+\(?([A-D])\b"#, in: text)
            if recommended == nil, let range = text.range(of: "recommended", options: .caseInsensitive) {
                let at = text.distance(from: text.startIndex, to: range.lowerBound)
                let leading = letters.first.map { text.prefix($0.at).contains("?") } ?? false
                recommended = (leading ? letters.last { $0.at < at }?.letter : nil)
                    ?? letters.min { abs($0.at - at) < abs($1.at - at) }?.letter
            }
            return (Array(options), recommended.flatMap { options.contains($0) ? $0 : nil })
        }
        let lower = text.lowercased()
        // "I recommend yes", "Recommended: no", "yes (recommended)".
        let yesNoPick = (firstMatch(#"recommend\w*\W{0,3}(yes|no)\b"#, in: lower)
            ?? firstMatch(#"\b(yes|no)\W{0,3}\(?recommended"#, in: lower)).map { $0 == "yes" ? "Yes" : "No" }
        if lower.contains("yes/no") || lower.contains("yes or no") { return (["Yes", "No"], yesNoPick) }
        // The rest read the last sentence asked.
        guard let asked = lastAsked(text) else { return ([], nil) }
        // "point to: technical leadership or engineering management?" names
        // its options. One that names them, however long, never gets Yes · No:
        // a wrong chip is worse than none.
        if asked.range(of: #"\sor\s"#, options: .regularExpression) != nil {
            return (named(asked) ?? [], nil)
        }
        // Its opener, past a lead "Label:" ("Copy fixes: Should I…").
        let unlabelled = asked.range(of: #"^[^:]{1,40}:\s"#, options: .regularExpression).map { String(asked[$0.upperBound...]) } ?? asked
        let opener = unlabelled.split(separator: " ").first.map { $0.lowercased() } ?? ""
        if impliedOpeners.contains(opener) { return (["Yes", "No"], yesNoPick) }
        return ([], nil)
    }

    /// Words that open a yes/no question: "Should I fix them during import?"
    static let impliedOpeners: Set<String> = ["is", "are", "should", "shall", "can", "could", "do", "does", "did",
                                               "will", "would", "has", "have"]

    /// The sentence the question's last "?" ends, without the "?".
    static func lastAsked(_ text: String) -> String? {
        guard let mark = text.range(of: "?", options: .backwards) else { return nil }
        var sentence = String(text[..<mark.lowerBound])
        for stop in [". ", "? ", "! "] {
            if let range = sentence.range(of: stop, options: .backwards) { sentence = String(sentence[range.upperBound...]) }
        }
        return sentence.trimmingCharacters(in: .whitespaces)
    }

    /// The options a short "X or Y" ending names, in their own words: after
    /// the last colon, or else the last comma, or else, when the last option
    /// is a word or two, as many words before "or" ("tabs or spaces"). Nil
    /// unless there are two to four, each five words or fewer.
    static func named(_ asked: String) -> [String]? {
        // Commas and "or" inside parentheses never split options.
        guard !asked.contains("(") else { return namedOutsideParentheses(asked) }
        var region = asked
        if let colon = region.range(of: ":", options: .backwards) {
            region = String(region[colon.upperBound...])
        } else if let comma = region.range(of: #",(?!\s*or\s)"#, options: [.regularExpression, .backwards]) {
            region = String(region[comma.upperBound...])
        }
        var parts = region.components(separatedBy: " or ").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " ,")) }
        guard parts.count >= 2 else { return nil }
        // "X, Y or Z": the first holds the earlier ones.
        let earlier = parts.removeFirst().components(separatedBy: ", ")
        var first = earlier
        if region == asked, earlier.count == 1 {
            // No colon or comma: the first option is as long as the last.
            let words = earlier[0].split(separator: " ")
            let length = max(parts.last?.split(separator: " ").count ?? 1, 1)
            guard length <= 2 else { return nil }
            first = [words.suffix(length).joined(separator: " ")]
        }
        let options = (first + parts).map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " ,.")) }
        guard (2...4).contains(options.count),
              options.allSatisfy({ !$0.isEmpty && $0.split(separator: " ").count <= 5 }) else { return nil }
        return options.map { $0.prefix(1).uppercased() + $0.dropFirst() }
    }

    private static func firstMatch(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }

    private static func matches(_ pattern: String, in text: String, groups: Int = 1) -> [(letter: String, at: Int)] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).flatMap { match in
            (1...groups).compactMap { group -> (String, Int)? in
                guard let range = Range(match.range(at: group), in: text) else { return nil }
                return (String(text[range]), text.distance(from: text.startIndex, to: range.lowerBound))
            }
        }
    }

    /// `named`, for wording with parentheses: its options are split only at
    /// the top level, and each keeps its own parenthesis.
    static func namedOutsideParentheses(_ asked: String) -> [String]? {
        // The same text with every parenthesised run blanked, same length,
        // so its ranges line up with the original.
        var depth = 0
        let masked = String(asked.map { character -> Character in
            if character == "(" { depth += 1; return "_" }
            if character == ")" { depth = max(depth - 1, 0); return "_" }
            return depth > 0 ? "_" : character
        })
        guard let options = named(masked) else { return nil }
        // Back to the original words, by position in the masked text.
        var out: [String] = []
        var from = masked.startIndex
        for option in options {
            let lower = option.prefix(1).lowercased() + option.dropFirst()
            guard let range = masked.range(of: option, range: from..<masked.endIndex)
                    ?? masked.range(of: lower, range: from..<masked.endIndex) else { return nil }
            let start = asked.index(asked.startIndex, offsetBy: masked.distance(from: masked.startIndex, to: range.lowerBound))
            let end = asked.index(start, offsetBy: masked.distance(from: range.lowerBound, to: range.upperBound))
            out.append(String(asked[start..<end]))
            from = range.upperBound
        }
        // Five words or fewer each, counted in the original words.
        guard out.allSatisfy({ $0.split(separator: " ").count <= 5 }) else { return nil }
        return out.map { $0.prefix(1).uppercased() + $0.dropFirst() }
    }

    /// An answer: a quick choice, a note in words, or both.
    public struct Answer: Equatable, Sendable {
        public var choice: String?
        public var note: String

        public init(choice: String? = nil, note: String = "") {
            self.choice = choice
            self.note = note
        }

        public var isEmpty: Bool { choice == nil && note.trimmingCharacters(in: .whitespaces).isEmpty }

        /// "yes", "A", "B, but keep the hint", or the note alone.
        public var text: String {
            let note = note.trimmingCharacters(in: .whitespaces)
            guard let choice else { return note }
            let quick = choice == "Yes" || choice == "No" ? choice.lowercased() : choice
            return note.isEmpty ? quick : "\(quick), \(note)"
        }
    }

    /// The answers a list starts with: each recommended option picked, so
    /// leaving a recommendation alone answers with it (docs/design/clipboard.md,
    /// Q&A: a recommendation is the default answer).
    public var defaults: [Int: Answer] {
        Dictionary(uniqueKeysWithValues: questions.indices.compactMap { index in
            questions[index].recommended.map { (index, Answer(choice: $0)) }
        })
    }

    /// `original` without its first line when the card already shows it as
    /// its first heading, so a tile doesn't say it twice; nil otherwise.
    public func withoutLeadHeading(_ original: String) -> String? {
        guard caption == nil, case .heading(let first)? = parts.first else { return nil }
        var lines = original.components(separatedBy: .newlines)
        guard let at = lines.firstIndex(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }),
              Self.heading(Self.dedented([lines[at]])[0].trimmingCharacters(in: .whitespaces)) == first else { return nil }
        lines.removeSubrange(...at)
        while let line = lines.first, line.trimmingCharacters(in: .whitespaces).isEmpty { lines.removeFirst() }
        return lines.joined(separator: "\n")
    }

    /// Copy Answers: "N. answer" lines in the questions' own numbers, by
    /// index into `questions`, skipping those unanswered.
    public func answers(_ given: [Int: Answer]) -> String {
        questions.indices.compactMap { index in
            guard let answer = given[index], !answer.isEmpty else { return nil }
            return "\(questions[index].number). \(answer.text)"
        }.joined(separator: "\n")
    }
}
