import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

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
struct YearRow: View {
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

struct YearButton: View {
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
