import Foundation
import SpaceCommandCore

/// How each ␣⌘ Questions copy ends up, one JSON line per event, kept
/// app-side beside the index and never sent anywhere: for a session
/// researching how questions get answered (docs/design/mcp/research.md › Gaps the
/// transcripts can't answer). It holds counts and where, never a question's
/// or an answer's text.
///
/// Events, each with `at`, `event` and `copy` (the copy's id for this launch):
/// - `arrived`: a copy with numbered questions was listed. Also `marked`
///   (it had the ␣⌘ Questions line), `questions` (how many), and, when known,
///   `folder` (the session's git folder, or the folder it's filed under),
///   `session` (the sender on its ␣⌘ line) and `caption` (that line).
/// - `copy-answers` and `send-to-session`: answers went out that way, with
///   `answered` (how many questions had an answer) and `questions`.
/// - `taken`: the session read answers sent to it (the plugin's hook took
///   the file).
///
/// A copy with `arrived` and no answer event was never answered from the
/// panel. Copy ids don't outlive a launch, as the history doesn't.
/// 30 days are kept.
@MainActor
enum QuestionLog {
    /// `questions.jsonl` beside the index, or `<store>.questions.jsonl` for a
    /// `--store` run, so a test run logs apart.
    static let url: URL = {
        let store = Library.storeURL
        return CommandLine.arguments.contains("--store")
            ? store.deletingPathExtension().appendingPathExtension("questions.jsonl")
            : store.deletingLastPathComponent().appending(path: "questions.jsonl")
    }()

    static let kept: TimeInterval = 30 * 24 * 60 * 60

    enum Event: String, Codable {
        case arrived
        case copyAnswers = "copy-answers"
        case sendToSession = "send-to-session"
        case taken
    }

    private struct Entry: Codable {
        var at: Date
        var event: Event
        var copy: UUID
        var marked: Bool?
        var questions: Int?
        var answered: Int?
        var folder: String?
        var session: String?
        var caption: String?
    }

    static func arrived(_ copy: UUID, questions: QuestionList, filedFolder: String?, home: String) {
        let marker = questions.caption.flatMap(CopyMarker.parse)
        let path = marker?.scope.flatMap { CopyMarker.isPath($0) ? CopyMarker.expand($0, home: home) : nil }
        append(Entry(at: .now, event: .arrived, copy: copy, marked: questions.isMarked,
                     questions: questions.questions.count, folder: path ?? filedFolder,
                     session: marker?.sender, caption: questions.caption))
    }

    static func answered(_ copy: UUID, by event: Event, questions: QuestionList, answers: [Int: QuestionList.Answer]) {
        let answered = questions.questions.indices.filter { answers[$0].map { !$0.isEmpty } ?? false }.count
        append(Entry(at: .now, event: event, copy: copy, questions: questions.questions.count, answered: answered))
    }

    static func taken(_ copy: UUID) {
        append(Entry(at: .now, event: .taken, copy: copy))
    }

    private static func append(_ entry: Entry) {
        JSONLines.append(entry, to: url)
    }

    /// Drops what's older than 30 days; run at launch.
    static func prune(now: Date = .now) {
        JSONLines.prune(url, olderThan: kept, now: now)
    }
}

/// A file of JSON lines, each with an ISO 8601 `at`, appended to and pruned
/// by age: the app's logs beside the index.
enum JSONLines {
    private struct Dated: Decodable { var at: Date }

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    static func append(_ value: some Encodable, to url: URL) {
        guard var line = try? encoder.encode(value) else { return }
        line.append(0x0A)
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: line)
        } else {
            try? line.write(to: url)
        }
    }

    static func prune(_ url: URL, olderThan kept: TimeInterval, now: Date = .now) {
        guard let data = try? Data(contentsOf: url) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let lines = data.split(separator: 0x0A)
        let recent = lines.filter { line in
            (try? decoder.decode(Dated.self, from: Data(line))).map { now.timeIntervalSince($0.at) < kept } ?? false
        }
        guard recent.count < lines.count else { return }
        let rest = recent.reduce(into: Data()) { $0.append(contentsOf: $1); $0.append(0x0A) }
        try? rest.write(to: url, options: .atomic)
    }
}
