import Foundation
import Observation
import SpaceCommandCore
import SpaceCommandIndex

/// Keeps `focus.json` beside the index in step with Today's focus card
/// (`FocusFile`, question 92), or `<store>.focus.json` for a `--store` run.
/// It writes only when the focus changes, and not before the first scan, so a
/// launch doesn't say there's none.
@MainActor
final class FocusFileWriter {
    static let url: URL = {
        let store = Library.storeURL
        return CommandLine.arguments.contains("--store")
            ? store.deletingPathExtension().appendingPathExtension("focus.json")
            : store.deletingLastPathComponent().appending(path: "focus.json")
    }()

    private var written: FocusFile?

    func start(tasks: TasksController) {
        written = (try? Data(contentsOf: Self.url)).flatMap(FocusFile.decoded)
        watch(tasks)
    }

    /// Reads the focus under observation, so anything that changes it brings
    /// this back round. The short wait lets a burst of changes settle.
    private func watch(_ tasks: TasksController) {
        let current = withObservationTracking {
            tasks.library.snapshot == nil ? nil : Optional(Self.focus(tasks))
        } onChange: { [weak self] in
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(250))
                self?.watch(tasks)
            }
        }
        guard let current, written == nil || current != written?.focus else { return }
        write(FocusFile(at: .now, focus: current))
    }

    private func write(_ file: FocusFile) {
        do {
            try FileManager.default.createDirectory(at: Self.url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try file.encoded().write(to: Self.url, options: .atomic)
            written = file
        } catch {
            NSLog("Focus file: \(error)")
        }
    }

    private static func focus(_ tasks: TasksController) -> FocusFile.Focus? {
        guard let indexed = tasks.list(.today)?.focus else { return nil }
        let library = tasks.library
        let facts = indexed.fileFocus
        let title = facts?.title ?? indexed.item.displayText.split(separator: " ").filter { !$0.hasPrefix("#") }.joined(separator: " ")
        // A file's or project's focus points at its next open line; a project
        // with none has only its folder, which is said already.
        let target = facts?.nextFile ?? (indexed.root.isEmpty ? nil : indexed.file)
        let path = target.flatMap { target -> String? in
            if facts != nil, target == indexed.project { return nil }
            return library.folder(of: target)
        }
        return FocusFile.Focus(title: title,
                               project: indexed.project.flatMap { library.snapshot?.project($0)?.project.name },
                               folder: indexed.project.map(library.folder(of:)),
                               file: path,
                               line: path == nil ? nil : facts.map(\.nextLine) ?? indexed.item.lineNumber)
    }
}
