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

/// The Posts tab: today's focus, then each site you've turned on (All
/// sites: drafts and the most recent; one site: drafts, then by year),
/// then the sites on offer.
struct PostsView: View {
    #if DEBUG
    @MainActor private static var openedNewPost = false
    @MainActor private static var detailAtLaunch = false
    /// `--post-detail <title>`: that post's detail, the post found by its
    /// title on any site, ignoring case (`--expand-post` went in 0.162.0).
    private static let detailTitle = argument("--post-detail")

    private static func argument(_ flag: String) -> String? {
        let args = CommandLine.arguments
        guard let at = args.firstIndex(of: flag), at + 1 < args.count else { return nil }
        return args[at + 1]
    }
    #endif
    let state: PanelState
    let posts: PostsController
    let tasks: TasksController
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// The system's Reduce Motion.
    private var reduceMotion: Bool { systemReduceMotion }

    var body: some View {
        let library = posts.library
        if library.nothingGranted {
            EmptyNote(text: "Add a folder to see its posts.", action: ("Open Settings…", state.showSettings))
        } else if library.snapshot == nil {
            EmptyNote(text: "Reading your folders…")
        } else {
            // Select your #focus, from the ask on Posts: a draft's row picks it.
            let pick: ((@escaping () -> Void) -> Void)? = tasks.picking == nil ? nil : { tasks.pickBlock($0) }
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ObsidianHintCard()
                        if let (post, site) = posts.detailPost, state.scope(of: .posts) == post.title {
                            PostDetail(post: post, site: site, posts: posts, state: state)
                        } else if let site = posts.site(named: state.scope(of: .posts)) {
                            if !site.posts.isEmpty {
                                let years = SiteCard.years(PostsController.matching(site.published, state.query)).map(\.title)
                                if years.count > 1 {
                                    YearRow(years: years) { year in jump(to: year, with: scroller) }
                                        .id(site.ref)
                                }
                                SiteCard(site: site, posts: posts, state: state, everything: true)
                            }
                            ForEach(posts.nestedSites(in: site.ref).shown, id: \.ref) { nested in
                                SiteCard(site: nested, posts: posts, state: state, everything: false)
                            }
                            nested(in: site.ref, name: Self.folderName(site))
                        } else if let ref = posts.project(named: state.scope(of: .posts)) {
                            // A repo's docs or a vault's notes, then the sites inside it (question 53).
                            if let shelf = posts.shelf(ref) {
                                let others = ShelfCard.split(shelf, show: state.postsShow, query: state.query).others
                                let years = ShelfCard.years(others).map(\.title)
                                if years.count > 1, state.query.isEmpty {
                                    YearRow(years: years) { year in jump(to: year, with: scroller) }
                                        .id(ref)
                                }
                                ShelfCard(shelf: shelf, posts: posts, state: state, everything: true)
                            }
                            ForEach(posts.nestedSites(in: ref).shown, id: \.ref) { site in
                                SiteCard(site: site, posts: posts, state: state, everything: false)
                            }
                            nested(in: ref, name: state.scope(of: .posts))
                        } else {
                            let entries = allEntries
                            if entries.isEmpty && posts.hiddenSites.isEmpty && (posts.library.snapshot?.blogSuggestions.isEmpty ?? true),
                               !state.query.isEmpty || !posts.library.catchingUp {
                                EmptyNote(text: state.query.isEmpty ? "No posts, notes or docs in your folders." : "Nothing matches.")
                            }
                            ForEach(entries) { entry in
                                switch entry {
                                case .site(let site): SiteCard(site: site, posts: posts, state: state, everything: false)
                                case .shelf(let shelf): ShelfCard(shelf: shelf, posts: posts, state: state, everything: false)
                                }
                            }
                            if state.query.isEmpty {
                                // Blogs to offer outside any project's own scope (question 150).
                                ForEach(posts.library.snapshot?.blogSuggestions ?? [], id: \.folder) { suggestion in
                                    BlogSuggestionCard(suggestion: suggestion, library: posts.library)
                                }
                                ForEach(posts.hiddenSites, id: \.ref) { site in
                                    SuggestionCard(text: .suggestion("**\(site.name)** is \(site.system.kindPhrase)"),
                                                   why: "You hid its posts. They can show here again.",
                                                   choices: [Choice(title: "Show Posts") { posts.show(site) }])
                                }
                            }
                        }
                    }
                    // Room for the focus card's glow, which the scroll view clips.
                    .padding(.vertical, 8)
                    .dragsPanelBehind()
                }
                .scrollIndicators(.never)
                .fadesWhereCutOff()
                .padding(.top, -8)
                #if DEBUG
                // --new-post opens the new-post row on the first site in view, for --snapshot.
                .task {
                    guard CommandLine.arguments.contains("--new-post"), !Self.openedNewPost,
                          let site = posts.site(named: state.scope(of: .posts)) ?? posts.shownSites.first else { return }
                    Self.openedNewPost = true
                    posts.composing = site.ref
                }
                // --post-detail opens that post's detail, for --snapshot.
                // It waits for the post to be listed, and opens it again if a
                // --scope resolved after the first scan takes its place,
                // until the detail has held for a second (10 s at most).
                .task {
                    guard let title = Self.detailTitle, !Self.detailAtLaunch else { return }
                    Self.detailAtLaunch = true
                    var held = 0
                    for _ in 0..<200 where held < 20 {
                        if let post = posts.scopeSites.lazy.flatMap(\.posts)
                            .first(where: { $0.title.localizedCaseInsensitiveCompare(title) == .orderedSame }) {
                            if state.scope(of: .posts) == post.title { held += 1 } else { held = 0; posts.enter(post, state: state) }
                        }
                        try? await Task.sleep(for: .milliseconds(50))
                    }
                }
                #endif
            }
            // The current focus leads, on a site and a post's detail too (T256).
            .pinned {
                TodaysFocus(state: state, tasks: tasks)
                if let project = state.cardProject {
                    ProjectCard(project: project, state: state, tasks: tasks)
                        .id(project)
                }
            }
            // Leaving the post's detail takes it out of the scope menu.
            .task(id: state.scope(of: .posts)) { posts.left(to: state.scope(of: .posts)) }
            .environment(\.focusPick, pick)
        }
    }

    /// A card in All: a site's posts, or a project's notes or docs.
    private enum Entry: Identifiable {
        case site(HugoSite)
        case shelf(Shelf)

        var id: RootPath {
            switch self {
            case .site(let site): site.ref
            case .shelf(let shelf): shelf.ref
            }
        }

        var name: String {
            switch self {
            case .site(let site): site.name
            case .shelf(let shelf): shelf.name
            }
        }
    }

    /// All's cards by name: the sites that show (none on Docs), and the
    /// projects with notes or docs the filter bar and search leave, quiet
    /// ones only with a draft or in a search (question 10).
    private var allEntries: [Entry] {
        let searching = !state.query.trimmingCharacters(in: .whitespaces).isEmpty
        let show = state.postsShow
        let sites = show == .docs ? [] : posts.shownSites.map(Entry.site)
        let shelves = show == .live || show == .published ? [] : posts.shelvesInAll(searching: searching)
            .filter { ShelfCard.shows($0, show: show, query: state.query) }.map(Entry.shelf)
        return (sites + shelves).sorted { ProjectInfo.nameOrder($0.name, $1.name) }
    }

    /// Sites inside the one in view, waiting for Show Posts.
    @ViewBuilder
    private func nested(in ref: RootPath, name: String) -> some View {
        if state.query.isEmpty {
            ForEach(posts.nestedSites(in: ref).offered, id: \.ref) { nested in
                // A blog here is one you made and then hid (question 150).
                SuggestionCard(text: .suggestion("**\(Self.inside(nested))** is \(nested.system.kindPhrase) inside \(name)"),
                               why: nested.system == .markdown
                                   ? "You made it a blog and hid its \(nested.posts.count) \(nested.posts.count == 1 ? "post" : "posts"). They can show here again."
                                   : "A theme's demo or a docs site, most likely, so its posts wait until you ask.",
                               choices: [Choice(title: "Show Posts") { posts.show(nested) }])
            }
            // Folders inside it that look like a blog (question 150).
            if let snapshot = posts.library.snapshot {
                ForEach(snapshot.blogSuggestions.filter { ref.contains($0.folder) }, id: \.folder) { suggestion in
                    BlogSuggestionCard(suggestion: suggestion, library: posts.library)
                }
            }
        }
    }

    private func jump(to year: String, with scroller: ScrollViewProxy) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) {
            scroller.scrollTo(SiteCard.yearID(year), anchor: .top)
        }
    }
}

