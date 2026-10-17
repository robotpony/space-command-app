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
    /// The post expanded in place, by a single click.
    var expanded: RootPath?

    /// The most recent posts each site shows in All sites.
    static let recentCount = 3
    private static let shownKey = "posts.sites"
    private static let hiddenKey = "posts.hidden"
    /// Cleared by `--reset-all`, with the folders.
    static let keys = [shownKey, hiddenKey]

    #if DEBUG
    /// `--show-posts`: every site's posts show, without saving that.
    private static let showsAll = CommandLine.arguments.contains("--show-posts")
    #endif

    init(library: Library, opener: Opener) {
        self.library = library
        self.opener = opener
        shown = Set(UserDefaults.app.stringArray(forKey: Self.shownKey) ?? [])
        hidden = Set(UserDefaults.app.stringArray(forKey: Self.hiddenKey) ?? [])
    }

    /// Every site the index found, by name.
    var sites: [HugoSite] {
        (library.snapshot?.sites ?? []).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func isShown(_ site: HugoSite) -> Bool {
        #if DEBUG
        if Self.showsAll { return true }
        #endif
        let folder = library.folder(of: site.ref)
        return site.nestedIn == nil ? !hidden.contains(folder) : shown.contains(folder)
    }

    var shownSites: [HugoSite] { sites.filter(isShown) }
    var offeredSites: [HugoSite] { sites.filter { !isShown($0) } }

    /// The scope menu's sites, after All sites.
    var scopeNames: [String] { shownSites.map(\.name) }

    func site(named name: String) -> HugoSite? {
        shownSites.first { $0.name == name }
    }

    func show(_ site: HugoSite) {
        let folder = library.folder(of: site.ref)
        if site.nestedIn == nil { hidden.remove(folder) } else { shown.insert(folder) }
    }

    /// Hide Posts: the site goes back to being offered.
    func hide(_ site: HugoSite) {
        let folder = library.folder(of: site.ref)
        if site.nestedIn == nil { hidden.insert(folder) } else { shown.remove(folder) }
    }

    func leave() {
        refusal = nil
        expanded = nil
    }

    /// A single click shows the post in place, or puts it away.
    func toggle(_ post: Post) {
        refusal = nil
        expanded = expanded == post.file ? nil : post.file
    }

    /// The post's opening paragraph, read when it's expanded.
    func intro(of post: Post) -> String? {
        guard let url = url(of: post.file), let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8) else { return nil }
        return HugoContent.intro(of: text)
    }

    /// The right-click menu on a site scope's name: open its folder, or
    /// hide its posts, which goes back to All sites.
    func siteMenu(scope name: String, state: PanelState) -> NSMenu? {
        guard let site = site(named: name), let root = library.url(of: site.ref.root) else { return nil }
        let folder = URL(filePath: library.folder(of: site.ref))
        let menu = NSMenu()
        let editor = opener.resolve(folder: folder, root: root).first?.editor
        menu.addItem(ClosureMenuItem(title: editor.map { "Open in \($0.name)" } ?? "Open") { [opener] in
            opener.open(folder: folder, root: root)
        })
        menu.addItem(ClosureMenuItem(title: "Show in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([folder])
        })
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "Hide Posts") { [weak self, state] in
            state.setScope(PanelState.allSites)
            self?.hide(site)
        })
        return menu
    }

    // MARK: Posts

    func open(_ file: RootPath) {
        opener.open(file)
    }

    func url(of file: RootPath) -> URL? {
        library.url(of: file.root).map { $0.appending(path: file.path) }
    }

    func publish(_ post: Post) {
        perform(post.isDraft ? "Publish" : "Unpublish", post.file, post.isDraft ? .publish : .unpublish)
    }

    /// ⌘Z. A refusal shows on the row of the file it would have changed,
    /// when one is in view; otherwise it beeps. `undid` follows an undo
    /// that worked, which may have been a task's.
    func undo(visible: [Post], undid: @escaping () -> Void) {
        refusal = nil
        Task {
            guard let refused = await library.undoLast() else { return undid() }
            let file: RootPath? = switch refused {
            case .changedSince(let file), .missing(let file), .evicted(let file), .unreadable(let file),
                 .changedDuringWrite(let file): file
            default: nil
            }
            guard let file, visible.contains(where: { $0.file == file }),
                  let text = RefusalText(refused, rootName: rootName) else { return NSSound.beep() }
            refusal = (file, text)
        }
    }

    private func perform(_ label: String, _ file: RootPath, _ kind: FileChange.Kind) {
        refusal = nil
        Task {
            guard let refused = await library.perform(label, [FileChange(file, kind)]) else { return }
            if let text = RefusalText(refused, rootName: rootName) { refusal = (file, text) }
        }
    }

    private func rootName(_ id: RootID) -> String? {
        library.roots.first { $0.id == id }.map { ($0.info.url.path as NSString).abbreviatingWithTildeInPath }
    }

    // MARK: What's in view

    /// The posts a search leaves: by title, section or note.
    static func matching(_ posts: [Post], _ query: String) -> [Post] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return posts }
        return posts.filter { post in
            [post.title, post.section, post.note].contains { $0?.localizedStandardContains(query) == true }
        }
    }

    /// Every row the view shows, for placing an undo's refusal.
    func visiblePosts(scope: String, query: String) -> [Post] {
        if let site = site(named: scope) { return Self.matching(site.posts, query) }
        return shownSites.flatMap { site in
            query.isEmpty ? site.drafts + site.published.prefix(Self.recentCount) : Self.matching(site.posts, query)
        }
    }
}

