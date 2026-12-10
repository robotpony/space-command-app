/// The escape hatch for files no shape fits: a regex matched against each
/// line, with named groups.
///
/// - `text` (required): the item's text.
/// - `done`: done when it captured anything but whitespace (`x`, `✓`, `DONE`).
///   A `done` group that captured a single space can be completed in place.
/// - `priority`: `p1` or `1` (`#p1` also works).
///
/// Lines inside fenced code and front-matter are skipped, as everywhere.
public struct LinePattern: Sendable {
    public let source: String

    public enum Problem: Error, Equatable, Sendable {
        case invalid(String)
        case missingTextGroup
    }

    public init(_ source: String) throws(Problem) {
        let regex: Regex<AnyRegexOutput>
        do {
            regex = try Regex(source)
        } catch {
            throw .invalid(String(describing: error))
        }
        guard regex.contains(captureNamed: "text") else { throw .missingTextGroup }
        self.source = source
        self.regex = regex
    }

    /// Compiled once, in init (CR-30). Only read, so safe to share.
    nonisolated(unsafe) let regex: Regex<AnyRegexOutput>

    struct Match {
        var text: String
        /// UTF-16 range of the `done` capture, and what it captured.
        var done: (range: Range<Int>, value: String)?
        var priority: Priority?

        var isDone: Bool { done.map { !$0.value.allSatisfy(\.isWhitespace) } ?? false }
    }

    func match(_ line: String, using regex: Regex<AnyRegexOutput>) -> Match? {
        guard let match = try? regex.wholeMatch(in: line) ?? regex.firstMatch(in: line),
              let text = match.output["text"]?.substring else { return nil }
        var result = Match(text: String(text))
        if let done = match.output["done"], let range = done.range, let value = done.substring {
            let lower = line.utf16.distance(from: line.startIndex, to: range.lowerBound)
            let upper = line.utf16.distance(from: line.startIndex, to: range.upperBound)
            result.done = (lower..<upper, String(value))
        }
        if let priority = match.output["priority"]?.substring {
            var name = priority.lowercased()
            if name.hasPrefix("#") { name.removeFirst() }
            if !name.hasPrefix("p") { name = "p" + name }
            result.priority = Priority(tag: name)
        }
        return result
    }
}

public enum PatternParser {
    public static func parse(_ document: MarkdownDocument, path: String, pattern: LinePattern,
                             kind defaultKind: ItemKind) -> [Item] {
        let regex = pattern.regex
        var items: [Item] = []
        var section: String?
        for line in document.lines where line.isBody {
            if let heading = line.heading {
                section = ItemText.label(heading.text).nilIfEmpty
            }
            guard let match = pattern.match(line.text, using: regex),
                  !match.text.allSatisfy(\.isWhitespace) else { continue }
            var item = TaggedLinesParser.makeItem(
                line, document: document, path: path,
                kind: CheckboxListParser.explicitKind(line.tags.map(\.role)) ?? defaultKind,
                status: match.isDone || line.tags.contains { $0.role == .todone } ? .done : .open,
                source: .taskFile(.pattern), section: section)
            item.form = .pattern
            item.patternText = match.text
            if let priority = match.priority, item.priority == nil {
                // A pattern's priority group stands in for a tag.
                item.inheritedTags.append(Tag(raw: priority.tag, range: 0..<0))
            }
            items.append(item)
        }
        return items
    }
}