/// "**notes** looks like a blog": a folder of mostly dated Markdown files,
/// offered and never assumed (question 150). Treat as Blog lists it as a
/// site, undone with ⌘Z or its Stop Treating as Blog; Not Now is kept
/// app-side, and Settings › Advanced › Hidden brings it back.
struct BlogSuggestionCard: View {
    let suggestion: BlogSuggestion
    let library: Library

    var body: some View {
        SuggestionCard(text: .suggestion("**\(Self.name(suggestion.folder, in: library.snapshot))** looks like a blog"),
                       why: Self.why(suggestion),
                       choices: [Choice(title: "Not Now") { library.dismissBlogSuggestion(suggestion.folder) },
                                 Choice(title: "Treat as Blog") { library.treatAsBlog(suggestion.folder) }])
    }

    /// The folder's own name, or its root's for the root itself; with
    /// where it sits when another card offers a folder of the same name
    /// ("**notes** in eleventy-site").
    static func name(_ folder: RootPath, in snapshot: IndexSnapshot?) -> String {
        guard !folder.path.isEmpty else { return snapshot?.roots.first { $0.id == folder.root }?.name ?? folder.root }
        let own = (folder.path as NSString).lastPathComponent
        let offered = (snapshot?.blogSuggestions ?? []) + (snapshot?.hidden.blogSuggestions ?? [])
        guard offered.contains(where: { $0.folder != folder && ($0.folder.path as NSString).lastPathComponent == own }) else { return own }
        let projects = snapshot?.projects.map(\.ref) ?? []
        let place = IndexSnapshot.deepest(projects.filter { $0 != folder }, containing: folder).flatMap { ref in
            snapshot?.projects.first { $0.ref == ref }?.project.name
        } ?? folder.path.split(separator: "/").first.map(String.init)
        return place.map { "\(own)** in **\($0)" } ?? own
    }

    static func why(_ suggestion: BlogSuggestion) -> String {
        if suggestion.astro {
            return "An Astro content collection of \(suggestion.posts) \(suggestion.posts == 1 ? "post" : "posts"), one of the site's several."
        }
        return "\(suggestion.dated) of its \(suggestion.posts) Markdown files are dated, by date: or by their names."
    }
}

/// One site's years, newest first, over its card: a click jumps to that
/// year's posts, and the year picked stays lit. Shown once a site's posts
/// span more than one year (docs/design/posts.md, Posts scope). It keeps
/// to one line: the years that don't fit fold behind a trailing "…", which
/// opens the row to its full wrap, ending in "less". Undated, last, is the
/// first to fold.
private struct YearRow: View {
    let years: [String]
    let jump: (String) -> Void
    @State private var picked: String?
    /// Folded; `--unfold` starts it open, for `--snapshot`.
    @State private var open = TaggedText.unfolds

