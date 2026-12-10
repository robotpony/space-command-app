import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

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
struct SiteName: View {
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
struct SiteDetails: View {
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
