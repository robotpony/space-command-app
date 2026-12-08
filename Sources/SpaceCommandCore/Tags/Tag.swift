/// A `#tag` as written on a line.
public struct Tag: Hashable, Sendable, CustomStringConvertible {
    /// The tag as written, without the `#` (`Todos`, `p1`, `space-command`).
    public let raw: String
    /// UTF-16 range of the tag, `#` included, in the line it came from.
    public let range: Range<Int>

    public init(raw: String, range: Range<Int>) {
        self.raw = raw
        self.range = range
    }

    /// Lowercased, for comparison. Tags are case-insensitive.
    public var name: String { raw.lowercased() }

    public var description: String { "#\(raw)" }

    /// What the tag means to Space Command, if anything.
    public var role: TagRole { TagRole(name) }
}

/// The vocabulary. Every other tag is a project or category tag.
public enum TagRole: Equatable, Sendable {
    case todo          // #todo, #todos
    case todone        // #todone, #todones
    case idea          // #idea, #ideas, #ideation
    case principle     // #principle, #principles
    case bug           // #bug, #bugs (an item kind in task files)
    case focus         // #focus
    case priority(Priority)
    case snooze        // #snooze, read-alikes #snoozed and #future, each with or without a /date
    case fail          // #fail: a test that failed, in a test file (an open box)
    case triage        // #triage: lines to sort, Plan · Later · Drop
    case category

    public init(_ name: String) {
        switch name {
        case "todo", "todos": self = .todo
        case "todone", "todones": self = .todone
        case "idea", "ideas", "ideation": self = .idea
        case "principle", "principles": self = .principle
        case "bug", "bugs": self = .bug
        case "focus": self = .focus
        case "snooze", "snoozed", "future": self = .snooze
        case "fail": self = .fail
        case "triage": self = .triage
        // A dated snooze, `#snooze/2026-12-20`; a date that doesn't
        // parse still reads as a snooze (`Tag.snoozeDay` is nil).
        case let name where name.contains("/") && Self.snoozeNames.contains(String(name.prefix { $0 != "/" })):
            self = .snooze
        default:
            if let priority = Priority(tag: name) {
                self = .priority(priority)
            } else {
                self = .category
            }
        }
    }

    static let snoozeNames: Set<String> = ["snooze", "snoozed", "future"]

    /// Lifecycle tags carry state, not meaning; they're left out of anchors
    /// so changing an item's state doesn't change its identity.
    public var isLifecycle: Bool { self != .category }
}

/// `#p0` (most urgent) through `#p4`.
public enum Priority: Int, Comparable, CaseIterable, Sendable, Codable {
    case p0, p1, p2, p3, p4

    public init?(tag name: String) {
        guard name.count == 2, name.first == "p", let digit = name.last?.wholeNumberValue,
              let priority = Priority(rawValue: digit) else { return nil }
        self = priority
    }

    public var tag: String { "p\(rawValue)" }

    public static func < (lhs: Priority, rhs: Priority) -> Bool { lhs.rawValue < rhs.rawValue }
}