/// The Posts tab: today's focus, then each site you've turned on (All
/// sites: drafts and the most recent; one site: drafts, then by year),
/// then the sites on offer.
struct PostsView: View {
    let state: PanelState
    let posts: PostsController
    let tasks: TasksController

    var body: some View {
        let library = posts.library
        if library.roots.isEmpty, library.adding.isEmpty {
            EmptyNote(text: "Add a folder to see its posts.", action: ("Open Settings…", state.showSettings))
        } else if library.snapshot == nil {
            EmptyNote(text: "Reading your folders…")
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // A site is a project: its scope leads with the project's focus.
                    TodaysFocus(state: state, tasks: tasks, project: posts.site(named: state.scope(of: .posts))?.ref)
                    if let site = posts.site(named: state.scope(of: .posts)) {
                        SiteCard(site: site, posts: posts, state: state, everything: true)
                    } else {
                        if posts.sites.isEmpty {
                            EmptyNote(text: "No Hugo sites in your folders.")
                        }
                        ForEach(posts.shownSites, id: \.ref) { site in
                            SiteCard(site: site, posts: posts, state: state, everything: false)
                        }
                        if state.query.isEmpty {
                            // Hidden sites one by one; nested ones together, by
                            // the project they're in, so theme demos stay quiet.
                            ForEach(posts.offeredSites.filter { $0.nestedIn == nil }, id: \.ref) { site in
                                SuggestionCard(text: .suggestion("**\(site.name)** is a Hugo site"),
                                               why: "You hid its posts. They can show here again.",
                                               choices: [Choice(title: "Show Posts") { posts.show(site) }])
                            }
                            ForEach(Self.nested(posts.offeredSites) { posts.library.url(of: $0)?.lastPathComponent }, id: \.outer) { group in
                                NestedSitesCard(outer: group.name, sites: group.sites, posts: posts)
                            }
                        }
                    }
                }
                // Room for the focus card's glow, which the scroll view clips.
                .padding(.vertical, 8)
            }
            .scrollIndicators(.never)
            .fadesWhereCutOff()
            .padding(.top, -8)
        }
    }
}

extension PostsView {
    /// Nested sites not shown, by the project they're in.
    /// `rootName` names a project that's a granted folder itself.
    static func nested(_ sites: [HugoSite], rootName: (RootID) -> String?) -> [(outer: RootPath, name: String, sites: [HugoSite])] {
        let byOuter = Dictionary(grouping: sites.filter { $0.nestedIn != nil }) { $0.nestedIn! }
        return byOuter.keys.sorted().map { outer in
            let name = outer.path.isEmpty ? rootName(outer.root) ?? "This folder" : (outer.path as NSString).lastPathComponent
            return (outer, name, byOuter[outer] ?? [])
        }
    }
}

