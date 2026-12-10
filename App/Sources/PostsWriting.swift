import AppKit
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

/// A project's writing beyond a site's posts: a vault's notes, or a repo's
/// docs (docs/design/panel.md, A project picker, and Projects as a tab,
/// questions 48 and 65–66). Named as Tasks names the project.
struct Shelf: Identifiable {
    let ref: RootPath
    let name: String
    /// Most recently changed first.
    let docs: [WrittenDoc]
    var id: RootPath { ref }

    /// Notes or docs, for its headings and empty lines.
    var noun: String { docs.first?.kind == .doc ? "docs" : "notes" }
}

extension PostsController {
    // MARK: Notes and docs

    /// The project's notes or docs; nil when it has none.
    func shelf(_ ref: RootPath) -> Shelf? {
        guard let snapshot = library.snapshot, let name = tasks.scopeName(.project(ref)) else { return nil }
        let docs = Writing.docs(in: ref, of: snapshot)
        return docs.isEmpty ? nil : Shelf(ref: ref, name: name, docs: docs)
    }

    /// Every project with notes or docs, named as on Tasks.
    var shelves: [Shelf] {
        guard let snapshot = library.snapshot else { return [] }
        return TaskList.scopes(in: snapshot).compactMap { entry in
            guard case .project(let ref) = entry.scope else { return nil }
            let docs = Writing.docs(in: ref, of: snapshot)
            return docs.isEmpty ? nil : Shelf(ref: ref, name: entry.name, docs: docs)
        }
    }

    /// A project that isn't a site, by its Tasks name.
    func project(named name: String) -> RootPath? {
        guard site(named: name) == nil, case .project(let ref)? = tasks.scope(named: name) else { return nil }
        return ref
    }

    /// Sites inside a project that aren't projects themselves, which show
    /// on Posts inside it (question 53): those turned on, and those offered.
    func nestedSites(in ref: RootPath) -> (shown: [HugoSite], offered: [HugoSite]) {
        let inside = sites.filter { $0.nestedIn == ref && !$0.posts.isEmpty }
        return (inside.filter(isShown), inside.filter { !isShown($0) })
    }

    /// Posts' scope for a picked project: its site's, or its own name when
    /// it has notes, docs or sites inside it; nil when it has nothing.
    func scopeName(of ref: RootPath) -> String? {
        if let site = scopeSites.first(where: { $0.ref == ref }) { return site.name }
        if sites.contains(where: { $0.ref == ref }) { return nil }
        let nested = nestedSites(in: ref)
        guard shelf(ref) != nil || !nested.shown.isEmpty || !nested.offered.isEmpty else { return nil }
        return tasks.scopeName(.project(ref))
    }

    /// All's shelves: a quiet project's show only once it has a draft, or
    /// in a search (question 10 of 2026-10-28).
    func shelvesInAll(searching: Bool) -> [Shelf] {
        let quiet = tasks.quietProjects
        return shelves.filter { searching || !quiet.contains($0.ref) || $0.docs.contains(where: \.isDraft) }
    }

    /// The docs a search leaves: each word in the title or note.
    static func matching(_ docs: [WrittenDoc], _ query: String) -> [WrittenDoc] {
        let search = SearchQuery(query)
        guard !search.isEmpty else { return docs }
        return docs.filter { search.matches([$0.title, $0.note].compactMap(\.self)) }
    }

    /// Copy: the file's path, filed under its project.
    func copy(_ doc: WrittenDoc, in shelf: Shelf) {
        let path = url(of: doc.file).map(WelcomeView.abbreviated) ?? doc.file.path
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(CopyText.filed(path, in: shelf.name), forType: .string)
    }
}

/// One project's notes or docs. In All (`everything` off): its drafts,
/// then the three changed last, with More picking the project. Picked:
/// drafts, then every one by the year it last changed. A search shows
/// every match. The filter bar's Docs shows those that aren't drafts,
/// Drafts the drafts; Live and Published are a site's.
struct ShelfCard: View {
    let shelf: Shelf
    let posts: PostsController
    let state: PanelState
    let everything: Bool

    var body: some View {
        let searching = !state.query.trimmingCharacters(in: .whitespaces).isEmpty
        let (drafts, others) = Self.split(shelf, show: state.postsShow, query: state.query)
        let recent = everything || searching ? others : Array(others.prefix(PostsController.recentCount))
        GroupCard {
            ShelfName(shelf: shelf, posts: posts, state: state, inScope: everything)
            // With All picked, its status and bars (panel.md, Projects is a filter).
            if state.pickName == nil, let health = posts.library.snapshot?.health[shelf.ref] {
                GroupStatus(health: health, plan: nil)
            } else {
                Spacer(minLength: 0)
            }
        } content: {
            if !drafts.isEmpty {
                ItemSection(title: "Drafts") {
                    ForEach(drafts, id: \.file) { DocRow(doc: $0, shelf: shelf, posts: posts, withYear: true) }
                }
            }
            if everything && !searching {
                ForEach(Self.years(recent), id: \.title) { year in
                    ItemSection(title: year.title) {
                        ForEach(year.docs, id: \.file) { DocRow(doc: $0, shelf: shelf, posts: posts, withYear: false) }
                    }
                    .id(SiteCard.yearID(year.title))
                }
            } else if !recent.isEmpty {
                ItemSection(title: shelf.noun.capitalized) {
                    ForEach(recent, id: \.file) { DocRow(doc: $0, shelf: shelf, posts: posts, withYear: true) }
                    if !searching, others.count > recent.count {
                        Button("More") { state.setScope(shelf.name) }
                            .help("Show all of \(shelf.name)")
                            .buttonStyle(.plain)
                            .font(Typeface.control())
                            .foregroundStyle(Palette.faint)
                            .padding(.leading, 30)
                            .padding(.top, 3)
                    }
                }
            }
            if drafts.isEmpty && recent.isEmpty {
                Text(searching ? "No matching \(shelf.noun)." : state.postsShow == .drafts ? "No drafts." : "No \(shelf.noun).")
                    .font(Typeface.prose())
                    .foregroundStyle(Palette.faint)
            }
        }
    }

