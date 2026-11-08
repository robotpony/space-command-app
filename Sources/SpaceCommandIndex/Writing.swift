import Foundation
import SpaceCommandCore

/// A Markdown file the index read, for Posts' notes and docs.
public struct MarkdownFile: Hashable, Sendable {
    public var file: RootPath
    public var modified: Date
    public var facts: NoteFacts?
}

/// A vault's note or a repo's doc, as Posts lists it.
public struct WrittenDoc: Hashable, Sendable {
    public enum Kind: Sendable { case note, doc }

    public var file: RootPath
    /// A note's title (front matter, `#` heading, or file name); a doc's
    /// path in its project (`docs/design/panel.md`).
    public var title: String
    public var kind: Kind
    public var isDraft: Bool
    /// A draft's `working_on:`.
    public var note: String?
    public var modified: Date
    /// The doc the doc-drift check flags: when it was last reviewed.
    public var behind: Date?
}

/// Every project's writing beyond a site's posts (docs/design/panel.md, A
/// project picker, and Projects as a tab, questions 48, 65 and 66): a
/// vault's notes, and a repo's docs, its root `README.md` and every `.md`
/// under `docs/`. Hugo sites inside the project keep their own content,
/// and `CHANGELOG.md` and the task files are left out.
public enum Writing {
    /// What a project's writing is, by kind.
    public enum Style: Sendable { case notes, docs, none }

    static func isMarkdown(_ path: String) -> Bool {
        ["md", "markdown"].contains((path as NSString).pathExtension.lowercased())
    }

    /// A vault (or a folder you promoted) lists its notes; a repo, its
    /// docs; a site, only its posts.
    public static func style(of project: Project) -> Style {
        let signals = project.signals
        // A site of any kind, made a project inside one (question 23), too.
        if signals.contains(.hugo) || signals.contains(.site) { return .none }
        if signals.contains(.vault) { return .notes }
        return signals.contains(.git) ? .docs : .notes
    }

    /// The project's notes or docs, most recently changed first.
    public static func docs(in ref: RootPath, of snapshot: IndexSnapshot) -> [WrittenDoc] {
        snapshot.writing.value { all(in: snapshot) }[ref] ?? []
    }

    /// Every project's, in one pass over the Markdown files.
    static func all(in snapshot: IndexSnapshot) -> [RootPath: [WrittenDoc]] {
        let projects = Dictionary(snapshot.projects.map { ($0.ref, $0.project) }, uniquingKeysWith: { first, _ in first })
        let byRoot = Dictionary(grouping: projects.keys, by: \.root)
        let sites = snapshot.sites.filter { $0.system != .markdown }.map(\.ref)
        // A blog's posts are its own, whichever project holds it (question 150).
        let blogs = Set(snapshot.sites.filter { $0.system == .markdown }.map(\.ref))
        var behind: [RootPath: Date] = [:]
        for (ref, health) in snapshot.health {
            for signal in health.signals {
                if case .docDrift(let doc, let reviewed, _) = signal {
                    behind[RootPath(root: ref.root, path: ref.path.isEmpty ? doc : ref.path + "/" + doc)] = reviewed
                }
            }
        }
        var found: [RootPath: [WrittenDoc]] = [:]
        for markdown in snapshot.markdown {
            let file = markdown.file
            guard let ref = IndexSnapshot.deepest(byRoot[file.root] ?? [], containing: file), let project = projects[ref] else { continue }
            let style = style(of: project)
            guard style != .none else { continue }
            let inside = ref.path.isEmpty ? file.path : String(file.path.dropFirst(ref.path.count + 1))
            // A Hugo site's content is its posts, a site inside the project included.
            guard !isLeftOut(inside), !sites.contains(where: { $0 != ref && $0.contains(file) }) else { continue }
            if let folder = BlogIndex.folder(of: file.path), blogs.contains(RootPath(root: file.root, path: folder)) { continue }
            let facts = markdown.facts
            switch style {
            case .docs:
                guard inside.caseInsensitiveCompare("README.md") == .orderedSame || inside.hasPrefix("docs/") else { continue }
                found[ref, default: []].append(WrittenDoc(file: file, title: inside, kind: .doc, isDraft: false,
                                                          modified: markdown.modified, behind: behind[file]))
            case .notes:
                let name = ((inside as NSString).lastPathComponent as NSString).deletingPathExtension
                found[ref, default: []].append(WrittenDoc(file: file, title: facts?.title ?? name, kind: .note,
                                                          isDraft: facts?.draft ?? false, note: facts?.note,
                                                          modified: markdown.modified, behind: behind[file]))
            case .none:
                continue
            }
        }
        return found.mapValues { docs in
            docs.sorted { $0.modified != $1.modified ? $0.modified > $1.modified : $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        }
    }

    /// `CHANGELOG.md` and the task files (`PLAN.md`, `TODO.md`, …), which
    /// are the app's to read, not writing.
    static func isLeftOut(_ path: String) -> Bool {
        TaskFormat.isChangelog(path) || WellKnownFile.allCases.contains { $0.matches(path) }
    }
}
