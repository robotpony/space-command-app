import Foundation
import SpaceCommandCore

/// A Hugo site the index found, with every post in its content folder.
/// Whether the app shows them is the user's say, kept app-side.
public struct HugoSite: Hashable, Sendable {
    public var ref: RootPath
    public var name: String
    /// Relative to the site: `contentDir`, or `content`.
    public var contentDir: String
    /// Newest first; undated posts last, by title.
    public var posts: [Post]

    public var drafts: [Post] { posts.filter(\.isDraft) }
    public var published: [Post] { posts.filter { !$0.isDraft } }
}

public struct Post: Hashable, Sendable {
    public var file: RootPath
    public var title: String
    /// The start of its `date:` day; nil when it has none.
    public var date: Date?
    public var isDraft: Bool
    /// `working_on:`, shown in place of the section and date.
    public var note: String?
    /// The post's last folder (`technique-essays`); nil at the top.
    public var section: String?
}

enum PostIndex {
    /// The site's config, from the files Hugo reads: a top-level file wins
    /// over the config folder's, key by key.
    static func config(site: URL) -> HugoConfig {
        HugoConfig.candidates.reduce(HugoConfig()) { config, name in
            guard let data = try? Data(contentsOf: site.appending(path: name)), let text = FileText.decode(data) else {
                return config
            }
            return config.merged(with: HugoConfig(text: text, name: name))
        }
    }

    /// The site's posts, from the indexed files under its content folder.
    /// `absolute` gives a file's full path, which `ignoreFiles` is matched
    /// against, as Hugo does.
    static func site(_ project: ProjectInfo, config: HugoConfig, files: [FileRecord],
                     absolute: (String) -> String) -> HugoSite {
        let configured = config.contentDir?.trimmingCharacters(in: CharacterSet(charactersIn: "/")) ?? ""
        let contentDir = configured.isEmpty ? "content" : configured
        let prefix = (project.ref.path.isEmpty ? "" : project.ref.path + "/") + contentDir + "/"
        let ignores = (config.ignoreFiles ?? []).compactMap { try? Regex($0) }
        let posts = files.compactMap { file -> Post? in
            guard file.rootID == project.ref.root, file.path.hasPrefix(prefix) else { return nil }
            let inside = String(file.path.dropFirst(prefix.count))
            guard HugoContent.isPost(inside) else { return nil }
            if !ignores.isEmpty {
                let full = absolute(file.path)
                if ignores.contains(where: { full.contains($0) }) { return nil }
            }
            let facts = file.post ?? PostFacts()
            return Post(file: file.rootPath, title: facts.title ?? HugoContent.fallbackTitle(of: inside),
                        date: facts.date.flatMap(HealthCheck.date), isDraft: facts.draft,
                        note: facts.draft ? facts.note : nil, section: HugoContent.section(of: inside))
        }
        return HugoSite(ref: project.ref, name: project.project.name, contentDir: contentDir,
                        posts: posts.sorted(by: newestFirst))
    }

    static func newestFirst(_ a: Post, _ b: Post) -> Bool {
        switch (a.date, b.date) {
        case let (a?, b?) where a != b: a > b
        case (_?, nil): true
        case (nil, _?): false
        default: a.title.localizedStandardCompare(b.title) == .orderedAscending
        }
    }
}