    /// The drafts and the rest the filter bar and search leave.
    static func split(_ shelf: Shelf, show: PanelState.PostsShow, query: String) -> (drafts: [WrittenDoc], others: [WrittenDoc]) {
        let docs = PostsController.matching(shelf.docs, query)
        let drafts = show == .both || show == .drafts ? docs.filter(\.isDraft) : []
        let others = show == .both || show == .docs ? docs.filter { !$0.isDraft } : []
        return (drafts, others)
    }

    /// Whether the filter bar and search leave it anything, for All.
    static func shows(_ shelf: Shelf, show: PanelState.PostsShow, query: String) -> Bool {
        let (drafts, others) = split(shelf, show: show, query: query)
        return !drafts.isEmpty || !others.isEmpty
    }

    /// By the year each last changed, newest first.
    static func years(_ docs: [WrittenDoc]) -> [(title: String, docs: [WrittenDoc])] {
        var years: [(title: String, docs: [WrittenDoc])] = []
        for doc in docs {
            let title = String(Calendar.current.component(.year, from: doc.modified))
            if years.last?.title == title { years[years.count - 1].docs.append(doc) } else { years.append((title, [doc])) }
        }
        return years
    }
}

/// The project's name on its card. In All a click picks it; the
/// right-click menu is the project's, as the title's is.
private struct ShelfName: View {
    let shelf: Shelf
    let posts: PostsController
    let state: PanelState
    let inScope: Bool
    @State private var hovering = false

    var body: some View {
        Text(shelf.name)
            .font(Typeface.body(.semibold))
            .foregroundStyle(Palette.text)
            .lineLimit(1)
            .underline(!inScope && hovering, color: Palette.faint)
            // The menu is an NSMenu, so the click and the menu are AppKit's.
            .overlay(ClickTarget(toolTip: inScope ? nil : "Show every one", onHover: { hovering = $0 },
                                 contextMenu: { [posts, shelf] in posts.tasks.projectMenu(scope: shelf.name) }) { _ in
                if !inScope { state.setScope(shelf.name) }
            })
            .accessibilityAddTraits(inScope ? [] : .isButton)
            .accessibilityAction { if !inScope { state.setScope(shelf.name) } }
    }
}

/// A note or a doc: a draft's Sage ring, or a page, then its title (a
/// doc's path, in code type) over a draft's `working_on:` or when it last
/// changed, and "may be out of date" when the doc-drift check flags it. A click opens
/// it in its editor (question 7 of 2026-10-28).
private struct DocRow: View {
    let doc: WrittenDoc
    let shelf: Shelf
    let posts: PostsController
    /// Off under a year heading, which already says it.
    var withYear: Bool
    @Environment(\.friendlyDate) private var dates
    @Environment(\.search) private var search
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: doc.isDraft ? "circle" : "doc")
                .font(.system(size: Typeface.scaled(12), weight: doc.isDraft ? .bold : .medium))
                .foregroundStyle(doc.isDraft ? Palette.sage : Palette.dim)
                .padding(.top, Typeface.scaled(2))
                .padding(.leading, 1)
                .frame(width: 18, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(doc.title, marking: search)
                    .textRenderer(ChipRenderer())
                    .font(doc.kind == .doc ? Typeface.code() : Typeface.body(.medium))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let note = doc.note {
                    Text(note, marking: search)
                        .textRenderer(ChipRenderer())
                        .font(Typeface.prose())
                        .foregroundStyle(Palette.dim)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    HStack(spacing: 6) {
                        Text(dates.string(for: doc.modified, withYear: withYear))
                            .foregroundStyle(Palette.faint)
                        if let reviewed = doc.behind {
                            Text("may be out of date · reviewed \(dates.string(for: reviewed))")
                                .foregroundStyle(Palette.amber)
                        }
                    }
                    .font(Typeface.meta())
                    .monospacedDigit()
                    .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 4)
        .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 7))
        .onHover { hovering = $0 }
        .contentShape(.rect)
        .onTapGesture { posts.open(doc.file) }
        .contextMenu {
            Button("Open") { posts.open(doc.file) }
            if let url = posts.url(of: doc.file) {
                OpenWithMenu(url: url, opener: posts.opener)
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            }
            Divider()
            Button("Copy") { posts.copy(doc, in: shelf) }
            // By hand, for a folder of posts the suggestion doesn't offer (question 150).
            if doc.kind == .note, let folder = doc.file.blogFolder {
                Divider()
                Button("Treat “\(BlogSuggestionCard.name(folder, in: posts.library.snapshot))” as Blog") {
                    posts.library.treatAsBlog(folder)
                }
            }
        }
        .help("Open \(doc.title)")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(doc.isDraft ? "Draft" : doc.kind == .doc ? "Doc" : "Note"): \(doc.title)\(doc.behind != nil ? ", may be out of date" : "")")
        .accessibilityAddTraits(.isButton)
    }
}