    var body: some View {
        Group {
            if open {
                WrappingRow(spacing: 2) {
                    buttons(years)
                    YearButton(year: "less", help: "Show fewer years", current: false, action: toggle)
                }
                .transition(Motion.reveal)
            } else {
                // The most years that fit, then "…" for the rest.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 2) { buttons(years) }
                    ForEach(Array(stride(from: years.count - 1, through: 1, by: -1)), id: \.self) { shown in
                        HStack(spacing: 2) {
                            buttons(Array(years.prefix(shown)))
                            YearButton(year: "…", help: "Show \(years.count - shown) more", current: false, action: toggle)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Jump to year")
    }

    private func buttons(_ years: [String]) -> some View {
        ForEach(years, id: \.self) { year in
            YearButton(year: year, current: year == picked) {
                picked = year
                jump(year)
            }
        }
    }

    private func toggle() {
        withAnimation(Motion.open) { open.toggle() }
    }
}

private struct YearButton: View {
    let year: String
    var help: String?
    let current: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(year)
                .font(Typeface.code())
                .foregroundStyle(current || hovering ? Palette.text : Palette.dim)
                .padding(.horizontal, 4)
                .frame(minWidth: 24, minHeight: 24)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { hovering = $0 }
        .help(help ?? "Jump to \(year)")
    }
}

/// Lays its views out left to right, wrapping onto new lines as needed.
struct WrappingRow: Layout {
    var spacing: CGFloat = 0

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map { $0.reduce(0) { $0 + $1.width } + spacing * CGFloat(max($0.count - 1, 0)) }.max() ?? 0
        let height = rows.map { $0.map(\.height).max() ?? 0 }.reduce(0, +)
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var index = 0
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            let height = row.map(\.height).max() ?? 0
            for size in row {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
                index += 1
            }
            y += height
        }
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [[CGSize]] {
        var rows: [[CGSize]] = [[]]
        var used: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if !rows[rows.count - 1].isEmpty, used + spacing + size.width > width {
                rows.append([])
                used = 0
            }
            used += (rows[rows.count - 1].isEmpty ? 0 : spacing) + size.width
            rows[rows.count - 1].append(size)
        }
        return rows
    }
}

extension PostsView {
    /// A site's folder name: `fugu` for "not-a-chef/themes/fugu".
    static func folderName(_ site: HugoSite) -> String {
        site.ref.path.isEmpty ? site.name : (site.ref.path as NSString).lastPathComponent
    }

    /// A nested site's path inside its project: `exampleSite`, `tests/sites/everything`.
    static func inside(_ site: HugoSite) -> String {
        guard let outer = site.nestedIn, !outer.path.isEmpty else { return site.ref.path }
        return String(site.ref.path.dropFirst(outer.path.count + 1))
    }
}

/// One site's card. In All sites (`everything` off): drafts, then the
/// most recent published posts, with More opening the site. In its own scope: drafts,
/// then every post by year, newest first. A search shows every match.
struct SiteCard: View {
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    let everything: Bool

    var body: some View {
        let searching = !state.query.trimmingCharacters(in: .whitespaces).isEmpty
        // The filter bar's choice: drafts not yet built, live drafts (built
        // in `public/`), published posts, or all of them.
        let show = state.postsShow
        let drafts = show == .published || show == .docs ? [] : PostsController.matching(site.drafts, state.query).filter { draft in
            show == .both || (show == .live) == posts.isBuilt(draft, in: site)
        }
        let published = show == .both || show == .published ? PostsController.matching(site.published, state.query) : []
        let recent = everything || searching ? published : Array(published.prefix(PostsController.recentCount))
        GroupCard {
            SiteName(site: site, posts: posts, state: state, inScope: everything)
                .layoutPriority(1)
            // With All picked, its status and bars (panel.md, Projects is a filter).
            if state.pickName == nil, let health = posts.library.snapshot?.health[site.ref] {
                GroupStatus(health: health, plan: nil)
            } else {
                Spacer(minLength: 0)
            }
            // The header is the site's control row: Preview, then New post,
            // always rightmost, which keeps its place as the deck grows and
            // shrinks. In its own scope, its details fold out under it.
            if site.system.builds { PreviewDeck(site: site, posts: posts, asks: true) }
            AddTaskButton(group: site.name, open: posts.composing == site.ref, help: "New Post in \(site.name)") {
                withAnimation(Motion.open) { posts.toggleComposing(site) }
            }
        } lead: {
            if everything { SiteDetails(site: site, posts: posts, state: state) }
            PreviewNote(site: site, posts: posts, state: state)
        } content: {
            let composing = posts.composing == site.ref
            // Live drafts first, then drafts not yet built, as the filter
            // bar keeps them apart (docs/design/posts.md, Live drafts get
            // their own heading); a new post starts as a draft.
            let live = drafts.filter { posts.isBuilt($0, in: site) }
            let unbuilt = drafts.filter { !posts.isBuilt($0, in: site) }
            if !live.isEmpty {
                ItemSection(title: "Live drafts") {
                    ForEach(live, id: \.file) { PostRow(post: $0, site: site, posts: posts, state: state, withYear: true) }
                }
            }
            if !unbuilt.isEmpty || composing {
                ItemSection(title: "Drafts") {
                    if composing {
                        if site.system != .hugo { BlogPostRow(site: site, posts: posts) } else { NewPostRow(site: site, posts: posts, state: state) }
                    }
                    ForEach(unbuilt, id: \.file) { PostRow(post: $0, site: site, posts: posts, state: state, withYear: true) }
                }
            }
            if everything {
                ForEach(Self.years(recent), id: \.title) { year in
                    ItemSection(title: year.title) {
                        ForEach(year.posts, id: \.file) { PostRow(post: $0, site: site, posts: posts, state: state, withYear: year.posts.first?.date == nil) }
                    }
                    .id(Self.yearID(year.title))
                }
            } else if !recent.isEmpty {
                ItemSection(title: "Published") {
                    ForEach(recent, id: \.file) { PostRow(post: $0, site: site, posts: posts, state: state, withYear: true) }
                    if !searching, published.count > recent.count {
                        Button("More") { state.setScope(site.name) }
                            .help("Show all of \(site.name)'s posts")
                            .buttonStyle(.plain)
                            .font(Typeface.control())
                            .foregroundStyle(Palette.faint)
                            .padding(.leading, 30)
                            .padding(.top, 3)
                    }
                }
            }
            // A card left empty by the Show choice says so, so the site isn't lost.
            if drafts.isEmpty && recent.isEmpty && !composing {
                Text(searching ? "No matching posts."
                     : show == .drafts ? "No drafts."
                     : show == .live ? "No live drafts."
                     : show == .published ? "No published posts."
                     : show == .docs ? "No docs." : "No posts yet.")
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.faint)
            }
        }
    }

    /// A year's section, for the year row's jumps.
    static func yearID(_ year: String) -> String { "year-\(year)" }

    /// Posts by the year of their date, newest first; undated ones last.
    static func years(_ posts: [Post]) -> [(title: String, posts: [Post])] {
        var years: [(title: String, posts: [Post])] = []
        for post in posts {
            let title = post.date.map { String(Calendar.current.component(.year, from: $0)) } ?? "Undated"
            if years.last?.title == title { years[years.count - 1].posts.append(post) } else { years.append((title, [post])) }
        }
        return years
    }
}

