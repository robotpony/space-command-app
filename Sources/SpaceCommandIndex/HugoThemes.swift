import Foundation
import SpaceCommandCore

/// A site's theme folders that are empty, the usual sign of a git submodule
/// never fetched (docs/design/posts.md, Room for the error). The themes in
/// its `theme` setting, then its module replacements' local folders, since
/// a theme can import a module a site keeps as a submodule. Read only when
/// Hugo has failed, and it only ever names the command.
public enum HugoThemes {
    public static func hint(site: URL) -> HugoReport.Hint? {
        let config = PostIndex.config(site: site).config
        let themesDir = config.themesDir ?? "themes"
        var targets = (config.theme ?? []).map { (name: $0, path: $0) }
        for name in HugoConfig.candidates + HugoConfig.moduleFiles {
            guard let data = try? Data(contentsOf: site.appending(path: name)), let text = FileText.decode(data) else { continue }
            targets += HugoConfig.replacementTargets(in: text).map { (name: ($0 as NSString).lastPathComponent, path: $0) }
        }
        let root = site.resolvingSymlinksInPath().standardizedFileURL
        let submodules = submodulePaths(from: root)
        var seen = Set<String>()
        var empty: [(name: String, path: String, isSubmodule: Bool)] = []
        for target in targets {
            let folder = target.path.hasPrefix("/") ? URL(filePath: target.path) : root.appending(path: themesDir).appending(path: target.path)
            let absolute = folder.resolvingSymlinksInPath().standardizedFileURL.path(percentEncoded: false)
            guard seen.insert(absolute).inserted, isEmptyFolder(absolute) else { continue }
            empty.append((target.name, relative(absolute, to: root.path(percentEncoded: false)), submodules.contains(trimmed(absolute))))
        }
        return .emptyThemes(empty)
    }

    /// The pages in the site's content folder whose front matter sets `field`,
    /// as Hugo reads keys, ignoring case. Read from the files, only after Hugo
    /// has named the field, and never written.
    public static func pages(using field: String, site: URL) -> [HugoReport.Page] {
        let content = PostIndex.config(site: site).config.contentDir ?? "content"
        let folder = site.appending(path: content).path(percentEncoded: false)
        guard let paths = FileManager.default.subpaths(atPath: folder) else { return [] }
        return paths.sorted().compactMap { path -> HugoReport.Page? in
            guard ["md", "markdown", "html"].contains((path as NSString).pathExtension.lowercased()),
                  !path.split(separator: "/").contains(where: { $0.hasPrefix(".") }),
                  let data = try? Data(contentsOf: URL(filePath: folder).appending(path: path)), let text = FileText.decode(data),
                  let found = FrontMatter(MarkdownDocument(text))?.fields.first(where: { $0.key.caseInsensitiveCompare(field) == .orderedSame })
            else { return nil }
            return HugoReport.Page(path: content + "/" + path, line: found.line + 1)
        }
    }

    /// An existing folder with nothing in it but Finder's file.
    private static func isEmptyFolder(_ path: String) -> Bool {
        guard let entries = try? FileManager.default.contentsOfDirectory(atPath: path) else { return false }
        return entries.allSatisfy { $0 == ".DS_Store" }
    }

    /// The absolute paths `.gitmodules` lists, in the repo holding `site`,
    /// which may be further up than the site.
    private static func submodulePaths(from site: URL) -> Set<String> {
        var folder = site
        while folder.path(percentEncoded: false) != "/" {
            if FileManager.default.fileExists(atPath: folder.appending(path: ".git").path(percentEncoded: false)) {
                guard let text = try? String(contentsOf: folder.appending(path: ".gitmodules"), encoding: .utf8) else { return [] }
                let paths = text.split(whereSeparator: \.isNewline).compactMap { line -> String? in
                    guard let match = String(line).firstMatch(of: /^\s*path\s*=\s*(.+?)\s*$/) else { return nil }
                    return String(match.1)
                }
                return Set(paths.map { trimmed(folder.appending(path: $0).standardizedFileURL.path(percentEncoded: false)) })
            }
            folder = folder.deletingLastPathComponent()
        }
        return []
    }

    private static func trimmed(_ path: String) -> String {
        path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    private static func relative(_ path: String, to root: String) -> String {
        let path = trimmed(path), root = trimmed(root)
        return path.hasPrefix(root + "/") ? String(path.dropFirst(root.count + 1)) : path
    }
}