/// Hugo sites inside a project (a theme's demo, a docs site), offered
/// together on one dashed card. A click lists them, each with Show Posts.
private struct NestedSitesCard: View {
    let outer: String
    let sites: [HugoSite]
    let posts: PostsController
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(AttributedString.suggestion(sites.count == 1
                ? "**\(outer)** has a Hugo site inside it"
                : "**\(outer)** has \(sites.count) Hugo sites inside it"))
                .font(Typeface.ui(12))
                .foregroundStyle(Palette.dim)
            if open {
                Text("A theme's demo or a docs site, most likely, so their posts wait until you ask.")
                    .font(Typeface.ui(11))
                    .foregroundStyle(Palette.faint)
                ForEach(sites, id: \.ref) { site in
                    HStack(spacing: 8) {
                        Text(Self.inside(site))
                            .font(Typeface.mono(11))
                            .foregroundStyle(Palette.dim)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 8)
                        Button("Show Posts") { posts.show(site) }
                            .buttonStyle(.plain)
                            .font(Typeface.ui(11, weight: .semibold))
                            .foregroundStyle(Palette.sage)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            DashedCard(radius: 12)
                .stroke(Palette.sage.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
        .contentShape(.rect)
        .onTapGesture { withAnimation(.snappy(duration: 0.2)) { open.toggle() } }
    }

    /// The site's path inside the project: `themes/fugu/exampleSite`.
    static func inside(_ site: HugoSite) -> String {
        guard let outer = site.nestedIn, !outer.path.isEmpty else { return site.ref.path }
        return String(site.ref.path.dropFirst(outer.path.count + 1))
    }
}

/// One site's card. In All sites (`everything` off): drafts, then the
/// most recent posts, with More opening the site. In its own scope: drafts,
/// then every post by year, newest first. A search shows every match.
private struct SiteCard: View {
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    let everything: Bool
    @State private var showsInfo = false

    var body: some View {
        let searching = !state.query.trimmingCharacters(in: .whitespaces).isEmpty
        let drafts = PostsController.matching(site.drafts, state.query)
        let published = PostsController.matching(site.published, state.query)
        let recent = everything || searching ? published : Array(published.prefix(PostsController.recentCount))
        GroupCard {
            SiteName(site: site, posts: posts, state: state, inScope: everything)
            Spacer(minLength: 0)
            // One site's header is its control row; Preview and + join it later.
            if everything {
                InfoButton(label: "Site Info") { showsInfo = true }
                    .padding(.top, 5)
                    .padding(.vertical, -6)
                    .popover(isPresented: $showsInfo, arrowEdge: .bottom) {
                        SiteInfoView(site: site, posts: posts)
                    }
            }
        } content: {
            if !drafts.isEmpty {
                ItemSection(title: "Drafts") {
                    ForEach(drafts, id: \.file) { PostRow(post: $0, posts: posts, withYear: true) }
                }
            }
            if everything {
                ForEach(Self.years(recent), id: \.title) { year in
                    ItemSection(title: year.title) {
                        ForEach(year.posts, id: \.file) { PostRow(post: $0, posts: posts, withYear: year.posts.first?.date == nil) }
                    }
                }
            } else if !recent.isEmpty {
                ItemSection(title: "Recent") {
                    ForEach(recent, id: \.file) { PostRow(post: $0, posts: posts, withYear: true) }
                    if !searching, published.count > recent.count {
                        Button("More") { state.setScope(site.name) }
                            .buttonStyle(.plain)
                            .font(Typeface.ui(11))
                            .foregroundStyle(Palette.faint)
                            .padding(.leading, 30)
                            .padding(.top, 3)
                    }
                }
            }
            if drafts.isEmpty && recent.isEmpty {
                Text(searching ? "No matching posts." : "No posts yet.")
                    .font(Typeface.ui(12))
                    .foregroundStyle(Palette.faint)
            }
        }
    }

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
            .font(Typeface.ui(13, weight: .semibold))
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
                    Button("Open") { posts.opener.open(folder: folder, root: root) }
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
            }
            .accessibilityAddTraits(clickable ? .isButton : [])
    }
}

/// Site Info: what you need once about a site, not daily.
private struct SiteInfoView: View {
    let site: HugoSite
    let posts: PostsController

