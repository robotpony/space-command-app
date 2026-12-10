import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The Posts tab's actions and which sites show. A Hugo site that's a
/// project shows its posts, as Tasks shows every project's items, until you
/// Hide Posts. One nested inside another project (a theme's `exampleSite`)
/// is offered instead ("Show Posts"), so demo sites stay quiet. Publish and
/// Unpublish go through the Writer.
@MainActor @Observable
final class PostsController {
    let library: Library
    let opener: Opener
    let preview = HugoPreview.shared

    /// Nested sites you've turned on, by folder path. Kept across launches,
    /// and by Reset Panel State…: it's your say, not panel state.
    private(set) var shown: Set<String> {
        didSet { UserDefaults.app.set(shown.sorted(), forKey: Self.shownKey) }
    }
    /// Project sites you've hidden, by folder path.
    private(set) var hidden: Set<String> {
        didSet { UserDefaults.app.set(hidden.sorted(), forKey: Self.hiddenKey) }
    }
    /// One refusal at a time, on its post's row; cleared by the next action.
    private(set) var refusal: (file: RootPath, text: RefusalText)?
    /// The site whose new-post row is open, by +.
    var composing: RootPath?
    /// Add as Task from Preview's error: the site, and the line to start from.
    var errorTask: (site: RootPath, line: String)?
    /// The post whose detail is the Posts scope, and the scope ‹ goes back
    /// to (docs/design/posts.md, A post's detail, questions 35–38). Kept
    /// across launches, as the scope is; Reset Panel State… clears it.
    private(set) var detail: (file: RootPath, from: String)? {
        didSet {
            if let detail {
                UserDefaults.app.set(["root": detail.file.root, "path": detail.file.path, "from": detail.from], forKey: Self.detailKey)
            } else {
                UserDefaults.app.removeObject(forKey: Self.detailKey)
            }
        }
    }

    /// Drafts squashed from Today's line, by file, with their last edit
    /// as of the squash. Kept across launches, as a task's squash is.
    private(set) var squashedDrafts: [String: Double] {
        didSet { UserDefaults.app.set(squashedDrafts, forKey: Self.squashedKey) }
    }

    /// The most recent posts each site shows in All sites.
    static let recentCount = 3
    private static let shownKey = "posts.sites"
    private static let hiddenKey = "posts.hidden"
    private static let detailKey = "posts.detail"
    private static let squashedKey = "posts.squashedDrafts"
    /// Cleared by `--reset-all`, with the folders.
    static let keys = [shownKey, hiddenKey, squashedKey]
    /// Panel state, for Reset Panel State….
    static let stateKeys = [detailKey]

    #if DEBUG
    /// `--show-posts`: every site's posts show, without saving that.
    private static let showsAll = CommandLine.arguments.contains("--show-posts")
    #endif

    /// Its tasks are ticked, added and focused as on Tasks.
    let tasks: TasksController
    /// The post whose new-task row is open, by its +.
    var addingTask: RootPath?

    init(library: Library, opener: Opener, tasks: TasksController) {
        self.library = library
        self.opener = opener
        self.tasks = tasks
        shown = Set(UserDefaults.app.stringArray(forKey: Self.shownKey) ?? [])
        hidden = Set(UserDefaults.app.stringArray(forKey: Self.hiddenKey) ?? [])
        squashedDrafts = UserDefaults.app.dictionary(forKey: Self.squashedKey) as? [String: Double] ?? [:]
        if let saved = UserDefaults.app.dictionary(forKey: Self.detailKey) as? [String: String],
           let root = saved["root"], let path = saved["path"] {
            detail = (RootPath(root: root, path: path), saved["from"] ?? PanelState.allSites)
        }
    }

    // MARK: A post's detail

    /// The post in detail, and its site, while it's still listed.
    var detailPost: (post: Post, site: HugoSite)? {
        guard let file = detail?.file else { return nil }
        for site in scopeSites {
            if let post = site.posts.first(where: { $0.file == file }) { return (post, site) }
        }
        return nil
    }

    /// A draft in progress: a site's post, or a vault's or promoted
    /// folder's note (question 15 of 2026-10-28).
    enum Draft {
        case post(Post, HugoSite)
        case note(WrittenDoc)

        var title: String {
            switch self {
            case .post(let post, _): post.title
            case .note(let note): note.title
            }
        }

        var modified: Date? {
            switch self {
            case .post(let post, _): post.modified
            case .note(let note): note.modified
            }
        }

        var file: RootPath {
            switch self {
            case .post(let post, _): post.file
            case .note(let note): note.file
            }
        }
    }

    /// Today's draft in progress: the draft changed last on a shown site or
    /// among the notes, within the stale threshold, in the picked
    /// project's folder when there is one (question 47).
    func draftInProgress(within project: RootPath?, now: Date = Date()) -> Draft? {
        let since = now.addingTimeInterval(-Double(Preferences.shared.staleDays) * 86_400)
        let folder = project.map { library.folder(of: $0) }
        func inside(_ ref: RootPath) -> Bool {
            guard let folder else { return true }
            let path = library.folder(of: ref)
            return path == folder || path.hasPrefix(folder + "/")
        }
        let posts = shownSites.filter { inside($0.ref) }.flatMap { site in site.drafts.map { Draft.post($0, site) } }
        let notes = shelves.filter { inside($0.ref) }.flatMap { $0.docs.filter(\.isDraft).map(Draft.note) }
        return (posts + notes)
            .filter { ($0.modified ?? .distantPast) >= since }
            .max { ($0.modified ?? .distantPast) < ($1.modified ?? .distantPast) }
    }

