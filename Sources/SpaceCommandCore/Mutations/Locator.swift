/// One of several lines an anchor could mean, for the picker.
public struct Candidate: Equatable, Sendable {
    /// Zero-based.
    public var line: Int
    public var section: String?

    public var lineNumber: Int { line + 1 }
}

public enum LocateResult: Equatable, Sendable {
    case found(Item)
    case ambiguous([Candidate])
    case missing
}

/// Finds an anchored item in a fresh parse of its file. Line numbers are
/// never trusted; content is. In order:
///
/// 1. The same text under the same heading (lines added elsewhere are fine).
/// 2. The same text anywhere, if unique (the item moved to another section).
/// 3. The same neighbours, if unique (the item was reworded in place).
///
/// When step 1 or 2 finds several, the neighbour hash breaks the tie. Still
/// tied is ambiguous: the app refuses and offers a picker. Nothing is missing.
public enum Locator {
    public static func locate(_ anchor: Anchor, in items: [Item]) -> LocateResult {
        let sameText = items.filter { $0.anchor.text == anchor.text }

        let underHeading = sameText.filter { $0.anchor.heading == anchor.heading }
        if let result = pick(underHeading, anchor) { return result }

        if let result = pick(sameText, anchor) { return result }

        let sameNeighbours = items.filter { $0.anchor.neighbours == anchor.neighbours }
        if sameNeighbours.count == 1 { return .found(sameNeighbours[0]) }
        return .missing
    }

    private static func pick(_ matches: [Item], _ anchor: Anchor) -> LocateResult? {
        switch matches.count {
        case 0:
            return nil
        case 1:
            return .found(matches[0])
        default:
            let tieBroken = matches.filter { $0.anchor.neighbours == anchor.neighbours }
            if tieBroken.count == 1 { return .found(tieBroken[0]) }
            let tied = tieBroken.isEmpty ? matches : tieBroken
            return .ambiguous(tied.map { Candidate(line: $0.line, section: $0.section) })
        }
    }
}
