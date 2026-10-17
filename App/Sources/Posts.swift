import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// The Posts tab's actions and the sites you've turned on. Every Hugo site
/// the index finds is offered ("Show Posts"); none shows posts until you
/// say so, so theme and demo repos stay quiet. Publish and Unpublish go
/// through the Writer.
@MainActor @Observable
final class PostsController {
    let library: Library
    let opener: Opener

    /// Sites whose posts show, by folder path. Kept across launches, and
    /// by Reset Panel State…: it's your say, not panel state.
    private(set) var shown: Set<String> {
        didSet { UserDefaults.app.set(shown.sorted(), forKey: Self.shownKey) }
    }
    /// One refusal at a time, on its post's row; cleared by the next action.
    private(set) var refusal: (file: RootPath, text: RefusalText)?

    /// The most recent posts each site shows in All sites.
    static let recentCount = 3
    private static let shownKey = "posts.sites"
    /// Cleared by `--reset-all`, with the folders.
    static let keys = [shownKey]

    #if DEBUG
    /// `--show-posts`: every site's posts show, without saving that.
    private static let showsAll = CommandLine.arguments.contains("--show-posts")
    #endif

    init(library: Library, opener: Opener) {
        self.library = library
        self.opener = opener
        shown = Set(UserDefaults.app.stringArray(forKey: Self.shownKey) ?? [])
    }

    /// Every site the index found, by name.
    var sites: [HugoSite] {
        (library.snapshot?.sites ?? []).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func isShown(_ site: HugoSite) -> Bool {
        #if DEBUG
        if Self.showsAll { return true }
        #endif
        return shown.contains(library.folder(of: site.ref))
    }

    var shownSites: [HugoSite] { sites.filter(isShown) }
    var offeredSites: [HugoSite] { sites.filter { !isShown($0) } }

    /// The scope menu's sites, after All sites.
    var scopeNames: [String] { shownSites.map(\.name) }

    func site(named name: String) -> HugoSite? {
        shownSites.first { $0.name == name }
    }

    func show(_ site: HugoSite) {
        shown.insert(library.folder(of: site.ref))
    }

    /// Hide Posts: the site goes back to being offered.
    func hide(_ site: HugoSite) {
        shown.remove(library.folder(of: site.ref))
    }

    func leave() {
        refusal = nil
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
                            ForEach(posts.offeredSites, id: \.ref) { site in
                                SuggestionCard(text: .suggestion("**\(site.name)** is a Hugo site"),
                                               why: "Its drafts and recent posts can show here.",
                                               choices: [Choice(title: "Show Posts") { posts.show(site) }])
                            }
                        }
                    }
                }
                // Room for the focus card's glow, which the scroll view clips.
                .padding(.vertical, 8)
            }
            .scrollIndicators(.never)
            .padding(.top, -8)
        }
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

    var body: some View {
        let searching = !state.query.trimmingCharacters(in: .whitespaces).isEmpty
        let drafts = PostsController.matching(site.drafts, state.query)
        let published = PostsController.matching(site.published, state.query)
        let recent = everything || searching ? published : Array(published.prefix(PostsController.recentCount))
        GroupCard {
            SiteName(site: site, posts: posts, state: state, opens: !everything)
            Spacer(minLength: 0)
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

/// The site's name on its card: in All sites, a click opens the site's
/// scope. The right-click menu opens the site's folder, or hides its posts.
private struct SiteName: View {
    let site: HugoSite
    let posts: PostsController
    let state: PanelState
    let opens: Bool
    @State private var hovering = false

    var body: some View {
        Text(site.name)
            .font(Typeface.ui(13, weight: .semibold))
            .foregroundStyle(Palette.text)
            .lineLimit(1)
            .underline(opens && hovering, color: Palette.faint)
            .contentShape(.rect)
            .onHover { hovering = $0 }
            .onTapGesture { if opens { state.setScope(site.name) } }
            .contextMenu {
                if let root = posts.library.url(of: site.ref.root) {
                    let folder = URL(filePath: posts.library.folder(of: site.ref))
                    Button("Open") { posts.opener.open(folder: folder, root: root) }
                    OpenWithMenu(url: folder, opener: posts.opener)
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([folder]) }
                    Divider()
                }
                Button("Hide Posts") {
                    if state.scope(of: .posts) == site.name { state.setScope(PanelState.allSites) }
                    posts.hide(site)
                }
            }
            .accessibilityAddTraits(opens ? .isButton : [])
    }
}

/// A post: a Sage dot for a draft, Oak once published, then its title over
/// `section (3 days ago)`, or a draft's `working_on:` note. A click opens
/// it in its editor; Publish and Unpublish are in the right-click menu.
private struct PostRow: View {
    let post: Post
    let posts: PostsController
    /// Off under a year heading, which already says it.
    var withYear: Bool
    @Environment(\.friendlyDate) private var dates
    @State private var hovering = false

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
                            .fixedSize(horizontal: false, vertical: true)
                    } else if let meta {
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
            .onTapGesture { posts.open(post.file) }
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
