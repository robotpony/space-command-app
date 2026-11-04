import Foundation

/// The current focus, as a small JSON file the app writes beside its index
/// for other tools to watch, such as VS Code's status bar (question 92,
/// `docs/design/claude.md`). Replaced whole when the focus changes. With no
/// focus, `focus` is left out.
public struct FocusFile: Codable, Equatable, Sendable {
    public struct Focus: Codable, Equatable, Sendable {
        /// What the focus card calls it, without its tags.
        public var title: String
        /// The project's name as it shows, and its folder, absolute.
        public var project: String?
        public var folder: String?
        /// Where to go: the line itself, or a file or project's next open line.
        public var file: String?
        /// One-based.
        public var line: Int?

        public init(title: String, project: String? = nil, folder: String? = nil, file: String? = nil, line: Int? = nil) {
            self.title = title
            self.project = project
            self.folder = folder
            self.file = file
            self.line = line
        }
    }

    /// When the focus last changed.
    public var at: Date
    public var focus: Focus?

    public init(at: Date, focus: Focus?) {
        self.at = at
        self.focus = focus
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    public static func decoded(_ data: Data) -> FocusFile? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(FocusFile.self, from: data)
    }
}