/// The site's name on its card. In All sites a click opens the site's
/// scope; in its own scope, the live site (`baseURL`). The right-click menu
/// opens the site's folder, or hides its posts.
private struct SiteName: View {
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    let inScope: Bool
    @State private var hovering = false

    private var link: URL? { inScope ? site.baseURL : nil }
    private var clickable: Bool { !inScope || link != nil }

    var body: some View {
        Text(site.name)
            .font(Typeface.body(.semibold))
            .foregroundStyle(Palette.text)
            .lineLimit(1)
            .underline(clickable && hovering, color: Palette.faint)
            .contentShape(.rect)
            .onHover { hovering = $0 }
            .onTapGesture {
                if let link { NSWorkspace.shared.open(link) } else if !inScope { state.setScope(site.name) }
            }
            .help(link.map { "Open \($0.absoluteString)" } ?? (inScope ? "" : "Show every post"))
            .contextMenu {
                if let root = posts.library.url(of: site.ref.root) {
                    let folder = URL(filePath: posts.library.folder(of: site.ref))
                    // The same menu as the scope title's (`PostsController.siteMenu`).
                    let editor = posts.opener.resolve(folder: folder, root: root).first?.editor
                    Button(editor.map { "Open in \($0.name)" } ?? "Open") { posts.opener.open(folder: folder, root: root) }
                    OpenWithMenu(url: folder, opener: posts.opener)
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([folder]) }
                    if let url = site.baseURL {
                        Button("Open \(url.host() ?? url.absoluteString)") { NSWorkspace.shared.open(url) }
                    }
                    Divider()
                }
                Button("Hide Posts") {
                    if state.scope(of: .posts) == site.name { state.setScope(PanelState.allSites) }
                    posts.hide(site)
                }
                if site.isChosen {
                    if posts.library.snapshot?.configBlogs.contains(site.ref) == true {
                        Button("A Blog in .spacecommand.toml") {}.disabled(true)
                    } else {
                        Button("Stop Treating as Blog") {
                            if state.scope(of: .posts) == site.name { state.setScope(PanelState.allSites) }
                            posts.library.treatAsBlog(site.ref, false)
                        }
                    }
                }
            }
            .accessibilityAddTraits(clickable ? .isButton : [])
    }
}

/// One site's details, under its card's header in its own scope, open by
/// default (2026-11-24), folding to its line by hand, kept until quit.
/// Open, facts only, label and value, then Site settings… (docs/design/posts.md,
/// Site details fold out like a post's).
private struct SiteDetails: View {
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    @State private var hovering = false
    /// Show Server Details lights the Preview row for a moment.
    @State private var lit = false
    static let previewRowID = "site-preview-row"

