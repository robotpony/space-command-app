import Foundation
import SpaceCommandCore

/// Every site and blog a snapshot shows on Posts, and the folders offered as
/// blogs, in this order, each later kind leaving alone a folder an earlier
/// one has: Hugo sites (projects, then those nested inside one), Jekyll and
/// Hexo, Eleventy, Astro, then plain Markdown blogs (the ones you made, and
/// those a root's `.spacecommand.toml` names). Pure: everything it reads is
/// handed in, and IndexService.snapshot puts what it finds in the snapshot.
struct SiteDiscovery {
    var projects: [ProjectInfo]
    var grants: [GrantRecord]
    /// The live roots' contexts; a root that isn't live has no sites.
    var contexts: [RootID: RootContext]
    var folders: [FolderRecord]
    /// Per root: nested repos and fixtures, by path, with their outer project's.
    var nestedByRoot: [RootID: [String: String]]
    var files: [FileRecord]
    var noteFields: [RootPath: String]
    /// Blogs you made one (from the store).
    var madeBlogs: [RootPath]
    var dismissed: [DismissedSuggestionRecord]

    struct Found {
        var sites: [HugoSite] = []
        var configBlogs: Set<RootPath> = []
        var blogSuggestions: [BlogSuggestion] = []
        var hiddenBlogSuggestions: [BlogSuggestion] = []
    }

