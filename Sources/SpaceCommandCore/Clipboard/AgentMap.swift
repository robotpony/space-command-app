import Foundation

/// A `␣⌘ Agents` copy: every running Claude Code session, grouped by place,
/// as `/agent-map` writes it (docs/design/clipboard.md, Agent map copies).
/// The Clipboard tab draws it as a grouped list. It's read, never changed.
///
///     ␣⌘ Agents · space-command commander · 2026-10-26
///
///     space-command (~/projects/utilities/warped-space-command)
///     - space-command commander: product manager. Docs, plan and bugs.
///       → space-command agent: build work
///     - space-command agent: coder.
public struct AgentMap: Equatable, Sendable {
    public struct Handoff: Equatable, Sendable {
        public var to: String
        public var what: String
    }

    public struct Session: Equatable, Sendable {
        /// Its full name, as ListAgents shows it.
        public var name: String
        public var role: String
        /// What it works on, when that's written down.
        public var lane: String?
        public var handoffs: [Handoff]
    }

    public struct Place: Equatable, Sendable {
        public var name: String
        /// As written, `~` for the home folder; nil for `elsewhere`.
        public var path: String?
        public var sessions: [Session]

        /// A session's name without the place's own at its start, as the
        /// list shows it: "space-command agent" reads "agent" under space-command.
        public func shortName(_ session: String) -> String {
            let prefix = name + " "
            guard session.count > prefix.count, session.lowercased().hasPrefix(prefix.lowercased()) else { return session }
            return String(session.dropFirst(prefix.count))
        }
    }

    public var marker: CopyMarker
    public var places: [Place]

    public var sessionCount: Int { places.reduce(0) { $0 + $1.sessions.count } }

    /// The folded tile's line: "15 sessions in 9 places".
    public var summary: String {
        let sessions = sessionCount == 1 ? "1 session" : "\(sessionCount) sessions"
        let places = places.count == 1 ? "1 place" : "\(places.count) places"
        return "\(sessions) in \(places)"
    }

    /// The map in `text`, or nil unless its first line is a `␣⌘ Agents` marker
    /// and it lists at least one session.
    public static func parse(_ text: String) -> AgentMap? {
        guard let marker = CopyMarker.parse(text), marker.kind == CopyMarker.agents else { return nil }
        var places: [Place] = []
        var lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        // The marker line.
        if let first = lines.firstIndex(where: { !$0.isEmpty }) { lines.removeSubrange(...first) }
        for line in lines where !line.isEmpty {
            if let rest = handoff(line) {
                guard !places.isEmpty, !places[places.count - 1].sessions.isEmpty else { continue }
                let (to, what) = split(rest)
                places[places.count - 1].sessions[places[places.count - 1].sessions.count - 1].handoffs
                    .append(Handoff(to: to, what: what))
            } else if let rest = bullet(line) {
                if places.isEmpty { places.append(Place(name: "elsewhere", path: nil, sessions: [])) }
                let (name, about) = split(rest)
                let (role, lane) = roleAndLane(about)
                places[places.count - 1].sessions.append(Session(name: name, role: role, lane: lane, handoffs: []))
            } else {
                places.append(place(line))
            }
        }
        places.removeAll { $0.sessions.isEmpty }
        guard !places.isEmpty else { return nil }
        return AgentMap(marker: marker, places: places)
    }

    /// "→ name: what" (or "->"): what follows the arrow.
    static func handoff(_ line: String) -> String? {
        for arrow in ["→", "->"] where line.hasPrefix(arrow) {
            return line.dropFirst(arrow.count).trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    /// "- name: role." (or "*", "•"): what follows the bullet.
    static func bullet(_ line: String) -> String? {
        guard let mark = line.first, "-*•".contains(mark), line.dropFirst().first == " " else { return nil }
        return line.dropFirst(2).trimmingCharacters(in: .whitespaces)
    }

    /// "name: the rest", split at the first ": "; all name when there's none.
    static func split(_ text: String) -> (String, String) {
        guard let colon = text.range(of: ": ") else { return (text.trimmingCharacters(in: CharacterSet(charactersIn: " :")), "") }
        return (String(text[..<colon.lowerBound]), text[colon.upperBound...].trimmingCharacters(in: .whitespaces))
    }

    /// "product manager. Docs, plan and bugs." as its role and its lane,
    /// each without its closing full stop.
    static func roleAndLane(_ about: String) -> (String, String?) {
        func trimmed(_ text: Substring) -> String {
            var text = text.trimmingCharacters(in: .whitespaces)
            if text.hasSuffix(".") { text.removeLast() }
            return text
        }
        guard let stop = about.range(of: ". ") else { return (trimmed(about[...]), nil) }
        let lane = trimmed(about[stop.upperBound...])
        return (trimmed(about[..<stop.lowerBound]), lane.isEmpty ? nil : lane)
    }

    /// "space-command (~/projects/…/warped-space-command)": its name and path.
    static func place(_ line: String) -> Place {
        guard line.hasSuffix(")"), let open = line.range(of: " (", options: .backwards) else {
            return Place(name: line, path: nil, sessions: [])
        }
        let path = String(line[open.upperBound..<line.index(before: line.endIndex)])
        return Place(name: String(line[..<open.lowerBound]), path: path.isEmpty ? nil : path, sessions: [])
    }
}
