import AppKit
import SpaceCommandCore

/// Copy for Claude on a file or image tile (docs/design/clipboard.md ›
/// Copy for Claude, questions 13–17): the file, or the image as Half Size
/// and JPEG make it, written to `/tmp/space-command/` under a plain name,
/// and that bare path on the clipboard, one a line for several files. A
/// Claude Code session can read it there, where it can't read the Desktop,
/// Documents or Downloads. Nothing is written in your own folders, and the
/// app clears its copies there a day after writing them. The direct build
/// only: the sandboxed one can't write `/tmp`.
extension ClipboardController {
    static let offersCopyForClaude = ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] == nil

    func copyForClaude(_ entry: Entry) {
        guard Self.offersCopyForClaude, let media = entry.media else { return }
        let date = entry.date
        let id = entry.id
        Task.detached(priority: .userInitiated) {
            let paths = Self.writeForClaude(media, date: date)
            await MainActor.run { [weak self] in
                guard let self else { return }
                guard !paths.isEmpty else { return NSSound.beep() }
                writeOwn(paths.joined(separator: "\n"), project: nil)
                claudeCopied = id
                Task {
                    try? await Task.sleep(for: .seconds(1.2))
                    if self.claudeCopied == id { self.claudeCopied = nil }
                }
            }
        }
    }

    /// Writes the copies and gives their paths; none when nothing could be.
    nonisolated static func writeForClaude(_ media: ClipMedia, date: Date) -> [String] {
        let manager = FileManager.default
        guard let folder = ownFolder() else { return [] }
        pruneClaudeCopies()
        var taken = Set((try? manager.contentsOfDirectory(atPath: folder.path)) ?? [])
        func place(_ name: String) -> URL {
            let free = ClaudeCopy.free(name, taken: taken)
            taken.insert(free)
            return folder.appending(path: free)
        }
        func written(_ data: Data, as name: String) -> String? {
            let url = place(name)
            return (try? data.write(to: url, options: .withoutOverwriting)) == nil ? nil : url.path
        }
        switch media {
        case .image(let image):
            guard let made = ClipImage.render(image.url, type: image.type, pixels: image.pixels, options: image.options) else { return [] }
            return written(made.data, as: ClaudeCopy.imageName(screenshot: image.kind == "Screenshot", date: date, ext: image.ext)).map { [$0] } ?? []
        case .files(let files):
            // An image file is written as its options make it; the rest copied as they are.
            if let image = files.image, files.urls.count == 1, let file = files.urls.first,
               let made = ClipImage.render(image.url, type: image.type, pixels: image.pixels, options: image.options) {
                let stem = ClaudeCopy.plain((file.lastPathComponent as NSString).deletingPathExtension) ?? "image"
                return written(made.data, as: stem + "." + image.ext).map { [$0] } ?? []
            }
            return files.urls.compactMap { file in
                guard manager.fileExists(atPath: file.path) else { return nil }
                let url = place(ClaudeCopy.plain(file.lastPathComponent) ?? "file")
                guard (try? manager.copyItem(at: file, to: url)) != nil else { return nil }
                // Dated now, so the day's clearing counts from the copy, not the file's own age.
                try? manager.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path)
                return url.path
            }
        case .tooLarge:
            return []
        }
    }

    /// The folder, made private to this user (0700) when it isn't there;
    /// nil, so nothing is written or cleared, when it's a link, not a
    /// folder, or someone else's, since `/tmp` is shared by every user.
    nonisolated static func ownFolder() -> URL? {
        let path = ClaudeCopy.folder
        if mkdir(path, 0o700) != 0, errno != EEXIST { return nil }
        var info = stat()
        guard lstat(path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR, info.st_uid == getuid() else { return nil }
        if info.st_mode & 0o077 != 0, chmod(path, 0o700) != 0 { return nil }
        return URL(filePath: path, directoryHint: .isDirectory)
    }

    /// The app's copies there a day old or more go (macOS also empties
    /// `/tmp` at restart).
    nonisolated static func pruneClaudeCopies(now: Date = .now) {
        let manager = FileManager.default
        guard let folder = ownFolder() else { return }
        let items = (try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        for item in items {
            let changed = (try? item.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? now
            if now.timeIntervalSince(changed) >= ClaudeCopy.keep { try? manager.removeItem(at: item) }
        }
    }
}