    var body: some View {
        let open = state.infoOpen(site.ref, site: true)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Chevron()
                    .stroke(hovering ? Palette.text : Palette.dim, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    .rotationEffect(.degrees(open ? 0 : -90))
                    .frame(width: 12, height: 12)
                Text("Site info")
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 24)
            .contentShape(.rect)
            .onHover { hovering = $0 }
            .onTapGesture { withAnimation(Motion.open) { state.setInfoOpen(site.ref, site: true, !open) } }
            .accessibilityElement(children: .combine)
            .accessibilityHint(open ? "Folds the site's details" : "Shows the site's details")
            .accessibilityAddTraits(.isButton)
            // Settings › Sites › the site, at the line's right (198).
            .overlay(alignment: .trailing) {
                IconButton(symbol: "gearshape", help: "Site Settings") { state.showSiteSettings(site.ref) }
            }
            if open {
                rows
                    .padding(.leading, 20)
                    .transition(Motion.reveal)
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        // Show Server Details, or a first failed start: open, the Preview row lit (191).
        .onChange(of: state.serverDetailsAsk, initial: true) { _, ask in
            guard ask != nil, state.takeServerDetails(site.ref) else { return }
            withAnimation(Motion.open) { state.setInfoOpen(site.ref, site: true, true) }
            lit = true
            Task {
                try? await Task.sleep(for: .milliseconds(150))
                withAnimation(.easeOut(duration: 1.6)) { lit = false }
            }
        }
    }

    private var rows: some View {
        let folder = URL(filePath: posts.library.folder(of: site.ref))
        return Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 6) {
            // Paths and addresses are the controls (200, 202).
            row("Folder") {
                PathLink(title: WelcomeView.abbreviated(folder), help: "Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([folder])
                }
            }
            if let config = site.configFile {
                row("Config") {
                    PathLink(title: config, help: "Open \(config)") {
                        posts.opener.open(folder.appending(path: config), root: posts.library.url(of: site.ref.root))
                    }
                }
            }
            // Only when it isn't the system's own (201).
            if let content = Self.ownContent(site) {
                row("Content") {
                    PathLink(title: content + "/", help: "Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([folder.appending(path: content)])
                    }
                }
            }
            if let url = site.baseURL {
                row("Live") {
                    HStack(spacing: 6) {
                        Circle().fill(Palette.oak).frame(width: 7, height: 7)
                        PathLink(title: Self.host(url), help: "Open \(url.absoluteString)", mono: false) { NSWorkspace.shared.open(url) }
                    }
                }
            }
            if site.system.builds {
                row("Preview") {
                    PreviewRow(site: site, posts: posts, state: state)
                        .background {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Palette.sage.opacity(lit ? 0.22 : 0))
                                .padding(-4)
                        }
                }
                .id(Self.previewRowID)
            }
        }
        .font(Typeface.prose())
    }

    /// The content folder, when it isn't the system's default: Hugo's
    /// `content`, Hexo's `source`; the others have none of their own.
    static func ownContent(_ site: HugoSite) -> String? {
        let own = site.contentDir.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let standard = switch site.system {
        case .hugo: "content"
        case .hexo: "source"
        default: ""
        }
        return own.isEmpty || own == standard ? nil : own
    }

    /// An address as Live and Preview show it: its host, and its port when
    /// it has one ("127.0.0.1:1315"), with any path past `/`.
    static func host(_ url: URL) -> String {
        let host = (url.host() ?? url.absoluteString) + (url.port.map { ":\($0)" } ?? "")
        let path = url.path(percentEncoded: false)
        return path.isEmpty || path == "/" ? host : host + path.replacing(/\/$/, with: "")
    }

    private func row(_ label: String, @ViewBuilder value: () -> some View) -> some View {
        GridRow {
            Text(label)
                .font(Typeface.meta())
                .foregroundStyle(Palette.faint)
                .gridColumnAlignment(.leading)
            value()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A post: a Sage ring for a draft (its lower half filled when it's
/// live), a filled Oak dot once published, then its title over
/// `section (3 days ago)`, or a draft's `working_on:` note. A click opens
/// its detail, where Focus, Edit, Preview and Publish or View on site are
/// (0.162.0: the row no longer expands in place); a double-click opens it
/// in its editor. The rest is in the right-click menu.
private struct BuiltKey: Equatable {
    var modified: Date?
    /// The site's `public/` changed: a live draft may have come or gone.
    var built: Int
}

private struct PostRow: View {
    let post: Post
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    /// Off under a year heading, which already says it.
    var withYear: Bool
    @Environment(\.friendlyDate) private var dates
    @Environment(\.search) private var search
    @State private var hovering = false
    /// A draft whose page is built in `public/`.
    @State private var liveDraft = false

    var body: some View {
        let open = posts.openTasks(in: post)
        let focus = posts.isFocus(post.file)
        VStack(alignment: .leading, spacing: 4) {
            header(open: open, focus: focus)
                // Picking a focus: a draft, as its right-click's Focus.
                .picksFocus(post.isDraft && !focus ? { posts.toggleFocus(post.file) } : nil)
                .padding(.vertical, 5)
                .padding(.horizontal, 4)
                .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 7))
                .onHover { hovering = $0 }
                .task(id: BuiltKey(modified: post.modified, built: posts.builtChanges(of: site))) {
                    liveDraft = post.isDraft && posts.isBuilt(post, in: site)
                }
            if let refusal = posts.refusal, refusal.file == post.file {
                PostRefusal(text: refusal.text, posts: posts)
            }
        }
    }

    /// The mark, the title with its counts, and the note or date. A click
    /// opens the post's detail.
    private func header(open: Int, focus: Bool) -> some View {
        HStack(alignment: .top, spacing: 8) {
            PostMark(draft: post.isDraft, live: liveDraft)
                .frame(width: 18, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(post.title, marking: search)
                        .textRenderer(ChipRenderer())
                        .font(Typeface.body(.medium))
                        .foregroundStyle(Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    // A draft's open tasks, and the focus, at a glance.
                    if post.isDraft, open > 0 {
                        Count(text: "☐ \(open)", colour: Palette.dim, fill: Palette.overlay)
                            .accessibilityLabel("\(open) open \(open == 1 ? "task" : "tasks")")
                    }
                    if focus {
                        Count(text: "focus", colour: Palette.leaf, fill: Palette.leaf.opacity(0.14))
                    }
                }
                // Prose is read; metadata is scanned (docs/design/README.md).
                if let note = post.note {
                    Text(note, marking: search)
                        .textRenderer(ChipRenderer())
                        .font(Typeface.prose())
                        .foregroundStyle(Palette.dim)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let meta {
                    Text(meta, marking: search)
                        .textRenderer(ChipRenderer())
                        .font(Typeface.meta())
                        .foregroundStyle(Palette.faint)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(.rect)
        // One click opens the detail at once; a double-click's second
        // opens the editor too, leaving the detail behind it.
        .onTapGesture { posts.enter(post, state: state) }
        .simultaneousGesture(TapGesture(count: 2).onEnded { posts.open(post.file) })
        .contextMenu {
            Button(post.isDraft ? "Publish" : "Unpublish") {
                // An ask before Publish (open tasks, or the focus) is in the detail's foot.
                if post.isDraft, open > 0 || focus { posts.enter(post, state: state) }
                withAnimation(Motion.open) { posts.askToPublish(post) }
            }
            if post.isDraft {
                Button(focus ? "Remove Focus" : "Focus") { posts.toggleFocus(post.file) }
            }
            Divider()
            Button("Edit") { posts.open(post.file) }
            if site.system.builds { Button("Preview") { posts.preview(post, in: site) } }
            // When the page is built, as the detail's View on site.
            if let live = posts.liveURL(of: post, in: site) {
                Button("View on site") { NSWorkspace.shared.open(live) }
            }
            if let url = posts.url(of: post.file) {
                OpenWithMenu(url: url, opener: posts.opener)
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            }
            Divider()
            // Its title and link: the live address once published, its path while a draft.
            Button("Copy") { posts.copy(post, in: site) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(liveDraft ? "Live draft" : post.isDraft ? "Draft" : "Published"): \(post.title)")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens the post")
    }

    /// `section (date)`, for a post without a note.
    private var meta: String? {
        let date = post.date.map { dates.string(for: $0, withYear: withYear) }
        switch (post.section, date) {
        case let (section?, date?): return "\(section) (\(date))"
        case let (section?, nil): return section
        case let (nil, date?): return date
        default: return nil
        }
    }
}

private extension String {
    var nilIfBlank: String? { isEmpty ? nil : self }
}

/// "☐ 3" or "focus" beside a post's title: Typeface.meta on a soft fill.
private struct Count: View {
    let text: String
    let colour: Color
    let fill: Color

    var body: some View {
        Text(text)
            .font(Typeface.meta(.medium))
            .monospacedDigit()
            .foregroundStyle(colour)
            .padding(.horizontal, 5)
            .background(fill, in: .rect(cornerRadius: 4))
            .fixedSize()
    }
}

/// One of a post's tasks: its box ticks it, as on Tasks; its words, cut to
/// two lines, open the post at its line, with its `##` section and line
/// under them in Faint ("Show the work · line 65").
struct PostTaskLine: View {
    let task: IndexedItem
    let posts: PostsController
    /// Off under its section's heading, in the post's detail: the line only.
    var withSection = true

    var body: some View {
        let key = TaskList.Key(task)
        // Drawn in its ticked state from the tick, as every tick is.
        let task = posts.tasks.drawn(self.task)
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top, spacing: 8) {
                ItemMarker(kind: task.item.kind, done: task.item.isDone, onToggle: { posts.tasks.tickInPlace(self.task) })
                    .frame(width: 18, alignment: .leading)
                    .environment(\.refused, posts.tasks.refusal?.key == key)
                Button {
                    posts.tasks.open(task)
                } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        TaggedText(text: task.item.displayText, done: task.item.isDone, dim: task.item.isSnoozed, lineLimit: 2)
                        Text(withSection ? "\(task.item.section ?? "Top of the post") · line \(task.item.lineNumber)" : "line \(task.item.lineNumber)")
                            .font(Typeface.meta())
                            .foregroundStyle(Palette.faint)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help("Open at line \(task.item.lineNumber)")
            }
            if let refusal = posts.tasks.refusal, refusal.key == key {
                Text(refusal.text.message)
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.terracotta)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 26)
            }
        }
    }
}

/// A new task on a post, in the edit card: "New task in <post> › Top of
/// the post ▾" or a `##` section, which the task joins the end of. Return
/// adds it and closes the card, ⌘Return adds it and starts the next, Esc
/// cancels.
struct PostTaskRow: View {
    let post: Post
    let posts: PostsController
    @State private var text = ""
    @State private var placement = NewTask.PostPlacement.top
    @State private var sections: [String] = []
    @State private var refusal: RefusalText?
    @State private var focus = 0

    var body: some View {
        EditCard(action: "New task in", destination: Text("\(post.title) › \(label(placement, long: true))"),
                 choose: sections.isEmpty ? nil : { placementMenu().popUp(below: $0) },
                 note: Text(placement == .top ? "Goes at the top of the post, after its front matter." : "Goes at the end of \(label(placement, long: true))."),
                 verb: "Add Task", verbHelp: "Add Task (Return); ⌘Return adds another",
                 canSubmit: NewTask.line(text) != nil, refusal: refusal?.message,
                 cancel: { posts.addingTask = nil }, submit: { submit(again: false) },
                 field: AnyView(CardField(text: $text, placeholder: "New task", focus: focus, label: "New task in \(post.title)",
                                          onSubmit: submit, onCancel: { posts.addingTask = nil })
                     .onChange(of: text) { refusal = nil }))
            .onAppear { sections = posts.sections(of: post.file) }
    }

    private func placementMenu() -> NSMenu {
        let menu = NSMenu()
        for option in [NewTask.PostPlacement.top] + sections.map({ .section($0) }) {
            let item = ClosureMenuItem(title: label(option, long: true)) {
                placement = option
                focus += 1
            }
            item.state = option == placement ? .on : .off
            menu.addItem(item)
        }
        return menu
    }

    private func label(_ placement: NewTask.PostPlacement, long: Bool) -> String {
        switch placement {
        case .top: long ? "Top of the post" : "Top"
        case .section(let name): name
        }
    }

    private func submit(again: Bool) {
        let typed = text
        Task {
            if let refused = await posts.addTask(typed, to: post.file, at: placement) {
                refusal = refused
            } else if again {
                text = ""
            } else {
                posts.addingTask = nil
                return
            }
            focus += 1
        }
    }
}


/// The filter bar's marks, in colour: a draft is a Sage ring, not out yet,
/// as an idea's ring is; a live draft, built in `public/` but still a
/// draft, the ring with its lower half filled, part way to published; a
/// published post a filled Oak dot. The same symbols and weight as the bar,
/// so the two read as one set.
struct PostMark: View {
    let draft: Bool
    var live = false

    var body: some View {
        Image(systemName: !draft ? "circle.fill" : live ? "circle.bottomhalf.filled" : "circle")
            .font(.system(size: Typeface.scaled(12), weight: .bold))
            .foregroundStyle(draft ? Palette.sage : Palette.oak)
            .padding(.top, Typeface.scaled(2))
            .padding(.leading, 1)
    }
}

struct PostRefusal: View {
    let text: RefusalText
    let posts: PostsController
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
            if let file = text.open {
                ChoiceRow(choices: [Choice(title: "Open \((file.path as NSString).lastPathComponent)") { posts.open(file) }])
            } else if text.openSettings {
                ChoiceRow(choices: [Choice(title: "Open Settings…", help: "Open Settings › Folders") { state?.showSettingsTab(.folders) }])
            }
        }
        .padding(.leading, 30)
        .padding(.bottom, 4)
    }
}

