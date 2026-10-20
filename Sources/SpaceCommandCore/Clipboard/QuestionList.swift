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
        var lines = text.components(separatedBy: .newlines)
        var caption: String?
        if let first = lines.firstIndex(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }),
           lines[first].trimmingCharacters(in: .whitespaces).hasPrefix(marker) {
            caption = lines[first].trimmingCharacters(in: .whitespaces)
            lines.removeSubrange(...first)
        }
        var list = QuestionList(caption: caption, questions: [], parts: [])
        // A line indented under a question carries it on; any other is a heading.
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            let indented = line.hasPrefix(" ") || line.hasPrefix("\t")
            if !indented, let (number, rest) = numbered(trimmed) {
                list.parts.append(.question(list.questions.count))
                list.questions.append(Question(number: number, text: rest, choices: [], recommended: nil))
            } else if indented, case .question = list.parts.last {
                list.questions[list.questions.count - 1].text += "\n" + trimmed
            } else {
                list.parts.append(.heading(trimmed))
            }
        }
        let asked = list.questions.filter { $0.text.split(separator: "\n").first?.hasSuffix("?") == true }.count
        guard !list.questions.isEmpty, caption != nil || asked >= 2 else { return nil }
        for index in list.questions.indices {
            (list.questions[index].choices, list.questions[index].recommended) = shape(list.questions[index].text)
        }
        return list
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

    /// The quick answers a question's wording offers, and the recommended one.
    static func shape(_ text: String) -> ([String], String?) {
        let lower = text.lowercased()
        if lower.contains("yes/no") || lower.contains("yes or no") {
            let recommended = firstMatch(#"recommend\w*\W{0,3}(yes|no)\b"#, in: lower)
                ?? firstMatch(#"\b(yes|no)\W{0,3}\(?recommended"#, in: lower)
            return (["Yes", "No"], recommended.map { $0 == "yes" ? "Yes" : "No" })
        }
        // (A) … (B), A: … B: …, or "A or B".
        var letters: [(letter: String, at: Int)] = matches(#"\(([A-D])(?:,[^)]*)?\)"#, in: text)
        if letters.count < 2 { letters = matches(#"(?:^|[\s(])([A-D]):"#, in: text) }
        if letters.count < 2 {
            letters = matches(#"\b([A-D])\s+or\s+\(?([A-D])\b"#, in: text, groups: 2)
        }
        let unique = letters.reduce(into: [String]()) { if !$0.contains($1.letter) { $0.append($1.letter) } }
        guard unique.count >= 2, unique.first == "A" else { return ([], nil) }
        let options = ["A", "B", "C", "D"].prefix { unique.contains($0) }
        // "(B, recommended)", or the option named nearest "(recommended)".
        var recommended = firstMatch(#"\(([A-D]),\s*recommended\)"#, in: text)
        if recommended == nil, let range = text.range(of: "recommended", options: .caseInsensitive) {
            let at = text.distance(from: text.startIndex, to: range.lowerBound)
            recommended = letters.min { abs($0.at - at) < abs($1.at - at) }?.letter
        }
        return (Array(options), recommended.flatMap { options.contains($0) ? $0 : nil })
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

    /// Copy Answers: "N. answer" lines in the questions' own numbers, by
    /// index into `questions`, skipping those unanswered.
    public func answers(_ given: [Int: Answer]) -> String {
        questions.indices.compactMap { index in
            guard let answer = given[index], !answer.isEmpty else { return nil }
            return "\(questions[index].number). \(answer.text)"
        }.joined(separator: "\n")
    }
}