    /// Today's Draft in progress line: the draft in progress, unless it's
    /// been squashed since its last edit, or Squash clipboard copies' delay
    /// has passed since that edit (questions 46–47). Only the line goes:
    /// the draft stays on Posts and in Today's Drafts.
    func todayDraft(within project: RootPath?, now: Date = Date()) -> Draft? {
        guard let draft = draftInProgress(within: project, now: now), let modified = draft.modified,
              Self.dropsOff(modified) > now else { return nil }
        if let squashed = squashedDrafts[Self.key(draft.file)], modified.timeIntervalSince1970 <= squashed { return nil }
        return draft
    }

    /// When an edit at `modified` leaves Today's line: the next day, on a
    /// delay of its own, whatever Squash clipboard copies is set to
    /// (docs/design/clipboard.md, Copies squash sooner; the user, 2026-12-07).
    static func dropsOff(_ modified: Date) -> Date {
        ClearFinished.nextDay.clears(doneAt: modified)
    }

    /// Squash in Today took the line: it stays gone until the draft is
    /// edited again.
    func squashDraft(_ draft: Draft) {
        guard let modified = draft.modified else { return }
        var squashed = squashedDrafts
        squashed[Self.key(draft.file)] = modified.timeIntervalSince1970
        // A few are plenty: only the latest draft ever shows.
        while squashed.count > 20, let oldest = squashed.min(by: { $0.value < $1.value }) { squashed[oldest.key] = nil }
        squashedDrafts = squashed
    }

    /// Undo brought the line back.
    func unsquashDraft(_ file: RootPath) {
        squashedDrafts[Self.key(file)] = nil
    }

    private static func key(_ file: RootPath) -> String { "\(file.root)|\(file.path)" }

    /// The detail's scope name: the post's title.
    var detailScope: String? { detailPost?.post.title }

    /// A click on a post's row: its detail opens as the scope, and ‹ comes
    /// back to where you were (posts.md › A click on a post opens its detail).
    func enter(_ post: Post, state: PanelState) {
        detail = (post.file, state.scope(of: .posts))
        state.setScope(post.title)
    }

    /// Where ‹ goes from the detail; nil anywhere else.
    func back(from scope: String) -> String? {
        guard let detail, scope == detailScope else { return nil }
        return scopeNames.contains(detail.from) || detail.from == PanelState.allSites ? detail.from : detailPost?.site.name
    }

    /// The scope moved on: the detail leaves the scope menu.
    func left(to scope: String) {
        if detail != nil, scope != detailScope { detail = nil }
    }

    func resetDetail() { detail = nil }

