import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI

extension PostsController {
    /// Every open draft in the picked project, or everywhere, most recently
    /// edited first, by the site or project it's in, those with the newest
    /// first: Today's Drafts (docs/design/tasks.md, Today's filters). With
    /// `before`, only those not edited since: Stale's Gone cold.
    func allDrafts(within project: RootPath?, before: Date? = nil) -> [(name: String, drafts: [Draft])] {
        let folder = project.map { library.folder(of: $0) }
        func inside(_ ref: RootPath) -> Bool {
            guard let folder else { return true }
            let path = library.folder(of: ref)
            return path == folder || path.hasPrefix(folder + "/")
        }
        var groups = shownSites.filter { inside($0.ref) }.map { site in (site.name, site.drafts.map { Draft.post($0, site) }) }
            + shelves.filter { inside($0.ref) }.map { shelf in (shelf.name, shelf.docs.filter(\.isDraft).map(Draft.note)) }
        func modified(_ draft: Draft) -> Date { draft.modified ?? .distantPast }
        groups = groups.map { name, drafts in
            (name, drafts.filter { draft in before.map { modified(draft) < $0 } ?? true }.sorted { modified($0) > modified($1) })
        }
        return groups.filter { !$0.1.isEmpty }
            .sorted { modified($0.1[0]) > modified($1.1[0]) }
            .map { (name: $0.0, drafts: $0.1) }
    }

    /// A draft's live state: built in its site's `public/`.
    func isLive(_ draft: Draft) -> Bool {
        if case .post(let post, let site) = draft { return isBuilt(post, in: site) }
        return false
    }

    /// A click on a draft: a post opens its detail on Posts, a note its editor.
    func open(_ draft: Draft, state: PanelState) {
        switch draft {
        case .post(let post, _):
            state.tab = .posts
            enter(post, state: state)
        case .note(let note):
            open(note.file)
        }
    }
}

/// Drafts, each place's in a card: the Sage ring (half-filled when it's
/// live), the title, and how long since it was edited, in Amber once it's
/// gone cold.
struct DraftCards: View {
    let groups: [(name: String, drafts: PostsController.Draft)]
    let posts: PostsController
    let state: PanelState
    var cold = false

    init(groups: [(name: String, drafts: [PostsController.Draft])], posts: PostsController, state: PanelState, cold: Bool = false) {
        self.groups = groups.flatMap { group in group.drafts.map { (group.name, $0) } }
        self.posts = posts
        self.state = state
        self.cold = cold
    }

    var body: some View {
        let names = groups.reduce(into: [String]()) { if !$0.contains($1.name) { $0.append($1.name) } }
        VStack(alignment: .leading, spacing: 12) {
            ForEach(names, id: \.self) { name in
                GroupCard {
                    Text(name)
                        .font(Typeface.body(.semibold))
                        .foregroundStyle(Palette.text)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                } content: {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(groups.filter { $0.name == name }.enumerated()), id: \.offset) { _, entry in
                            DraftRow(draft: entry.drafts, posts: posts, state: state, cold: cold)
                        }
                    }
                }
            }
        }
    }
}

private struct DraftRow: View {
    let draft: PostsController.Draft
    let posts: PostsController
    let state: PanelState
    let cold: Bool
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            PostMark(draft: true, live: posts.isLive(draft))
                .frame(width: 18, alignment: .leading)
            Text(draft.title)
                .font(Typeface.body(.medium))
                .foregroundStyle(Palette.text)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let modified = draft.modified {
                RowStamp(stamp: cold ? .stale(modified) : .age(modified))
                    .padding(.top, Typeface.scaled(2))
            }
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 4)
        .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 7))
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .onTapGesture { posts.open(draft, state: state) }
        .help("Open \(draft.title)")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Draft: \(draft.title)")
        .accessibilityAddTraits(.isButton)
    }
}