/// Preview at the right of a site's header: one button showing the next
/// action, so the header never changes width (docs/design/posts.md, Preview
/// as start and stop). Stopped, ▶ in Dim starts it. Starting, ⏹ in Sage
/// fades about once a second, and a click cancels; running, ⏹ fades slowly
/// (about 3 s), with an Amber dot while a later edit's build is broken, and
/// a click stops it. Failed, ▶ in Terracotta tries again. The server's
/// details are the Preview row of the site's card on Posts; right-click ›
/// Show Server Details goes there.
struct PreviewDeck: View {
    let site: HugoSite
    let posts: PostsController
    /// Its ▶ may ask about the site's preview config first: where the ask
    /// has room under it (a site's card, a post's detail).
    var asks = false
    /// The page the server opens: the site's home unless a post's (a post's
    /// detail, or the focus card when the focus is a post).
    var pagePath = ""
    @Environment(\.panelState) private var panel

    var body: some View {
        let state = posts.previewState(of: site)
        PlayButton(look: PlayButton.Look(state), broken: posts.previewRebuildError(of: site) != nil, action: press)
            .contextMenu {
                Button(posts.isPreviewing(site) ? "Stop Preview" : "Start Preview", action: press)
                if case .running(let server)? = state {
                    Button("Open Site") {
                        NSWorkspace.shared.open(HugoServer.pageURL(server: server, baseURL: site.baseURL, pagePath: pagePath))
                    }
                }
                Divider()
                Button("Show Server Details", action: showDetails)
                Button("Show Log") { HugoPreview.showLog(of: site.name) }
            }
            // The first failed start in a run opens the card by itself (189).
            .onChange(of: posts.detailsOpen(site), initial: true) { _, opens in
                if opens, posts.takeDetailsOpening(site) { showDetails() }
            }
            .padding(.vertical, -6)
    }

    private func press() {
        switch posts.previewState(of: site) {
        case nil:
            posts.startPreview(site, asks: asks, pagePath: pagePath)
        case .starting?, .running?:
            posts.stopPreview(site)
        case .failed?, .missing?:
            posts.stopPreview(site)
            posts.startPreview(site, asks: asks, pagePath: pagePath)
        }
    }

    private func showDetails() {
        withAnimation(Motion.open) { panel?.showServerDetails(site: site.name, ref: site.ref) }
    }
}

