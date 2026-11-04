import Foundation

/// Answers on their way to the session that asked (`docs/design/claude.md`,
/// question 90): one JSON file each, kept app-side and never in a folder. The
/// app writes it when the user picks Send to Session; `sc answers` in Space
/// Command for Claude Code prints it to that session and deletes it, so a file
/// still there is one not read yet.
public struct AnswerDrop: Codable, Equatable, Sendable {
    public var at: Date
    /// The session's git folder, absolute.
    public var folder: String
    /// The session that asked, by the sender on its ␣⌘ line; nil for whichever
    /// session in the folder reads first.
    public var session: String?
    /// The ␣⌘ line of the copy it answers.
    public var caption: String?
    /// "N. answer" lines.
    public var answers: String

    public init(at: Date, folder: String, session: String?, caption: String?, answers: String) {
        self.at = at
        self.folder = folder
        self.session = session
        self.caption = caption
        self.answers = answers
    }

    /// The answers for a copy: its ␣⌘ line's path says where the session is,
    /// or failing that the folder it's filed under. Nil when neither does, or
    /// there's no answer to send.
    public static func make(caption: String?, answers: String, filedFolder: String?, home: String, at: Date) -> AnswerDrop? {
        let marker = caption.flatMap(CopyMarker.parse)
        let path = marker?.scope.flatMap { CopyMarker.isPath($0) ? CopyMarker.expand($0, home: home) : nil }
        guard !answers.isEmpty, let folder = path ?? filedFolder else { return nil }
        return AnswerDrop(at: at, folder: folder, session: marker?.sender, caption: caption, answers: answers)
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }
}