    var body: some View {
        let folder = posts.library.folder(of: site.ref)
        VStack(alignment: .leading, spacing: 10) {
            row("Folder") {
                Button((folder as NSString).abbreviatingWithTildeInPath) {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: folder)])
                }
                .buttonStyle(.plain)
                .font(Typeface.mono(11.5))
                .help("Show in Finder")
            }
            if let config = site.configFile {
                row("Config") {
                    Button(config) {
                        posts.opener.open(URL(filePath: folder).appending(path: config),
                                          root: posts.library.url(of: site.ref.root))
                    }
                    .buttonStyle(.plain)
                    .font(Typeface.mono(11.5))
                    .help("Open \(config)")
                }
            }
            row("Content") {
                Text(site.contentDir + "/").font(Typeface.mono(11.5))
            }
            if let url = site.baseURL {
                row("Live") {
                    Button(url.absoluteString) { NSWorkspace.shared.open(url) }
                        .buttonStyle(.plain)
                        .foregroundStyle(Palette.sage)
                }
            }
            row("Recent", context: "In All sites, after the drafts.") {
                Text("\(PostsController.recentCount) posts")
            }
        }
        .font(Typeface.ui(12))
        .foregroundStyle(Palette.text)
        .padding(14)
        .frame(width: 300, alignment: .leading)
    }

    private func row(_ label: String, context: String? = nil, @ViewBuilder value: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .foregroundStyle(Palette.dim)
                .frame(width: 64, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                value()
                if let context {
                    Text(context)
                        .font(Typeface.ui(10.5))
                        .foregroundStyle(Palette.faint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// A post: a Sage dot for a draft, Oak once published, then its title over
/// `section (3 days ago)`, or a draft's `working_on:` note. A click shows
/// the post in place: its intro, the full note, the full date and its path,
/// with Open, and Publish on a draft. A double-click opens it in its editor.
/// Unpublish is in the right-click menu.
private struct PostRow: View {
    let post: Post
    let posts: PostsController
    /// Off under a year heading, which already says it.
    var withYear: Bool
    @Environment(\.friendlyDate) private var dates
    @State private var hovering = false
    @State private var intro: String?

    private var expanded: Bool { posts.expanded == post.file }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 8) {
                Circle()
                    .fill(post.isDraft ? Palette.sage : Palette.oak)
                    .frame(width: 9, height: 9)
                    .padding(.top, 4)
                    .padding(.leading, 3)
                    .frame(width: 18, alignment: .leading)
                VStack(alignment: .leading, spacing: 1) {
                    Text(post.title)
                        .font(Typeface.ui(13, weight: .medium))
                        .foregroundStyle(Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    // Prose is read; metadata is scanned (docs/design/README.md).
                    if let note = post.note {
                        Text(note)
                            .font(Typeface.ui(12))
                            .foregroundStyle(Palette.dim)
                            .lineLimit(expanded ? nil : 2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if expanded {
                        details
                            .padding(.top, 4)
                            .transition(.opacity)
                    } else if post.note == nil, let meta {
                        Text(meta)
                            .font(Typeface.ui(10.5))
                            .foregroundStyle(Palette.faint)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 4)
            .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 7))
            .contentShape(.rect)
            .onHover { hovering = $0 }
            // The first click of a double-click shows the post for a moment
            // and the second puts it away, as it opens (docs/design/tasks.md).
            .onTapGesture { withAnimation(.snappy(duration: 0.2)) { posts.toggle(post) } }
            .simultaneousGesture(TapGesture(count: 2).onEnded { posts.open(post.file) })
            .task(id: expanded) { if expanded { intro = posts.intro(of: post) } }
            .contextMenu {
                Button(post.isDraft ? "Publish" : "Unpublish") { posts.publish(post) }
                Divider()
                Button("Open") { posts.open(post.file) }
                if let url = posts.url(of: post.file) {
                    OpenWithMenu(url: url, opener: posts.opener)
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(post.isDraft ? "Draft" : "Published"): \(post.title)")
            .accessibilityAddTraits(.isButton)
            if let refusal = posts.refusal, refusal.file == post.file {
                PostRefusal(text: refusal.text, posts: posts)
            }
        }
    }

    /// The expanded post: its intro, then the section and full date, then
    /// its path, then the choices.
    private var details: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let intro {
                Text(intro)
                    .font(Typeface.ui(12))
                    .italic()
                    .foregroundStyle(Palette.dim)
                    .lineLimit(6)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let date = post.date.map { dates.absolute($0) }
            if let line = [post.section, date].compactMap(\.self).joined(separator: " · ").nilIfBlank {
                Text(line)
                    .font(Typeface.ui(10.5))
                    .foregroundStyle(Palette.faint)
                    .monospacedDigit()
            }
            Text(post.file.path)
                .font(Typeface.mono(10.5))
                .foregroundStyle(Palette.faint)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            ChoiceRow(choices: [Choice(title: "Open") { posts.open(post.file) }]
                + (post.isDraft ? [Choice(title: "Publish") { posts.publish(post) }] : []))
                .padding(.top, 2)
        }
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

private struct PostRefusal: View {
    let text: RefusalText
    let posts: PostsController

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text.message)
                .font(Typeface.ui(11.5))
                .foregroundStyle(Palette.terracotta)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = text.detail {
                Text(detail).font(Typeface.ui(10.5)).foregroundStyle(Palette.dim)
            }
            if let file = text.open {
                ChoiceRow(choices: [Choice(title: "Open \((file.path as NSString).lastPathComponent)") { posts.open(file) }])
            }
        }
        .padding(.leading, 30)
        .padding(.bottom, 4)
    }
}