    /// What the detail's card counts, read from the file.
    func outline(of post: Post) -> HugoContent.Outline? {
        guard let url = url(of: post.file), let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) else { return nil }
        return HugoContent.outline(of: text)
    }

    func open(_ file: RootPath, line: Int) {
        opener.open(file, line: line)
    }

    /// The right-click menu on the detail's title: the post's own.
    func postMenu(_ post: Post, in site: HugoSite) -> NSMenu {
        let menu = NSMenu()
        menu.addItem(ClosureMenuItem(title: post.isDraft ? "Publish" : "Unpublish") { [weak self] in self?.askToPublish(post) })
        // A published post is never the focus (question 42).
        if post.isDraft {
            menu.addItem(ClosureMenuItem(title: isFocus(post.file) ? "Remove Focus" : "Focus") { [weak self] in self?.toggleFocus(post.file) })
        }
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "Edit") { [weak self] in self?.open(post.file) })
        // A plain Markdown blog has no build or address (question 155).
        if site.system.builds {
            menu.addItem(ClosureMenuItem(title: "Preview") { [weak self] in self?.preview(post, in: site) })
        }
        if let live = liveURL(of: post, in: site) {
            menu.addItem(ClosureMenuItem(title: "View on site") { NSWorkspace.shared.open(live) })
        }
        if let url = url(of: post.file) {
            menu.addItem(opener.openWithItem(for: url))
            menu.addItem(ClosureMenuItem(title: "Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) })
        }
        return menu
    }

    /// Every site the index found, by name, a nested one after its parent.
    var sites: [HugoSite] {
        (library.snapshot?.sites ?? []).sorted { ProjectInfo.nameOrder($0.name, $1.name) }
    }

    func isShown(_ site: HugoSite) -> Bool {
        #if DEBUG
        if Self.showsAll { return true }
        #endif
        let folder = library.folder(of: site.ref)
        // A blog shows unless hidden: you made it one (question 150). A
        // project's site shows unless hidden, or with Settings › Sites'
        // default off, only once shown; a nested one only once shown.
        if site.isChosen { return !hidden.contains(folder) }
        return site.nestedIn == nil && Preferences.shared.postsForSites ? !hidden.contains(folder) : shown.contains(folder)
    }

    /// Sites with posts that show: All sites lists these. A site with no
    /// posts at all (a theme's own config) shows nothing.
    var shownSites: [HugoSite] { sites.filter { isShown($0) && !$0.posts.isEmpty } }

    /// A project site you hid, offered again in All sites.
    var hiddenSites: [HugoSite] {
        sites.filter { ($0.nestedIn == nil || $0.isChosen) && !isShown($0) && !$0.posts.isEmpty }
    }

    /// Nested sites with posts you haven't turned on, offered only in the
    /// scope of the site they sit in.
    func nestedOffers(in site: HugoSite) -> [HugoSite] {
        sites.filter { $0.nestedIn == site.ref && $0.system != .markdown && !isShown($0) && !$0.posts.isEmpty }
    }

    /// Sites with a scope: those that show, and a project site with no posts
    /// of its own that holds nested sites to offer (a theme and its demo).
    var scopeSites: [HugoSite] {
        sites.filter { isShown($0) && (!$0.posts.isEmpty || !nestedOffers(in: $0).isEmpty) }
    }

    /// Quiet Mode's sites, by name: a project site as its project, another
    /// by its newest post.
    var quietSiteNames: Set<String> {
        guard let snapshot = library.snapshot else { return [] }
        let staleDays = Preferences.shared.staleDays
        let quiet = snapshot.quietProjects(staleDays: staleDays)
        return Set(scopeSites.filter { snapshot.isQuiet($0, quiet: quiet, staleDays: staleDays) }.map(\.name))
    }

    /// The scope menu's sites, after All sites, and the post in detail
    /// under its site while you're in it (question 38).
    var scopeNames: [String] {
        var names = scopeSites.map(\.name)
        if let (post, site) = detailPost, let at = names.firstIndex(of: site.name), !names.contains(post.title) {
            names.insert(post.title, at: at + 1)
        }
        return names
    }

    /// How many listed sites each site sits inside, by name, to indent it in
    /// the site menu under its project, as the Tasks scope menu does.
    func scopeDepths() -> [String: Int] {
        let listed = scopeSites
        var depths = Dictionary(listed.map { site in
            (site.name, listed.count { $0.ref != site.ref && $0.ref.contains(site.ref) })
        }, uniquingKeysWith: { first, _ in first })
        if let (post, site) = detailPost, depths[post.title] == nil { depths[post.title] = (depths[site.name] ?? 0) + 1 }
        return depths
    }

    func site(named name: String) -> HugoSite? {
        scopeSites.first { $0.name == name }
    }

    func show(_ site: HugoSite) {
        let folder = library.folder(of: site.ref)
        hidden.remove(folder)
        shown.insert(folder)
    }

    /// Hide Posts: the site goes back to being offered, and its preview stops.
    func hide(_ site: HugoSite) {
        let folder = library.folder(of: site.ref)
        preview.stop(library.folder(of: site.buildRef), .hidden)
        if site.nestedIn == nil || site.isChosen { hidden.insert(folder) }
        shown.remove(folder)
    }

    func leave() {
        refusal = nil
        composing = nil
    }

    /// + on a site's header: its new-post row opens, or closes.
    func toggleComposing(_ site: HugoSite) {
        refusal = nil
        composing = composing == site.ref ? nil : site.ref
    }

    /// The post's live page: the site's `baseURL` plus its page path, only
    /// when the page is built in the site's `public/`. Drafts can be live
    /// (not-a-chef publishes them), so the built page decides, not the flag.
    func liveURL(of post: Post, in site: HugoSite) -> URL? {
        guard let base = site.baseURL, isBuilt(post, in: site) else { return nil }
        return post.pagePath.isEmpty ? base : base.appending(path: post.pagePath)
    }

    /// How many times the site's `public/` has changed, to look again.
    func builtChanges(of site: HugoSite) -> Int {
        library.builtChanges[site.ref] ?? 0
    }

    /// Copy: the post's title and link, filed under its site.
    func copy(_ post: Post, in site: HugoSite) {
        let link = post.isDraft ? nil : site.baseURL.map { base in
            (post.pagePath.isEmpty ? base : base.appending(path: post.pagePath)).absoluteString
        }
        let path = url(of: post.file).map(WelcomeView.abbreviated) ?? post.file.path
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(CopyText.filed(CopyText.post(title: post.title, link: link ?? path), in: site.name), forType: .string)
    }

    /// Whether the post's page is built in the site's `public/`, ready to
    /// deploy: a draft built there is a live draft (docs/design/posts.md,
    /// Live drafts). A local build not yet deployed reads as live too.
    func isBuilt(_ post: Post, in site: HugoSite) -> Bool {
        guard let root = library.url(of: site.ref.root) else { return false }
        let folder = site.buildRef.path.isEmpty ? root : root.appending(path: site.buildRef.path)
        let file = site.system.staticKind == nil ? HugoContent.publishedFile(of: post.pagePath) : StaticBlog.builtFile(of: post.pagePath)
        let built = folder.appending(path: site.outputDir).appending(path: file)
        return FileManager.default.fileExists(atPath: built.path(percentEncoded: false))
    }

    /// The right-click menu on a site scope's name, the same as the site
    /// name's: open its folder or the live site, or hide its posts, which
    /// goes back to All sites.
    func siteMenu(scope name: String, state: PanelState) -> NSMenu? {
        if name == detailScope, let (post, site) = detailPost { return postMenu(post, in: site) }
        guard let site = site(named: name), let root = library.url(of: site.ref.root) else { return nil }
        let folder = URL(filePath: library.folder(of: site.ref))
        let menu = NSMenu()
        let editor = opener.resolve(folder: folder, root: root).first?.editor
        menu.addItem(ClosureMenuItem(title: editor.map { "Open in \($0.name)" } ?? "Open") { [opener] in
            opener.open(folder: folder, root: root)
        })
        menu.addItem(opener.openWithItem(for: folder))
        menu.addItem(ClosureMenuItem(title: "Show in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([folder])
        })
        if let url = site.baseURL {
            menu.addItem(ClosureMenuItem(title: "Open \(url.host() ?? url.absoluteString)") { NSWorkspace.shared.open(url) })
        }
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "Hide Posts") { [weak self, state] in
            state.setScope(PanelState.allSites)
            self?.hide(site)
        })
        if let item = stopBlogItem(site, state: state) { menu.addItem(item) }
        return menu
    }

    /// Stop Treating as Blog, for a blog you made one; one a root's
    /// `.spacecommand.toml` names says so, since only the file takes it back.
    func stopBlogItem(_ site: HugoSite, state: PanelState) -> NSMenuItem? {
        guard site.isChosen else { return nil }
        if library.snapshot?.configBlogs.contains(site.ref) == true {
            let item = NSMenuItem(title: "A Blog in .spacecommand.toml", action: nil, keyEquivalent: "")
            item.isEnabled = false
            return item
        }
        return ClosureMenuItem(title: "Stop Treating as Blog") { [weak self, state] in
            state.setScope(PanelState.allSites)
            self?.library.treatAsBlog(site.ref, false)
        }
    }

    // MARK: Preview

    /// Preview on Tasks (docs/design/posts.md, Preview on Tasks, questions
    /// 32–34, and ▶ on every blog project's group, 99–102): the site this
    /// project previews.
    ///
    /// Any site that builds, with posts or none, shown on Posts or hidden
    /// (question 102): the project's own folder, or else the one building
    /// site nested in it. A nested site is its own project with Treat sites
    /// inside a project as projects on, so its own group carries it; a
    /// repo with several nested sites carries none, as which is unclear
    /// (question 101). A plain Markdown blog has no server.
    func previewSite(of project: RootPath?) -> HugoSite? {
        guard let project else { return nil }
        let building = (library.snapshot?.sites ?? []).filter(\.system.builds)
        if let own = building.first(where: { $0.ref == project && $0.nestedIn == nil }) { return own }
        let nested = building.filter { $0.nestedIn == project }
        return nested.count == 1 ? nested[0] : nil
    }

    /// The post at `file`, for a post that's the focus: a click on its card
    /// opens its detail (question 44), so only a listed site's post.
    func focusedPost(_ file: RootPath) -> Post? {
        scopeSites.lazy.compactMap { $0.posts.first { $0.file == file } }.first
    }

    #if DEBUG
    /// The first site in view with a Preview starting, running or failed,
    /// for `--preview-task`.
    func firstPreviewSite() -> HugoSite? {
        shownSites.first { previewState(of: $0) != nil }
    }
    #endif

    /// Starting or running.
    func isPreviewing(_ site: HugoSite) -> Bool {
        switch previewState(of: site) {
        case .starting?, .running?: true
        default: false
        }
    }

    func previewState(of site: HugoSite) -> HugoPreview.State? {
        preview.state(of: library.folder(of: site.buildRef))
    }

    /// ▶: starts the site's server, then, once it's up, opens the site in
    /// the browser as Settings › Sites › When Preview starts says: behind
    /// the panel, in front, or not at all (113, 208). A post's page
    /// (`pagePath`) was asked for, so it always opens, in front, whatever
    /// the setting (the user, question 208). Where the deck can ask
    /// (`asks`), a site with a preview config of its own asks once whether
    /// to use it first.
    func startPreview(_ site: HugoSite, asks: Bool = false, pagePath: String = "") {
        let post = !pagePath.isEmpty
        let opening = Preferences.shared.previewOpening
        let open: ((URL) -> Void)? = opening == .never && !post ? nil : { server in
            let config = NSWorkspace.OpenConfiguration()
            config.activates = post || opening == .front
            NSWorkspace.shared.open(HugoServer.pageURL(server: server, baseURL: site.baseURL, pagePath: pagePath),
                                    configuration: config)
        }
        starting(site, asks: asks) { [self] in serve(site, then: open) }
    }

    /// The site's Preview server's run (its command and start), and its last failed rebuild.
    func previewRun(of site: HugoSite) -> HugoPreview.Run? {
        preview.run(of: library.folder(of: site.buildRef))
    }

    func previewRebuildError(of site: HugoSite) -> [String]? {
        preview.rebuildError(of: library.folder(of: site.buildRef))
    }

    /// Whether the site's server details open by itself now, on its first
    /// failed start (189); true once, for the first deck that asks.
    func takeDetailsOpening(_ site: HugoSite) -> Bool {
        preview.opensDetails.remove(library.folder(of: site.buildRef)) != nil
    }

    func detailsOpen(_ site: HugoSite) -> Bool {
        preview.opensDetails.contains(library.folder(of: site.buildRef))
    }

    func previewFolder(of site: HugoSite) -> String {
        library.folder(of: site.buildRef)
    }

    /// The command the site's Preview runs: its own, else everyone's.
    /// Jekyll's and Hexo's default is their own, never Hugo's (question 6).
    func previewCommand(for site: HugoSite) -> String {
        Preferences.shared.previewCommands[site.ref] ?? defaultPreviewCommand(for: site)
    }

    /// What Preview runs when Settings › Sites gives the site nothing of its
    /// own: Hugo's server, or the system's (Jekyll's through
    /// Bundler when the site has a Gemfile).
    func defaultPreviewCommand(for site: HugoSite) -> String {
        Self.defaultPreviewCommand(for: site, folder: library.folder(of: site.buildRef))
    }

    static func defaultPreviewCommand(for site: HugoSite, folder: String) -> String {
        if site.system == .eleventy { return Eleventy.previewCommand }
        if site.system == .astro { return Astro.previewCommand }
        // Hugo's own, or the old shared command until it's copied in (question 94).
        guard let kind = site.system.staticKind else { return Preferences.shared.sharedHugoPreview ?? HugoServer.defaultCommand }
        let gemfile = FileManager.default.fileExists(atPath: folder + "/Gemfile")
        return StaticBlog.previewCommand(kind: kind, hasGemfile: gemfile)
    }

    private func serve(_ site: HugoSite, then open: ((URL) -> Void)? = nil) {
        preview.start(library.folder(of: site.buildRef), site: site.name, command: previewCommand(for: site),
                      basePath: site.baseURL?.path(percentEncoded: false) ?? "/", then: open)
    }

    // MARK: A site's preview config

    /// "Preview with tools/hugo.preview.toml?", asked once per site, before
    /// its first ▶ that finds one (docs/design/posts.md, Preview and a
    /// site's preview config).
    private(set) var previewAsking: (site: RootPath, config: String)?
    @ObservationIgnored private var afterAsking: (() -> Void)?

    private func starting(_ site: HugoSite, asks: Bool, _ start: @escaping () -> Void) {
        guard asks, preview.state(of: library.folder(of: site.buildRef)) == nil, let config = previewConfig(of: site) else { return start() }
        previewAsking = (site.ref, config)
        afterAsking = start
    }

    /// Use It writes `--config <main>,<preview>` as the site's own command,
    /// shown in Settings › Sites; Not Now keeps everyone's. Either way
    /// it's not asked again, and the server starts.
    func answerPreviewConfig(use: Bool, for site: HugoSite) {
        guard let asking = previewAsking, asking.site == site.ref else { return }
        if use, let main = site.configFile {
            Preferences.shared.previewCommands[site.ref] = HugoServer.command(config: main, preview: asking.config)
        }
        Preferences.shared.previewConfigsAsked.append(library.folder(of: site.ref))
        previewAsking = nil
        afterAsking?()
        afterAsking = nil
    }

    /// The site's preview-only config, relative to it, when it hasn't been
    /// asked about, has no command of its own, and reads from a main config
    /// file; a TOML one only once every folder it mounts is there (w42's
    /// `cdn/` is a submodule). Hugo's own `config/development/` needs none.
    private func previewConfig(of site: HugoSite) -> String? {
        let folder = library.folder(of: site.ref)
        let prefs = Preferences.shared
        guard site.system == .hugo, prefs.previewCommands[site.ref] == nil, !prefs.previewConfigsAsked.contains(folder),
              let main = site.configFile, !main.hasSuffix("/") else { return nil }
        let manager = FileManager.default
        for place in ["", "tools/"] {
            let names = (try? manager.contentsOfDirectory(atPath: folder + "/" + place)) ?? []
            for name in names.sorted() where HugoServer.isPreviewConfig(name) {
                let path = place + name
                if name.hasSuffix(".toml") {
                    let text = (try? String(contentsOfFile: folder + "/" + path, encoding: .utf8)) ?? ""
                    let there = HugoServer.mountSources(inTOML: text).allSatisfy { source in
                        let full = source.hasPrefix("/") ? source : folder + "/" + source
                        guard let inside = try? manager.contentsOfDirectory(atPath: full) else { return manager.fileExists(atPath: full) }
                        return !inside.isEmpty
                    }
                    guard there else { continue }
                }
                return path
            }
        }
        return nil
    }

    func stopPreview(_ site: HugoSite) {
        preview.stop(library.folder(of: site.buildRef))
    }


    /// Preview on a post: starts the site's server if it isn't running,
    /// then opens the post's local address, as View on site would on the server.
    func preview(_ post: Post, in site: HugoSite) {
        refusal = nil
        starting(site, asks: true) { [self] in
            serve(site) { server in
                NSWorkspace.shared.open(HugoServer.pageURL(server: server, baseURL: site.baseURL, pagePath: post.pagePath))
            }
        }
    }

    // MARK: Posts

    func open(_ file: RootPath) {
        opener.open(file)
    }

    func url(of file: RootPath) -> URL? {
        library.url(of: file.root).map { $0.appending(path: file.path) }
    }

    // MARK: Tasks in a post (docs/design/posts.md, Tasks in a post)

    /// The post's tasks in file order: the open ones, and those finished
    /// today, struck through, until they clear.
    func tasks(in post: Post) -> [IndexedItem] {
        (library.snapshot?.items ?? []).filter { indexed in
            let item = indexed.item
            guard indexed.file == post.file, item.kind == .todo || item.kind == .bug, item.source != .taggedHeading else { return false }
            guard item.isDone else { return true }
            return !indexed.doneBeforeFirstRead && !indexed.squashed
                && indexed.doneSince.map { Calendar.current.isDateInToday($0) } == true
        }
        .sorted { $0.item.line < $1.item.line }
    }

    /// Done and all, for the detail's card: every task the file holds, and
    /// those ticked out of its HTML comments, which are gone from it but
    /// done (`TasksController.takenOut`).
    func taskCounts(in post: Post) -> (done: Int, total: Int) {
        let items = (library.snapshot?.items ?? []).filter { $0.file == post.file }
        let all = items.filter { indexed in
            (indexed.item.kind == .todo || indexed.item.kind == .bug)
                && indexed.item.source != .taggedHeading && !indexed.item.isSnoozed
        }
        let present = Set(items.map(TaskList.Key.init))
        let gone = post.isDraft ? tasks.takenOut.count { $0.file == post.file && !present.contains($0) } : 0
        return (all.count { $0.item.isDone } + gone, all.count + gone)
    }

    func openTasks(in post: Post) -> Int {
        tasks(in: post).count { !$0.item.isDone && !$0.item.isSnoozed }
    }

    func isFocus(_ file: RootPath) -> Bool { tasks.isFocusFile(file) }

    /// Focus, or Remove Focus: the post's `#focus` line, written or taken out.
    func toggleFocus(_ file: RootPath) {
        refusal = nil
        if isFocus(file) { tasks.unfocusFile(file) } else { tasks.focusFile(file) }
    }

    /// The post's `##` sections, where a new task can go.
    func sections(of file: RootPath) -> [String] {
        url(of: file).flatMap { try? String(contentsOf: $0, encoding: .utf8) }.map(NewTask.sections) ?? []
    }

    /// A task typed on the post, at the top of its body or the end of a
    /// section. A refusal comes back to show under the field.
    func addTask(_ typed: String, to file: RootPath, at placement: NewTask.PostPlacement) async -> RefusalText? {
        guard let line = NewTask.line(typed) else { return nil }
        let change = FileChange(file, .edit { text in
            NewTask.appending(line, toPost: text, at: placement).map { .success($0) } ?? .failure(.notApplicable("No such section."))
        })
        guard let refused = await library.perform("Add Task", [change]) else { return nil }
        return RefusalText(refused, rootName: rootName, rootURL: rootURL)
    }

    /// A task from Preview's error, at the top of `file`, made if it isn't there.
    func addErrorTask(_ typed: String, to file: RootPath) async -> RefusalText? {
        guard let line = NewTask.line(typed) else { return nil }
        let change = fileExists(file)
            ? FileChange(file, .edit { NewTask.appending(line, to: $0).map { .success($0) } ?? .failure(.notApplicable("Couldn't place it.")) })
            : FileChange(file, .create(NewTask.appending(line, to: "") ?? line + "\n"))
        guard let refused = await library.perform("Add Task", [change]) else { return nil }
        return RefusalText(refused, rootName: rootName, rootURL: rootURL)
            ?? RefusalText(message: "Couldn't add it to \((file.path as NSString).lastPathComponent).", open: file)
    }

    func publish(_ post: Post) {
        if post.isDraft { tasks.forgetTakenOut(in: post.file) }
        if let site = site(of: post), site.system.staticKind != nil { return move(post, in: site) }
        perform(post.isDraft ? "Publish" : "Unpublish", post.file, change(for: post))
    }

    func site(of post: Post) -> HugoSite? {
        sites.first { $0.posts.contains { $0.file == post.file } }
    }

    /// Where Publish or Unpublish moves a Jekyll or Hexo post: a draft in
    /// `_drafts/` into `_posts/` (Jekyll's named by today, Hexo's by
    /// `new_post_name`); a post back into `_drafts/`, Jekyll's date dropped
    /// (docs/design/posts.md › Other blogging systems, questions 7 and 8).
    /// A post kept back with `published: false` in `_posts/` stays where it is.
    func moved(_ post: Post, in site: HugoSite) -> RootPath? {
        guard let kind = site.system.staticKind, let drafts = site.draftsFolder, let postsFolder = site.postsFolder else { return nil }
        let name = (post.file.path as NSString).lastPathComponent
        // Jekyll's category folders stay: `food/_drafts/` publishes to
        // `food/_posts/` and back (question 18). Hexo has the one pair.
        let swapped = kind == .jekyll ? StaticBlog.swappedFolder(of: post.file.path) : nil
        let inDrafts = kind == .jekyll ? ((post.file.path as NSString).deletingLastPathComponent as NSString).lastPathComponent == "_drafts"
                                       : post.file.path.hasPrefix(drafts + "/")
        if post.isDraft {
            guard inDrafts else { return nil }
            let published = StaticBlog.publishedName(of: name, kind: kind, day: Self.today(), newPostName: site.newPostName)
            return RootPath(root: post.file.root, path: (swapped ?? postsFolder) + "/" + published)
        }
        return RootPath(root: post.file.root, path: (swapped ?? drafts) + "/" + StaticBlog.draftName(of: name, kind: kind))
    }

    /// A Hexo post's asset folder (`<name>/` beside it), its new place, and
    /// where it is on disk: nil when it has none; `blocked` when one is
    /// already where it would go.
    private func assetFolder(from: RootPath, to target: RootPath) -> (folder: String, moved: String, source: URL)?? {
        let folder = (from.path as NSString).deletingPathExtension
        let moved = (target.path as NSString).deletingPathExtension
        guard let source = url(of: RootPath(root: from.root, path: folder)) else { return .some(nil) }
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: source.path(percentEncoded: false), isDirectory: &isFolder), isFolder.boolValue else { return .some(nil) }
        if exists(RootPath(root: target.root, path: moved)) { return nil }
        return (folder, moved, source)
    }

    /// Every file in an asset folder, by its path inside it, read off the
    /// main thread; nil when one can't be read, so nothing is left behind.
    private nonisolated static func assetFiles(in source: URL) -> [(inside: String, data: Data)]? {
        var files: [(String, Data)] = []
        let walker = FileManager.default.enumerator(at: source, includingPropertiesForKeys: [.isRegularFileKey])
        while let file = walker?.nextObject() as? URL {
            guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
            guard let data = try? Data(contentsOf: file) else { return nil }
            files.append((String(file.standardizedFileURL.path.dropFirst(source.standardizedFileURL.path.count + 1)), data))
        }
        return files
    }

    /// Publish or Unpublish on Jekyll or Hexo: a move, as one ⌘Z, with the
    /// date filled in on Publish. A draft kept back in `_posts/` by
    /// `published: false` is published in place. `endingFocus` also takes
    /// out its `#focus`.
    private func move(_ post: Post, in site: HugoSite, endingFocus: Bool = false) {
        let label = post.isDraft ? "Publish" : "Unpublish"
        let day = Self.today()
        func edited(_ text: String) -> String {
            let changed = post.isDraft ? StaticBlog.publishText(text, day: day) : text
            return endingFocus ? FileFocus.removing(from: changed) ?? changed : changed
        }
        guard let target = moved(post, in: site) else {
            return perform(label, post.file, .edit { text in
                post.isDraft ? MarkdownBlog.publish(text, day: day).map { endingFocus ? FileFocus.removing(from: $0) ?? $0 : $0 }
                             : MarkdownBlog.unpublish(text, usesPublished: true)
            }, onDone: { [tasks] in if endingFocus { tasks.endKeptFocus(post.file) } })
        }
        refusal = nil
        guard let url = url(of: post.file), let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) else {
            refusal = (post.file, RefusalText(message: "Couldn't read \((post.file.path as NSString).lastPathComponent).", open: post.file))
            return
        }
        if exists(target) {
            refusal = (post.file, RefusalText(message: "\(target.path.dropFirst(site.ref.path.isEmpty ? 0 : site.ref.path.count + 1)) is already there.", open: target))
            return
        }
        let from = post.file
        var changes = [FileChange(from, .remove), FileChange(target, .createData(Data(edited(text).utf8)))]
        // Hexo's post asset folder goes with its post, as `hexo publish` moves it.
        var assets: (folder: String, moved: String, source: URL)?
        if site.postAssets {
            guard let found = assetFolder(from: from, to: target) else {
                refusal = (post.file, RefusalText(message: "Its asset folder is already in \((target.path as NSString).deletingLastPathComponent).", open: target))
                return
            }
            assets = found
        }
        Task {
            if let assets {
                guard let files = await Task.detached(operation: { Self.assetFiles(in: assets.source) }).value else {
                    refusal = (from, RefusalText(message: "Couldn't read every file in its asset folder, so it wasn't moved.", open: from))
                    return
                }
                for file in files {
                    changes += [FileChange(RootPath(root: from.root, path: assets.folder + "/" + file.inside), .remove),
                                FileChange(RootPath(root: target.root, path: assets.moved + "/" + file.inside), .createData(file.data))]
                }
            }
            if let refused = await library.perform(label, changes) {
                if let text = RefusalText(refused, rootName: rootName, rootURL: rootURL) { refusal = (from, text) }
                return
            }
            // An app-kept focus goes with the file, or ends with Publish and End Focus.
            if endingFocus { tasks.endKeptFocus(from) } else { tasks.moveKeptFocus(from: from, to: target) }
        }
    }

    /// A Hugo post's draft flag, or a blog post's as it keeps them, with
    /// the day filled in on Publish (question 153).
    private func change(for post: Post) -> FileChange.Kind {
        guard let site = sites.first(where: { $0.posts.contains { $0.file == post.file } }),
              site.system == .markdown || site.system == .eleventy || site.system == .astro else {
            return post.isDraft ? .publish : .unpublish
        }
        if site.system == .astro {
            let day = Self.today()
            let key = site.dateKey
            if post.isDraft { return .edit { Astro.publish($0, day: day, dateKey: key) } }
            // A collection without `draft:` has no drafts: its posts go live
            // on every build, whatever the post says (question 9).
            guard site.usesDraft else {
                return .edit { _ in .failure(.notApplicable("This collection has no drafts, so the next build publishes it anyway.")) }
            }
            return .unpublish
        }
        if post.isDraft {
            let day = Self.today()
            // Eleventy's also takes out `permalink: false`.
            if site.system == .eleventy { return .edit { Eleventy.publish($0, day: day) } }
            return .edit { MarkdownBlog.publish($0, day: day) }
        }
        let usesPublished = site.usesPublished
        return .edit { MarkdownBlog.unpublish($0, usesPublished: usesPublished) }
    }

    static func today() -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// The draft whose Publish asks first, with its row open to show it.
    var publishAsking: RootPath?

    /// Publish, asking first when the draft has tasks open (question 16) or
    /// is the focus, whether tasks are open or not (question 42).
    /// Unpublish never asks.
    func askToPublish(_ post: Post) {
        refusal = nil
        guard post.isDraft, openTasks(in: post) > 0 || isFocus(post.file) else { return publish(post) }
        publishAsking = post.file
    }

    /// Publish and End Focus: `draft: false` and the `#focus` taken out, in
    /// one write, so one ⌘Z undoes both (question 42).
    func publishEndingFocus(_ post: Post) {
        tasks.forgetTakenOut(in: post.file)
        if let site = site(of: post), site.system.staticKind != nil { return move(post, in: site, endingFocus: true) }
        let file = post.file
        let site = sites.first { $0.posts.contains { $0.file == file } }
        let system = site?.system
        let dateKey = site?.dateKey ?? "pubDate"
        let day = Self.today()
        perform("Publish", file, .edit { text in
            let published = switch system {
            case .markdown?: MarkdownBlog.publish(text, day: day)
            case .eleventy?: Eleventy.publish(text, day: day)
            case .astro?: Astro.publish(text, day: day, dateKey: dateKey)
            default: FrontMatterEditor.publish(text)
            }
            return published.map { FileFocus.removing(from: $0) ?? $0 }
        }, onDone: { [tasks] in tasks.endKeptFocus(file) })
    }

    /// ⌘Z. A refusal shows on the row of the file it would have changed,
    /// when one is in view; otherwise `elsewhere` takes it to that row's
    /// view, and with nowhere to show it, it beeps. `undid` follows an undo
    /// that worked, which may have been a task's.
    func undo(visible: [Post], undid: @escaping () -> Void, elsewhere: @escaping (RootPath, RefusalText) -> Void) {
        refusal = nil
        Task {
            guard let refused = await library.undoLast() else { return undid() }
            guard let text = RefusalText(refused, rootName: rootName, rootURL: rootURL), let file = refused.file else { return NSSound.beep() }
            if visible.contains(where: { $0.file == file }) {
                refusal = (file, text)
            } else {
                elsewhere(file, text)
            }
        }
    }

    /// The site scope that lists the post at `file`, if any.
    func scopeForRefusal(in file: RootPath) -> String? {
        scopeSites.first { $0.posts.contains { $0.file == file } }?.name
    }

    /// Shows a refusal on a post's row, after the view has switched to it.
    func show(_ text: RefusalText, on file: RootPath) {
        refusal = (file, text)
    }

    private func perform(_ label: String, _ file: RootPath, _ kind: FileChange.Kind, onDone: (() -> Void)? = nil) {
        refusal = nil
        Task {
            guard let refused = await library.perform(label, [FileChange(file, kind)]) else { return onDone?() ?? () }
            if let text = RefusalText(refused, rootName: rootName, rootURL: rootURL) { refusal = (file, text) }
        }
    }

    private func rootName(_ id: RootID) -> String? {
        library.roots.first { $0.id == id }.map { ($0.info.url.path as NSString).abbreviatingWithTildeInPath }
    }

    private func rootURL(_ id: RootID) -> URL? {
        library.roots.first { $0.id == id }?.info.url
    }

    // MARK: What's in view

    /// The posts a search leaves: each word in the title, section or note.
    static func matching(_ posts: [Post], _ query: String) -> [Post] {
        let search = SearchQuery(query)
        guard !search.isEmpty else { return posts }
        return posts.filter { post in search.matches([post.title, post.section, post.note].compactMap(\.self)) }
    }

    /// Every row the view shows, for placing an undo's refusal.
    func visiblePosts(scope: String, query: String) -> [Post] {
        if scope == detailScope, let post = detailPost?.post { return [post] }
        if let site = site(named: scope) { return Self.matching(site.posts, query) }
        return shownSites.flatMap { site in
            query.isEmpty ? site.drafts + site.published.prefix(Self.recentCount) : Self.matching(site.posts, query)
        }
    }
}

extension EnvironmentValues {
    /// Posts' sites and previews, for the decks on Tasks.
    @Entry var posts: PostsController?
    /// The panel's tab and scopes, for a post's focus card, which opens the
    /// post's detail on Posts.
    @Entry var panelState: PanelState?
}