/// ▶ in Dim at rest, Sage under the pointer; ⏹ in Sage, fading, while the
/// server starts or runs; ▶ in Terracotta once it has failed.
private struct PlayButton: View {
    enum Look: Equatable {
        case stopped, starting, running, failed

        init(_ state: HugoPreview.State?) {
            self = switch state {
            case nil: .stopped
            case .starting?: .starting
            case .running?: .running
            case .failed?, .missing?: .failed
            }
        }
    }

    let look: Look
    let broken: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let label = switch look {
        case .stopped: "Start Preview"
        case .starting: "Cancel Preview"
        case .running: broken ? "Stop Preview. The last change didn't build" : "Stop Preview"
        case .failed: "Preview couldn't start. Try again"
        }
        let colour = switch look {
        case .stopped: hovering ? Palette.sage : Palette.dim
        case .starting, .running: Palette.sage
        case .failed: Palette.terracotta
        }
        let stops = look == .starting || look == .running
        FadingSymbol(name: stops ? "stop.fill" : "play.fill", size: stops ? 10 : 12, colour: colour,
                     period: look == .starting ? 1 : look == .running ? 3 : nil)
            .frame(width: 24, height: 24)
            .overlay(alignment: .topTrailing) {
                if broken && look == .running {
                    Circle().fill(Palette.amber).frame(width: 6, height: 6).padding(2)
                }
            }
            .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 6))
            .contentShape(.rect)
            .onHover { hovering = $0 }
            .onTapGesture(perform: action)
            .help(label)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

/// The site card's Preview row (docs/design/posts.md, Preview as start and
/// stop; Site info, line by line, 203): one line, the dot, the address (or
/// "Not running", or "Starting…"), and Show Log as an icon at its right.
/// The command, "Own command" and the start time are the address's tooltip.
/// A broken rebuild adds its Amber line under it; a failed start, the cause
/// in Terracotta, its details, then Copy · Add as Task.
private struct PreviewRow: View {
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            switch posts.previewState(of: site) {
            case nil:
                line {
                    Circle().strokeBorder(Palette.faint, lineWidth: 1.5).frame(width: 7, height: 7)
                    Text("Not running")
                        .foregroundStyle(Palette.faint)
                        .help("Runs " + posts.previewCommand(for: site))
                }
            case .starting?:
                line {
                    // Over a clear dot, so the line's baseline is the
                    // other states' (an NSView's reads as its top, which
                    // pulled Preview's label up to Live's).
                    Circle().fill(.clear).frame(width: 7, height: 7)
                        .overlay { FadingSymbol(name: "circle.fill", size: 7, colour: Palette.sage, period: 1) }
                    Text("Starting…")
                        .foregroundStyle(Palette.text)
                        .help(tooltip(nil))
                }
            case .running(let server)?:
                let address = HugoServer.pageURL(server: server, baseURL: site.baseURL)
                line {
                    Circle().fill(Palette.sage).frame(width: 7, height: 7)
                    PathLink(title: SiteDetails.host(address), help: tooltip(address), mono: false) {
                        NSWorkspace.shared.open(address)
                    }
                }
                if let broken = posts.previewRebuildError(of: site) {
                    BrokenBuild(errors: broken, folder: posts.previewFolder(of: site))
                }
            case .failed(let report)?, .missing(let report)?:
                line {
                    Circle().fill(Palette.terracotta).frame(width: 7, height: 7)
                    Text(PreviewNote.styled(report.line))
                        .foregroundStyle(Palette.terracotta)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HugoErrorDetails(report: report, close: {}, addTask: {}, showLog: showLog,
                                 showSettings: { state.showSiteSettings(site.ref) }, openPage: { page in
                                     let path = site.ref.path.isEmpty ? page.path : site.ref.path + "/" + page.path
                                     posts.open(RootPath(root: site.ref.root, path: path), line: page.line)
                                 }, startsFull: TaggedText.unfolds, inCard: true)
                    .padding(.top, 2)
                HStack(spacing: 14) {
                    LinkButton(title: copied ? "Copied" : "Copy", help: "Copy a report with the site, command, Hugo version and errors") {
                        copy(report)
                    }
                    LinkButton(title: "Add as Task", help: "Open a new task with this line. Nothing is written until you add it.") {
                        withAnimation(Motion.open) { posts.errorTask = (site.ref, report.plainLine) }
                    }
                }
                .padding(.top, 2)
            }
        }
        .font(Typeface.prose())
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The dot, then its words, then Show Log at the right.
    private func line(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(alignment: .center, spacing: 6) {
            content()
            Spacer(minLength: 0)
            IconButton(symbol: "doc.text", help: "Show Log", action: showLog)
        }
    }

    /// The address's tooltip: what a click opens, the command as run, then
    /// "Own command" when the site has its own, and when it started.
    private func tooltip(_ address: URL?) -> String {
        let run = posts.previewRun(of: site)
        var lines = address.map { ["Open \($0.absoluteString)", ""] } ?? []
        lines.append(run?.command ?? posts.previewCommand(for: site))
        if let started = run?.started {
            let at = "started at " + started.formatted(date: .omitted, time: .shortened)
            lines.append(Preferences.shared.previewCommands[site.ref] != nil ? "Own command · " + at : "S" + at.dropFirst())
        }
        return lines.joined(separator: "\n")
    }

    private func showLog() {
        HugoPreview.showLog(of: site.name)
    }

    private func copy(_ report: HugoReport) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report.copyText(clock: report.date.formatted(date: .omitted, time: .shortened)), forType: .string)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            copied = false
        }
    }
}

/// Under the running server's address when a later edit didn't build (112),
/// in Amber: where, and that it's still serving the build before it. It goes
/// by itself once a later change builds.
private struct BrokenBuild: View {
    let errors: [String]
    let folder: String

    var body: some View {
        let problem = HugoServer.problems(in: errors.joined(separator: "\n"), folder: folder).last
        let place = problem?.place.map { "\($0). " } ?? ""
        Text(PreviewNote.styled("The last change didn't build: " + (place.isEmpty ? (problem?.text ?? "") + ". " : place)
                                + "Still serving the build before it."))
            .font(Typeface.meta())
            .foregroundStyle(Palette.amber)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }
}

