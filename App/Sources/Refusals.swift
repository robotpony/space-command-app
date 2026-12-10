import Foundation
import SwiftUI
import SpaceCommandCore
import SpaceCommandIndex

/// What a refused write says on its row (docs/design/writes.md, Write refusals):
/// the reason, then "Nothing was changed.", naming the file by its name.
struct RefusalText: Equatable {
    var message: String
    /// The system's reason, in Dim, for `failed`.
    var detail: String?
    /// The file to offer with Open, when opening it helps.
    var open: RootPath?
    /// Offer Open Settings… (Settings › Folders): access to the folder was
    /// lost, so granting it again is the way back.
    var openSettings = false
    /// The lines an item could mean, for the row's picker.
    var candidates: [Candidate] = []

    /// Core's reasons a stale index can cause, said as written.
    private static let staleReasons: Set<String> = [
        "Already done.", "Already open.", "Already snoozed.", "Already the focus.",
        "Its priority comes from its heading.", "Its heading is snoozed.",
        "Complete the items under this heading one by one.",
    ]

    /// nil when there's nothing to say: the file already says what was asked
    /// ("Nothing to change."), or ⌘Z had nothing to undo (that beeps).
    /// `rootURL` tells a folder whose volume isn't mounted, which needs no
    /// button, from one whose access was lost.
    init?(_ refusal: WriteRefusal, rootName: (RootID) -> String?, rootURL: (RootID) -> URL? = { _ in nil }) {
        func name(_ file: RootPath) -> String { (file.path as NSString).lastPathComponent }
        switch refusal {
        case .missing(let file):
            self.init(message: "No longer in \(name(file)). Nothing was changed.", open: file)
        case .ambiguous(let file, let candidates):
            // The row lists them to pick from; Open is the fallback where it can't.
            self.init(message: "Matches \(candidates.count) lines in \(name(file)).", open: file)
            self.candidates = candidates
        case .notApplicable(let file, let reason):
            if reason == "Nothing to change." { return nil }
            if Self.staleReasons.contains(reason) || (reason.hasPrefix("Already #p") && reason.hasSuffix("."))
                // Not stale: it names the heading to change instead.
                || reason.hasPrefix("Its focus comes from its heading") {
                self.init(message: reason)
            } else {
                NSLog("Refused on \(file.path): \(reason)")
                self.init(message: "This item can't be changed that way.")
            }
        case .evicted(let file):
            self.init(message: "\(name(file)) isn't downloaded. Nothing was changed.", open: file)
        case .unreadable(let file):
            self.init(message: "Can't change \(name(file)) without touching other text in it. Nothing was changed.", open: file)
        case .exists(let file):
            self.init(message: "\(file.path) already exists. Nothing was created.", open: file)
        case .changedDuringWrite(let file):
            self.init(message: "\(name(file)) kept changing while saving. Nothing was changed.")
        case .changedSince(let file):
            self.init(message: "\(name(file)) was edited since. Undoing would lose that edit, so nothing was changed.", open: file)
        case .rootUnavailable(let root):
            self.init(message: "\(rootName(root) ?? "Its folder") isn't available. Nothing was changed.")
            openSettings = rootURL(root).map { !Self.isUnmounted($0) } ?? false
        case .interrupted(let files):
            self.init(message: "Couldn't finish. \(files.first.map(name) ?? "A file") changed while this was being written.")
        case .nothingToUndo:
            return nil
        case .readOnly(let reason):
            self.init(message: reason)
        case .failed(let reason, let file?):
            self.init(message: "Couldn't save \(name(file)). Nothing was changed.", detail: reason, open: file)
        case .failed(let reason, nil):
            self.init(message: "Couldn't save. Nothing was changed.", detail: reason)
        }
    }

    /// The folder is on a volume that isn't mounted (an external drive, a
    /// network share): it comes back by itself when the volume does.
    static func isUnmounted(_ url: URL, mounted: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }) -> Bool {
        let parts = url.standardizedFileURL.pathComponents
        guard parts.count >= 3, parts[1] == "Volumes" else { return false }
        return !mounted("/Volumes/" + parts[2])
    }

    init(message: String, detail: String? = nil, open: RootPath? = nil) {
        self.message = message
        self.detail = detail
        self.open = open
    }
}

extension WriteRefusal {
    /// The file a refused write would have changed, where it names one.
    var file: RootPath? {
        switch self {
        case .changedSince(let file), .missing(let file), .evicted(let file), .unreadable(let file),
             .changedDuringWrite(let file), .ambiguous(let file, _), .notApplicable(let file, _), .exists(let file),
             .failed(_, let file?): file
        default: nil
        }
    }
}

/// A refused write on its row, in Terracotta, with Open when it helps, or
/// Open Settings… when access was lost. On Tasks, a refusal that could
/// mean several lines lists them to pick from, then Cancel.
struct RefusalLine: View {
    struct Picker {
        var pick: (Int) -> Void
        var cancel: () -> Void
    }

    let text: RefusalText
    let open: (RootPath) -> Void
    var picker: Picker?
    @Environment(\.panelState) private var state

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text.message)
                .font(Typeface.prose())
                .foregroundStyle(Palette.terracotta)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = text.detail {
                Text(detail).font(Typeface.meta()).foregroundStyle(Palette.dim)
            }
            if !text.candidates.isEmpty, let picker {
                // A line per candidate, by number and section, then Cancel.
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(text.candidates, id: \.line) { candidate in
                        Button {
                            picker.pick(candidate.line)
                        } label: {
                            Text(["Line \(candidate.lineNumber)", candidate.section].compactMap(\.self).joined(separator: " · "))
                                .font(Typeface.control())
                                .foregroundStyle(Palette.sage)
                        }
                        .help("Use line \(candidate.lineNumber)")
                        .buttonStyle(.plain)
                    }
                }
                ChoiceRow(choices: [Choice(title: "Cancel") { picker.cancel() }], hasPrimary: false)
            } else if let file = text.open {
                ChoiceRow(choices: [Choice(title: "Open \((file.path as NSString).lastPathComponent)") { open(file) }])
            } else if text.openSettings {
                ChoiceRow(choices: [Choice(title: "Open Settings…", help: "Open Settings › Folders") { state?.showSettingsTab(.folders) }])
            }
        }
        .padding(.leading, 30)
        .padding(.bottom, 4)
    }
}