    func run() -> Found {
        var found = Found()
        let markers = Dictionary(grants.map { grant in
            (grant.rootID, ProjectDetector.markersByFolder(folders.filter { $0.rootID == grant.rootID }))
        }, uniquingKeysWith: { first, _ in first })
        let names = Names(projects: projects, grants: grants)

        // Sites that are projects, then Hugo sites nested inside one.
        // A site that's a nested repo is named as its scope in Tasks is,
        // and a site inside one by that name, so it sorts under it.
        var hugo = projects.filter(\.project.isHugoSite).map { project in
            (project.ref, names.name(project.ref) ?? project.project.name, RootPath?.none)
        }
        for grant in grants {
            for (path, outer) in nestedByRoot[grant.rootID] ?? [:]
            where ProjectDetector.signals(of: path, in: markers[grant.rootID] ?? [:]).contains(.hugo) {
                let outerRef = RootPath(root: grant.rootID, path: outer)
                let outerName = names.name(outerRef) ?? (grant.path as NSString).lastPathComponent
                hugo.append((RootPath(root: grant.rootID, path: path),
                             ProjectInfo.nestedName((path as NSString).lastPathComponent, at: path,
                                                    in: outerName, at: outer), outerRef))
            }
        }
        for (ref, name, outer) in hugo.sorted(by: { $0.0 < $1.0 }) {
            guard let context = contexts[ref.root] else { continue }
            let (config, file) = PostIndex.config(site: context.url.appending(path: ref.path))
            found.sites.append(PostIndex.site(ref, name: name, nestedIn: outer, config: config, configFile: file,
                                              noteField: noteField(ref), files: files, absolute: context.absolute))
        }

        // Jekyll and Hexo sites, by their own files (0.158.0); one inside a
        // Hugo site is that site's business.
        for grant in grants {
            guard let context = contexts[grant.rootID] else { continue }
            let systems = StaticSiteIndex.find(markers: markers[grant.rootID] ?? [:]) { path in
                SiteFiles.read(context.url.appending(path: path)).flatMap(FileText.decode)
            }
            for (path, system) in systems {
                let ref = RootPath(root: grant.rootID, path: path)
                guard !found.sites.contains(where: { $0.ref.contains(ref) }) else { continue }
                let named = names.title(ref)
                let (config, file) = StaticSiteIndex.config(at: context.url.appending(path: path), system: system)
                found.sites.append(StaticSiteIndex.site(ref, name: named.title, nestedIn: named.nestedIn, system: system,
                                                        config: config, configFile: file, noteField: noteField(ref),
                                                        files: files))
            }
        }

        // Eleventy sites (0.160.0): each blog folder in the input folder that
        // its data file tags `posts`, else its one folder of dated posts; with
        // several, each is offered as a blog is (question 10).
        var eleventyRoots: [EleventyIndex.Root] = []
        for grant in grants {
            guard let context = contexts[grant.rootID] else { continue }
            let read = { (path: String) in SiteFiles.read(context.url.appending(path: path)) }
            for root in EleventyIndex.roots(markers: markers[grant.rootID] ?? [:], root: grant.rootID, read: read)
            where !found.sites.contains(where: { $0.ref.contains(root.ref) || root.ref.contains($0.ref) }) {
                eleventyRoots.append(root)
                let blogs = EleventyIndex.blogs(root, files: files, read: read)
                let named = names.title(root.ref)
                for blog in blogs {
                    let ref = RootPath(root: grant.rootID, path: blog)
                    // One blog takes the site's name; several, each its folder's too.
                    let title = blogs.count == 1 ? named.title
                        : ProjectInfo.nestedName((blog as NSString).lastPathComponent, at: blog, in: named.title, at: root.ref.path)
                    found.sites.append(EleventyIndex.site(ref, in: root, name: title, nestedIn: named.nestedIn,
                                                          chosen: false, files: files))
                }
            }
        }

        // Astro sites (0.161.0): one content collection of Markdown or MDX is
        // the blog; with several, each is offered, as a blog is (question 10).
        var astroRoots: [AstroIndex.Root] = []
        var astroOffers: [BlogSuggestion] = []
        for grant in grants {
            guard let context = contexts[grant.rootID] else { continue }
            let read = { (path: String) in SiteFiles.read(context.url.appending(path: path)) }
            for root in AstroIndex.roots(markers: markers[grant.rootID] ?? [:], root: grant.rootID, files: files, read: read)
            where !found.sites.contains(where: { $0.ref.contains(root.ref) || root.ref.contains($0.ref) }) {
                astroRoots.append(root)
                guard root.collections.count == 1, let only = root.collections.first else {
                    astroOffers += root.collections.map {
                        BlogSuggestion(folder: RootPath(root: grant.rootID, path: $0.folder), posts: $0.posts, dated: $0.dated, astro: true)
                    }
                    continue
                }
                let named = names.title(root.ref)
                found.sites.append(AstroIndex.site(RootPath(root: grant.rootID, path: only.folder), in: root, name: named.title,
                                                   nestedIn: named.nestedIn, chosen: false, files: files, read: read))
            }
        }

        // Plain Markdown blogs (question 150): those you made one, or a root's
        // `.spacecommand.toml` names, each a site of its own; the rest of the
        // folders that look like one are offered.
        found.configBlogs = Set(grants.flatMap { grant in
            (contexts[grant.rootID]?.config.blogs ?? []).map {
                RootPath(root: grant.rootID, path: $0.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
            }
        })
        let chosenBlogs = Set(madeBlogs).union(found.configBlogs)
        let earlierSites = found.sites.map(\.ref)
        for blog in chosenBlogs.sorted() where contexts[blog.root] != nil && !earlierSites.contains(where: { $0.contains(blog) }) {
            let named = names.title(blog)
            // A collection of an Astro site you made a blog is that site's.
            if let root = astroRoots.first(where: { $0.ref.contains(blog) }), let context = contexts[blog.root] {
                found.sites.append(AstroIndex.site(blog, in: root, name: named.title, nestedIn: named.nestedIn, chosen: true,
                                                   files: files, read: { SiteFiles.read(context.url.appending(path: $0)) }))
                continue
            }
            // A folder of an Eleventy site you made a blog is that site's.
            if let root = eleventyRoots.first(where: { $0.ref.contains(blog) }) {
                found.sites.append(EleventyIndex.site(blog, in: root, name: named.title, nestedIn: named.nestedIn,
                                                      chosen: true, files: files))
                continue
            }
            found.sites.append(BlogIndex.site(blog, name: named.title, nestedIn: named.nestedIn, files: files))
        }
        let dismissedBlogs = Set(dismissed.filter { $0.kind == BlogSuggestion.dismissalKind }.map { RootPath(root: $0.rootID, path: $0.path) })
        for grant in grants {
            let astro = astroOffers.filter { $0.folder.root == grant.rootID }
            let general = BlogIndex.candidates(files, root: grant.rootID, sites: earlierSites)
                .filter { offer in !astro.contains { $0.folder == offer.folder } }
            for offer in (astro + general).sorted(by: { $0.folder < $1.folder }) where !chosenBlogs.contains(offer.folder) {
                if dismissedBlogs.contains(offer.folder) { found.hiddenBlogSuggestions.append(offer) } else { found.blogSuggestions.append(offer) }
            }
        }
        return found
    }

    private func noteField(_ ref: RootPath) -> String {
        noteFields[ref] ?? PostFacts.defaultNoteField
    }

    /// What a site is called on Posts, from its project's name or the
    /// folder's, and the project it sits inside.
    struct Names {
        private let byRef: [RootPath: ProjectInfo]
        private let projectRefs: [RootPath]
        private let grantNames: [RootID: String]

        init(projects: [ProjectInfo], grants: [GrantRecord]) {
            byRef = Dictionary(projects.map { ($0.ref, $0) }, uniquingKeysWith: { first, _ in first })
            projectRefs = projects.map(\.ref)
            grantNames = Dictionary(grants.map { ($0.rootID, ($0.path as NSString).lastPathComponent) },
                                    uniquingKeysWith: { first, _ in first })
        }

        /// A project's name, a nested repo's as its scope in Tasks is.
        func name(_ ref: RootPath) -> String? {
            guard let project = byRef[ref] else { return nil }
            guard let parent = project.parent, let outer = byRef[parent] else { return project.project.name }
            return ProjectInfo.nestedName(project.project.name, at: ref.path, in: outer.project.name, at: parent.path)
        }

        /// A site that isn't a project of its own is named for its folder
        /// inside the project around it, and nested in that project.
        func title(_ ref: RootPath) -> (title: String, nestedIn: RootPath?) {
            let own = name(ref)
            let outer = IndexSnapshot.deepest(projectRefs.filter { $0 != ref }, containing: ref)
            let folderName = ref.path.isEmpty ? (grantNames[ref.root] ?? "") : (ref.path as NSString).lastPathComponent
            let title = own ?? outer.map { ProjectInfo.nestedName(folderName, at: ref.path, in: name($0) ?? folderName, at: $0.path) }
                ?? folderName
            return (title, own == nil ? outer : nil)
        }
    }
}
