#if DEBUG
import AppKit
import SpaceCommandCore

/// Debug only, until release: every copy the Clipboard tab notices, one JSON
/// line each, in `clipboard-log.jsonl` beside the index (0600), to find what
/// the password filter misses (docs/design/clipboard.md › The copy log). A
/// `--store` run logs to `<store>.clipboard-log.jsonl`. Text is logged only
/// when the app may already read it (Allow), and never for a copy the
/// filter drops. Comes out entirely before release (PLAN.md › Phase 20).
@MainActor
enum CopyLog {
    static let url: URL = {
        let store = Library.storeURL
        return CommandLine.arguments.contains("--store")
            ? store.deletingPathExtension().appendingPathExtension("clipboard-log.jsonl")
            : store.deletingLastPathComponent().appending(path: "clipboard-log.jsonl")
    }()

    private struct Line: Encodable {
        var at: Date
        var app: String?
        var bundleID: String?
        var ownWrite: Bool
        var types: [String]
        var kind: String?
        var length: Int?
        var allowed: Bool
        var dropped: String?
        var marker: String?
        var scope: String?
        var text: String?
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    /// The roll-off's decisions, to find why a copy past Squash clipboard
    /// copies' delay stays (T263): each overdue copy once per reason, and
    /// each squash, by age in minutes and why it stayed. No text.
    static func squash(_ what: String, minutes: Int, project: Bool, media: String?) {
        let line: [String: Any] = ["at": ISO8601DateFormatter().string(from: .now), "squash": what, "minutes": minutes,
                                   "filed": project, "media": media ?? "text"]
        guard var data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) else { return }
        data.append(0x0A)
        append(data)
    }

    private static func append(_ data: Data) {
        let manager = FileManager.default
        try? manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !manager.fileExists(atPath: url.path) {
            manager.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600])
        }
        guard let handle = try? FileHandle(forWritingTo: url) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: data)
    }

    /// One noticed copy. `dropped` names the filter's type when it caught
    /// the copy; `canRead` is Allow: without it nothing is read, only the
    /// types and the app in front.
    static func record(_ pasteboard: NSPasteboard, types: [NSPasteboard.PasteboardType], kind: ClipboardController.Kind?,
                       dropped: String?, canRead: Bool, ownWrite: Bool) {
        let front = NSWorkspace.shared.frontmostApplication
        var line = Line(at: .now, app: front?.localizedName, bundleID: front?.bundleIdentifier, ownWrite: ownWrite,
                        types: types.map(\.rawValue), kind: kind.map { "\($0)" }, allowed: canRead, dropped: dropped)
        if canRead, dropped == nil {
            switch kind {
            case .image?:
                if let data = ClipImageStore.imageData(from: pasteboard)?.data {
                    line.length = data.count
                    if data.count > ClipMedia.limit { line.kind = "tooLarge" }
                }
            case .files?:
                let urls = (pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
                line.length = urls.count
                line.text = urls.map(\.path).joined(separator: "\n")
            default:
                let text = pasteboard.string(forType: .string)
                line.text = text
                line.length = text?.count
                line.marker = text.flatMap(CopyMarker.parse)?.kind
            }
            line.scope = pasteboard.string(forType: ClipboardController.scopeType)
        }
        guard var data = try? encoder.encode(line) else { return }
        data.append(0x0A)
        let manager = FileManager.default
        try? manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !manager.fileExists(atPath: url.path) {
            manager.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600])
        }
        guard let handle = try? FileHandle(forWritingTo: url) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: data)
    }
}
#endif