/// An SF Symbol that fades between full and about 55% opacity every
/// `period` seconds, with no echo; still under Reduce Motion, and with no
/// period. A `--snapshot` draws it at full. The fade is a layer animation that runs in the window server, so
/// a running preview costs nothing between frames (a TimelineView redrew
/// SwiftUI at the display's rate and held the app near 20% CPU per deck).
private struct FadingSymbol: View {
    let name: String
    let size: CGFloat
    let colour: Color
    let period: Double?

    var body: some View {
        if period == nil {
            Image(systemName: name).font(.system(size: size)).foregroundStyle(colour)
        } else {
            FadeView(name: name, size: size, colour: colour, period: Motion.reduced ? nil : period)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

private struct FadeView: NSViewRepresentable {
    let name: String
    let size: CGFloat
    let colour: Color
    let period: Double?

    func makeNSView(context: Context) -> Symbol { Symbol() }

    func updateNSView(_ view: Symbol, context: Context) {
        view.configure(name: name, size: size, colour: colour, period: period)
    }

    final class Symbol: NSImageView {
        private var shown: (name: String, size: CGFloat)?
        private var fading: Double??
        private var colour = Color.clear

        init() {
            super.init(frame: .zero)
            wantsLayer = true
            imageScaling = .scaleNone
            imageAlignment = .alignCenter
            setContentHuggingPriority(.defaultLow, for: .horizontal)
            setContentHuggingPriority(.defaultLow, for: .vertical)
        }

        required init?(coder: NSCoder) { fatalError() }

        override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric) }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func configure(name: String, size: CGFloat, colour: Color, period: Double?) {
            self.colour = colour
            tint()
            if shown == nil || shown! != (name, size) {
                shown = (name, size)
                image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                    .withSymbolConfiguration(.init(pointSize: size, weight: .regular))
            }
            guard fading == nil || fading! != period, let layer else { return }
            fading = .some(period)
            layer.removeAnimation(forKey: "fade")
            layer.opacity = 1
            guard let period else { return }
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1
            fade.toValue = 0.55
            fade.duration = period / 2
            fade.autoreverses = true
            fade.repeatCount = .infinity
            fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            fade.isRemovedOnCompletion = false
            layer.add(fade, forKey: "fade")
        }

        override func viewDidChangeEffectiveAppearance() {
            super.viewDidChangeEffectiveAppearance()
            tint()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // A layer leaving the window loses its animation: put it back.
            let period = fading ?? nil
            fading = nil
            if let shown { configure(name: shown.name, size: shown.size, colour: colour, period: period) }
        }

        private func tint() {
            effectiveAppearance.performAsCurrentDrawingAppearance {
                contentTintColor = NSColor(colour)
            }
        }
    }
}

/// Under a site's header: the ask about its preview config, and Add as
/// Task's card from the card's Preview row. A failed start's cause lives in
/// that row (docs/design/posts.md, Preview as start and stop).
struct PreviewNote: View {
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    /// Under a site card's header; off on a project's health card, which pads its own.
    var inset = true

    var body: some View {
        Group {
            if let asking = posts.previewAsking, asking.site == site.ref {
                PreviewConfigAsk(site: site, config: asking.config, posts: posts)
            }
            if let task = posts.errorTask, task.site == site.ref {
                HugoErrorTaskCard(site: site, line: task.line, posts: posts)
            }
        }
        .font(Typeface.prose())
        .foregroundStyle(Palette.dim)
        .tint(Palette.sage)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, inset ? 12 : 0)
        .padding(.top, inset ? -4 : 0)
        .padding(.bottom, inset ? 8 : 0)
    }

    /// Whether it has anything to show: an ask or a task card.
    static func shows(_ site: HugoSite, posts: PostsController) -> Bool {
        posts.previewAsking?.site == site.ref || posts.errorTask?.site == site.ref
    }

    static let installHelp = URL(string: "https://space-command.ca/help/posts/#installing-hugo")!
    static let postsHelp = URL(string: "https://space-command.ca/help/posts/#preview")!

    /// A line with backticks marking code, in the code face at the note's size.
    static func styled(_ markdown: String) -> AttributedString {
        var note = (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
        for run in note.runs where run.inlinePresentationIntent?.contains(.code) == true {
            // The intent would draw it in the system's larger code face.
            note[run.range].inlinePresentationIntent = nil
            note[run.range].font = Typeface.code(byMeta: true)
        }
        return note
    }
}

/// "Preview with tools/hugo.preview.toml?", then Not Now · Use It.
struct PreviewConfigAsk: View {
    let site: HugoSite
    let config: String
    let posts: PostsController

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Preview with \(config)?")
                .font(Typeface.prose())
                .foregroundStyle(Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            ChoiceRow(choices: [
                Choice(title: "Not Now", action: { posts.answerPreviewConfig(use: false, for: site) },
                       help: "Preview with the command for every site"),
                Choice(title: "Use It", action: { posts.answerPreviewConfig(use: true, for: site) },
                       help: "Set this site's Preview command in Settings › Sites"),
            ])
        }
    }
}

/// Publish asking first (questions 16 and 42): a draft with tasks open, or
/// one that's the focus. A focused draft can publish as is, keeping its
/// `#focus` (question 31: it can be meant), or end its focus in the same
/// write.
struct PublishWarning: View {
    let post: Post
    let posts: PostsController
    let open: Int
    let focus: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text)
                .font(Typeface.prose())
                .foregroundStyle(Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            ChoiceRow(choices: focus
                ? [Choice(title: "Publish As Is", help: "Publish, keeping its #focus") { done(); posts.publish(post) },
                   Choice(title: "Cancel") { done() },
                   Choice(title: "Publish and End Focus") { done(); posts.publishEndingFocus(post) }]
                : [Choice(title: "Cancel") { done() },
                   Choice(title: "Publish Anyway", help: "Publish with its tasks still open") { done(); posts.publish(post) }])
        }
    }

    /// "3 tasks still open in this post. Its title has #focus."
    private var text: String {
        [open > 0 ? "\(open) \(open == 1 ? "task" : "tasks") still open in this post." : nil,
         focus ? (post.titleFocus ? "Its title has #focus." : "This post is the focus.") : nil]
            .compactMap(\.self).joined(separator: " ")
    }

    private func done() { posts.publishAsking = nil }
}
