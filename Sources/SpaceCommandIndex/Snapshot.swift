import Foundation
import SpaceCommandCore

/// A project the index knows, with what it read from its `.git`.
public struct ProjectInfo: Hashable, Sendable {
    public var ref: RootPath
    public var project: Project
    public var lastCommit: Date?
    /// Recent work from the reflog, oldest first.
    public var commits: [Date] = []
    public var branch: String?
    public var remote: String?
    /// The project it sits inside, for a nested repo (a theme in a site).
    public var parent: RootPath?
    /// Commits made in this clone, from its reflog.
    public var localCommits = 0
    /// When its reflog starts (`.distantPast` for a clone), for its age.
    public var started: Date?
    /// Whether it's yours or someone else's, and why.
    public var ownership = Ownership.top
    /// Promoted by its root's `.spacecommand.toml` (`promote`), which only
    /// the file takes back.
    public var promotedInConfig = false
    /// Promoted in the app alone, with its folder available, so Stop
    /// Treating as Project takes it back. False for a promotion from the
    /// toml, and while the folder's root is unavailable (its toml unread).
    public var canStopPromotion = false

    public var isYours: Bool { ownership.isYours }

    /// A nested project's name: its path from the project it sits in, its
    /// own name last ("w42/themes/w42", "w42/w42-theme"), with more than
    /// one folder between eliding to "…" ("fugu/…/sites/site"). The Tasks
    /// scope menu and the Posts tab name nested projects and sites alike
    /// (docs/design/tasks.md, nested names).
    public static func nestedName(_ name: String, at path: String, in parent: String, at parentPath: String) -> String {
        let inside = parentPath.isEmpty ? path : String(path.dropFirst(parentPath.count + 1))
        let between = inside.split(separator: "/").dropLast()
        let middle: [String] = switch between.count {
        case 0: []
        case 1: [String(between[between.startIndex])]
        default: ["…", String(between.last!)]
        }
        return ([parent] + middle + [name]).joined(separator: "/")
    }

    /// Names in order a folder at a time, so a nested name follows its
    /// parent's ("w42", "w42/themes/w42", then "w42-blog").
    public static func nameOrder(_ a: String, _ b: String) -> Bool {
        for (x, y) in zip(a.split(separator: "/"), b.split(separator: "/")) {
            let order = x.localizedStandardCompare(y)
            if order != .orderedSame { return order == .orderedAscending }
        }
        return a.split(separator: "/").count < b.split(separator: "/").count
    }
}

/// Whose a project is. A nested repo is yours if its remote's owner matches
/// its parent's, if it has commits made here, or if it has no remote;
/// otherwise it's someone else's (a vendored theme), and its health checks
/// are off. You can say otherwise in its ⓘ, kept app-side.
public struct Ownership: Hashable, Sendable {
    public enum Reason: Hashable, Sendable {
        /// Not inside another project.
        case topLevel
        case noRemote
        /// Its remote's owner matches its parent's (`github.com/robotpony`).
        case sameOwner(String)
        case commitsHere(Int)
        /// Its remote's owner, which isn't its parent's, and no commits here.
        case otherOwner(String?)
    }

    public var isYours: Bool
    public var reason: Reason
    /// The user said so in the ⓘ, over what the app worked out.
    public var overridden = false

    public static let top = Ownership(isYours: true, reason: .topLevel)

    /// What the app works out for a project inside `parentRemote`'s repo.
    static func infer(remote: String?, parentRemote: String?, localCommits: Int) -> Ownership {
        guard let remote else { return Ownership(isYours: true, reason: .noRemote) }
        let owner = GitReader.owner(remote: remote)
        if let owner, owner == parentRemote.flatMap(GitReader.owner) {
            return Ownership(isYours: true, reason: .sameOwner(owner))
        }
        if localCommits > 0 { return Ownership(isYours: true, reason: .commitsHere(localCommits)) }
        return Ownership(isYours: false, reason: .otherOwner(owner))
    }
}

/// Suggestions, checks and links the user put away, for Settings ›
/// Advanced › Hidden. Each can be brought back.
public struct HiddenItems: Sendable {
    /// "Treat as project?" answered Not Now, while the folder still looks like one.
    public var suggestions: [ProjectSuggestion] = []
    /// A project's hidden health check, by `ProjectHealth.Check` raw value,
    /// or one missing setup file ("missingSetup:LICENSE").
    public var healthChecks: [(project: RootPath, check: String)] = []
    /// Tags unlinked from the project their name matches.
    public var unlinkedTags: [String] = []
    /// "#app matches 2 projects" answered Not Now, while it still does.
    public var tagChoices: [String] = []
    /// "Ignore test folders?" answered Not Now.
    public var testFolders: [RootPath] = []
    /// Hugo sites kept inside their project as fixtures (Settings ›
    /// Folders › Not sites), while microsites are projects.
    public var fixtureSites: [RootPath] = []
    /// "notes looks like a blog" answered Not Now, while it still does.
    public var blogSuggestions: [BlogSuggestion] = []

    public init() {}

    init(suggestions: [ProjectSuggestion], healthChecks: [(project: RootPath, check: String)],
         unlinkedTags: [String], tagChoices: [String], testFolders: [RootPath], fixtureSites: [RootPath]) {
        self.suggestions = suggestions
        self.healthChecks = healthChecks
        self.unlinkedTags = unlinkedTags
        self.tagChoices = tagChoices
        self.testFolders = testFolders
        self.fixtureSites = fixtureSites
    }

    public var isEmpty: Bool {
        suggestions.isEmpty && healthChecks.isEmpty && unlinkedTags.isEmpty && tagChoices.isEmpty && testFolders.isEmpty
            && fixtureSites.isEmpty && blogSuggestions.isEmpty
    }
}

/// A handle the tasks name. Handles match ignoring case; the spelling is
/// the one written most often.
public struct Mention: Equatable, Sendable {
    public var handle: String
    /// Open tasks and ideas mentioning it.
    public var open: Int
    /// Every item mentioning it, finished ones included.
    public var total: Int

    /// From the items, most open first, then most in all, then by handle.
    static func gather(_ items: [IndexedItem]) -> [Mention] {
        var spellings: [String: [String: Int]] = [:]
        var open: [String: Int] = [:]
        var total: [String: Int] = [:]
        for indexed in items where indexed.item.kind != .principle {
            for handle in indexed.item.mentions {
                let key = handle.lowercased()
                spellings[key, default: [:]][handle, default: 0] += 1
                total[key, default: 0] += 1
                if !indexed.item.isDone { open[key, default: 0] += 1 }
            }
        }
        return spellings.map { key, written in
            let handle = written.max { a, b in a.value != b.value ? a.value < b.value : a.key > b.key }!.key
            return Mention(handle: handle, open: open[key] ?? 0, total: total[key] ?? 0)
        }.sorted { a, b in
            if a.open != b.open { return a.open > b.open }
            if a.total != b.total { return a.total > b.total }
            return a.handle.localizedStandardCompare(b.handle) == .orderedAscending
        }
    }
}

/// An item with where it was found.
public struct IndexedItem: Equatable, Sendable {
    public var root: RootID
    public var item: Item
    /// The deepest project whose folder holds the file, if any.
    public var project: RootPath?
    /// When the app first saw it done, for roll-off; nil while it's open.
    public var doneSince: Date?
    /// It was already done the first time the app read its file, so
    /// `doneSince` is when the app arrived rather than when it was finished.
    public var doneBeforeFirstRead = false
    /// Rolled off early by Squash Done, while it stays done.
    public var squashed = false
    /// When an open idea was first seen, if that was after the app first
    /// read its file; nil for ideas that were already there.
    public var ideaSince: Date?
    /// When any open item was first seen, if after the app first read its
    /// file: what's new since a project was last reviewed.
    public var openSince: Date?
    /// When the app first saw an open line as it reads now, whether or not
    /// it was there on the first read: its line hasn't changed since.
    public var seenSince: Date? = nil
    /// Squash Stale took it out of Today and Stale until its line changes.
    public var staleSquashed = false
    /// A whole file as the focus, standing in as a card's item at its
    /// `#focus` line; nil for every real item.
    public var fileFocus: FileFocusFacts? = nil

    public var file: RootPath { RootPath(root: root, path: item.path) }
}

/// What a file's focus card shows (docs/design/posts.md, Tasks in a post):
/// the file's title, where it lives, how many tasks it has open, and the
/// first of them.
public struct FileFocusFacts: Equatable, Sendable {
    /// A post's title, else the file's name.
    public var title: String
    /// Its site, else its project or folder.
    public var place: String
    public var open: Int
    /// The first open task; nil when a draft post is the focus with none.
    public var next: String?
    /// The first open task's line, one-based, which the card opens.
    public var nextLine: Int?
    /// The file, from its project, for any file but a post.
    public var source: String? = nil
    /// The heading, when it's a section that's the focus.
    public var heading: SectionFocus.Heading? = nil
    /// The files with open tasks, when it's a project that's the focus.
    public var files: Int? = nil
    /// Next's file, when it's a project's: Next can be in any of them.
    public var nextFile: RootPath? = nil
    /// Failed tests that are the focus: those not yet passed, by label.
    public var tests: [String]? = nil
    /// Every open `#p0` as the focus, a set across projects
    /// (docs/design/focus.md, Focus the #p0s).
    public var p0s = false

    /// A project's whole group, rather than a file or a section.
    public var isProject: Bool { files != nil }

    public init(title: String, place: String, open: Int, next: String? = nil, nextLine: Int? = nil) {
        self.title = title
        self.place = place
        self.open = open
        self.next = next
        self.nextLine = nextLine
    }
}

/// Focuses set from the app on a whole project or file, kept by the app
/// with nothing written (docs/design/focus.md, Focus a group, questions
/// 76 and 85). A `#focus` typed in a file is read from the file instead.
public struct KeptFocus: Codable, Equatable, Sendable {
    public var projects: Set<RootPath> = []
    public var files: Set<RootPath> = []
    /// A test file's failed tests made the focus, one set per file
    /// (docs/design/focus.md, Focus the failed tests).
    public var tests: [FailedTests] = []
    /// Every open `#p0` made the focus, from Today's p0 card or the menu
    /// bar mark's menu (docs/design/focus.md, Focus the #p0s).
    public var p0s = false

    public init(projects: Set<RootPath> = [], files: Set<RootPath> = [], tests: [FailedTests] = [], p0s: Bool = false) {
        self.projects = projects
        self.files = files
        self.tests = tests
        self.p0s = p0s
    }

    // Saved before `tests` or `p0s` was kept, it reads without them.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        projects = try container.decodeIfPresent(Set<RootPath>.self, forKey: .projects) ?? []
        files = try container.decodeIfPresent(Set<RootPath>.self, forKey: .files) ?? []
        tests = try container.decodeIfPresent([FailedTests].self, forKey: .tests) ?? []
        p0s = try container.decodeIfPresent(Bool.self, forKey: .p0s) ?? false
    }

    /// Each one's card key, as `TaskList.Key` of the item its card shows.
    public var keys: Set<TaskList.Key> {
        Set(projects.map(TaskList.projectKey) + files.map(TaskList.fileKey) + tests.map { TaskList.testsKey($0.file) }
            + (p0s ? [TaskList.p0Key] : []))
    }

    /// Only those in folders still granted.
    public func within(_ roots: Set<RootID>) -> KeptFocus {
        KeptFocus(projects: projects.filter { roots.contains($0.root) }, files: files.filter { roots.contains($0.root) },
                  tests: tests.filter { roots.contains($0.file.root) }, p0s: p0s)
    }
}

/// Failed tests made the focus: the file, and each test by its T-number,
/// else its name (`TestRound.label(of:)`), so New Round keeps them.
public struct FailedTests: Codable, Hashable, Sendable {
    public var file: RootPath
    public var tests: [String]

    public init(file: RootPath, tests: [String]) {
        self.file = file
        self.tests = tests
    }
}

public struct RootInfo: Hashable, Sendable {
    public var id: RootID
    public var url: URL
    /// The folder's name: the user's, from Settings › Folders, or its last
    /// path component. It names the folder's loose files in the panel and
    /// the picker; a root-level project or vault has its project's name.
    public var name: String { givenName ?? url.lastPathComponent }
    /// Bad entries in the root's `.spacecommand.toml`, for Settings › Folders.
    public var configProblems: [String]
    public var hasConfig: Bool
    /// Cloud files that aren't downloaded (shown in Amber in Settings).
    public var evictedFiles: Int
    /// Symlinked folders the scanner didn't follow (Dim in Settings › Folders).
    public var skippedSymlinks: Int
    /// Why the root can't be read right now (its bookmark didn't resolve:
    /// the folder is gone, or its volume isn't mounted).
    public var unavailable: String?
    /// The root's own `ignore` entries, from its `.spacecommand.toml`.
    public var ignores: [String] = []
    /// Submodules its `.gitmodules` files name that it doesn't ignore yet,
    /// root-relative, for Settings › Folders' "Ignore" suggestion.
    public var submodules: [String] = []
    /// Its symlinked folders, for Settings › Folders' Follow.
    public var links: [FolderLink] = []
    /// The user's name for the folder, if they gave it one.
    public var givenName: String?
    /// For a folder granted by following a link: the link, as an absolute
    /// path ("/Users/me/projects/shared").
    public var followedFrom: URL?
}

/// A symlinked folder inside a granted one. The scanner never follows a
/// link: following one grants its target as a folder of its own, since
/// changes there are only reported for its real path.
public struct FolderLink: Hashable, Sendable {
    public enum State: Hashable, Sendable {
        /// Its target is inside a granted folder, so it's watched already.
        case watched
        /// Followed: its target is granted, and the root's `follow` names it.
        case followed(RootID)
        /// The root's `follow` names it, but its target isn't granted (the
        /// grant was removed), so it can be followed again.
        case followedNotGranted
        /// Not followed; its files aren't read.
        case notFollowed
    }

    /// Root-relative.
    public var path: String
    /// Where it points, symlinks resolved.
    public var target: URL
    public var state: State
}

/// What the app noticed about a project, after the user's hides.
public struct ProjectHealth: Equatable, Sendable {
    public var project: RootPath
    /// The latest commit or file change.
    public var lastActivity: Date?
    public var signals: [HealthSignal]
    /// Commits and file changes in each of the last eight weeks, oldest
    /// first: the board's bars. A file counts once, in the week it last changed.
    public var weeks: [Int] = []
    /// The board's and health card's bars, in slots that follow its age.
    public var span = ActivitySpan(unit: .week, slots: [])

    /// Activity in the last four weeks, which ranks the board.
    public var recentActivity: Int { weeks.suffix(4).reduce(0, +) }

    /// Names for the checks, to hide one (Hidden in Settings › Advanced).
    public enum Check: String, Sendable, CaseIterable {
        case recency, docDrift, missingSetup
    }

    /// One setup file ignored on its own row ("missingSetup:LICENSE"),
    /// kept beside the hidden checks.
    static func hiddenKey(setupFile: String) -> String {
        Check.missingSetup.rawValue + ":" + setupFile
    }
}

/// Everything the index holds, read in one go. The app re-reads it when the
/// index reports a change; at personal scale that's cheap.
public struct IndexSnapshot: Sendable {
    public var roots: [RootInfo] { didSet { placement = SnapshotCache<[TaskList.Placed]>() } }
    public var projects: [ProjectInfo] {
        didSet {
            ordered = SnapshotCache<[ProjectInfo]>(); writing = SnapshotCache<[RootPath: [WrittenDoc]]>()
            placement = SnapshotCache<[TaskList.Placed]>()
        }
    }
    /// Folders with `.obsidian`: sources whose items reach projects by tag.
    public var vaults: [RootPath]
    public var items: [IndexedItem] {
        didSet {
            byProject = SnapshotCache<[RootPath: ProjectLists]>(); search = SnapshotCache<[TaskList.SearchEntry]>()
            placement = SnapshotCache<[TaskList.Placed]>(); searchMemo = SearchMemo()
            openFocus = SnapshotCache<[IndexedItem]>()
        }
    }
    /// Plans by `PLAN.md` file.
    public var plans: [RootPath: Plan]
    /// Every project or category tag on an item, and where it links.
    public var tagLinks: [String: TagLink] {
        didSet { byProject = SnapshotCache<[RootPath: ProjectLists]>(); placement = SnapshotCache<[TaskList.Placed]>() }
    }
    /// "Treat as project?" suggestions not yet dismissed.
    public var suggestions: [ProjectSuggestion]
    public var health: [RootPath: ProjectHealth]
    /// When each file holding items last changed, for Today.
    public var changed: [RootPath: Date] = [:] { didSet { placement = SnapshotCache<[TaskList.Placed]>() } }
    /// Every Hugo site, with its posts, whether or not the user has turned
    /// its posts on.
    public var sites: [HugoSite] = [] { didSet { postsByFile = SnapshotCache<[RootPath: Post]>() } }
    /// Projects with tasks in their test folders, offered out once.
    public var testFolders: [TestFolderSuggestion] = []
    /// Folders that look like plain Markdown blogs, not yet one or put away.
    public var blogSuggestions: [BlogSuggestion] = []
    /// Blogs a root's `.spacecommand.toml` names: only the file takes them back.
    public var configBlogs: Set<RootPath> = []
    /// Every `@handle` on a task or idea, with how many open items mention
    /// it, most first: the people the tasks name, in place of a team file
    /// (docs/design/tasks.md, Mentions).
    public var mentions: [Mention] = []
    /// Each root's Markdown files, relative to it, for resolving a row's
    /// wiki links (`WikiLink.resolve`).
    public var notes: [RootID: [String]] = [:]
    /// Every Markdown file, with when it changed and its title and draft
    /// state, for Posts' notes and docs (`Writing`).
    public var markdown: [MarkdownFile] = [] { didSet { writing = SnapshotCache<[RootPath: [WrittenDoc]]>() } }
    /// Files made the focus by a bare `#focus` line, with that line
    /// (docs/design/posts.md, Tasks in a post).
    public var focusFiles: [RootPath: Int] = [:]
    /// The body headings of each file with items, for a section's focus
    /// (docs/design/focus.md, Focus a block).
    public var headings: [RootPath: [SectionFocus.Heading]] = [:]

    /// Ambiguous tags whose choice hasn't been dismissed, for a Sage card each.
    public var tagChoices: [String] {
        tagLinks.compactMap { tag, link in
            if case .ambiguous = link, !dismissedTagChoices.contains(tag) { return tag }
            return nil
        }.sorted()
    }

    var dismissedTagChoices: Set<String> = []
    /// What the user put away, which Settings › Advanced › Hidden brings back.
    public var hidden = HiddenItems()

    /// The projects an ambiguous tag could mean, likeliest first: the one
    /// holding most of the tag's lines, then the one in the root holding
    /// most of them, then by path (docs/architecture.md, Tag linking).
    public func tagCandidates(_ tag: String) -> [RootPath] {
        guard case .ambiguous(let projects) = tagLinks[tag] else { return [] }
        let lines = items.filter { $0.item.categoryTags.contains(tag) }.map(\.file)
        func score(_ project: RootPath) -> (inside: Int, sameRoot: Int) {
            (lines.count { project.contains($0) }, lines.count { $0.root == project.root })
        }
        return projects.sorted { a, b in
            let (sa, sb) = (score(a), score(b))
            if sa.inside != sb.inside { return sa.inside > sb.inside }
            if sa.sameRoot != sb.sameRoot { return sa.sameRoot > sb.sameRoot }
            return a < b
        }
    }

    public func project(_ ref: RootPath) -> ProjectInfo? {
        projects.first { $0.ref == ref }
    }

    /// The deepest project holding `path`.
    public func project(containing path: RootPath) -> RootPath? {
        Self.deepest(projects.map(\.ref), containing: path)
    }

    public static func deepest(_ projects: [RootPath], containing path: RootPath) -> RootPath? {
        projects.filter { $0.contains(path) }.max { $0.path.count < $1.path.count }
    }

    /// `deepest` for many paths against the same projects: each path's
    /// folders are looked up from the deepest out, rather than every
    /// project tried against it (CR-27).
    struct ProjectFinder {
        private let refs: Set<RootPath>

        init(_ projects: [RootPath]) {
            refs = Set(projects)
        }

        func deepest(containing other: RootPath) -> RootPath? {
            var path = Substring(other.path)
            while true {
                let ref = RootPath(root: other.root, path: String(path))
                if refs.contains(ref) { return ref }
                if path.isEmpty { return nil }
                path = path.lastIndex(of: "/").map { path[..<$0] } ?? ""
            }
        }
    }

    /// A project's items: those in its folder (not in a project nested
    /// inside it), and those tagged with a tag linked to it, each in the
    /// snapshot's order. Every project's are gathered in one pass on first
    /// use, since the lists, the board and Quiet ask for every project's
    /// in turn: a pass per project cost projects × items on each build.
    public func items(in project: RootPath) -> (located: [IndexedItem], tagged: [IndexedItem]) {
        byProject.value { Self.gather(items, tagLinks) }[project].map { ($0.located, $0.tagged) } ?? ([], [])
    }

    /// `items(in:)` for every project with any, in one pass over the items.
    static func gather(_ items: [IndexedItem], _ tagLinks: [String: TagLink]) -> [RootPath: ProjectLists] {
        var lists: [RootPath: ProjectLists] = [:]
        for indexed in items {
            if let project = indexed.project { lists[project, default: .init()].located.append(indexed) }
            var linked: Set<RootPath> = []
            for tag in indexed.item.categoryTags {
                if let project = tagLinks[tag]?.project, project != indexed.project, linked.insert(project).inserted {
                    lists[project, default: .init()].tagged.append(indexed)
                }
            }
        }
        return lists
    }

    /// Every project's items, gathered once per snapshot; a change to its
    /// items or tag links starts it over.
    var byProject = SnapshotCache<[RootPath: ProjectLists]>()

    /// Search's folded fields for every item, read on the first search of
    /// this snapshot and kept until its items change.
    func searchFields() -> [TaskList.SearchEntry] {
        search.value { TaskList.searchFields(items) }
    }

    var search = SnapshotCache<[TaskList.SearchEntry]>()

    /// Today's and All tasks' groups with every listed item in them, before
    /// any filter, search or focus: placed once per snapshot rather than on
    /// every keystroke (question 147). A change to what placing reads
    /// starts it over.
    var placement = SnapshotCache<[TaskList.Placed]>()

    /// The last few searches' matches, so a keystroke that narrows one only
    /// looks again at what it found, and one taken back is remembered.
    var searchMemo = SearchMemo()

    /// Every open, unsnoozed `#focus` item but tagged headings, for the
    /// focus prompts: read once per snapshot, not on every list build.
    public func openFocusItems() -> [IndexedItem] {
        openFocus.value {
            items.filter { $0.item.isFocus && !$0.item.isDone && !$0.item.isSnoozed && $0.item.source != .taggedHeading }
        }
    }

    var openFocus = SnapshotCache<[IndexedItem]>()

    /// `TaskList.projects(in:)`: by name, each nested repo after its parent.
    var ordered = SnapshotCache<[ProjectInfo]>()

    /// The post a file is, on any site. Each section of a list asks, so
    /// it's looked up rather than searched for.
    public func post(at file: RootPath) -> Post? {
        postsByFile.value {
            var posts: [RootPath: Post] = [:]
            for post in sites.lazy.flatMap(\.posts) where posts[post.file] == nil { posts[post.file] = post }
            return posts
        }[file]
    }

    var postsByFile = SnapshotCache<[RootPath: Post]>()

    /// Each project's notes or docs (`Writing.docs`).
    var writing = SnapshotCache<[RootPath: [WrittenDoc]]>()

    /// Works out what's kept with the snapshot: each project's items and
    /// search's fields.
    func warm() {
        _ = byProject.value { Self.gather(items, tagLinks) }
        _ = searchFields()
        _ = TaskList.projects(in: self)
        _ = writing.value { Writing.all(in: self) }
        _ = post(at: RootPath(root: "", path: ""))
    }
}

/// A value worked out from a snapshot on first use and kept with it. A
/// class, so a snapshot (a value) can fill it from a read; locked, since
/// snapshots cross actors.
/// Recent searches of one snapshot's items: each query with the search
/// entries it matched, newest last (question 147).
final class SearchMemo: @unchecked Sendable {
    private let lock = NSLock()
    private var recent: [(query: SearchQuery, hits: [Int])] = []
    private static let kept = 16

    /// The entries `query` matches: remembered, or found among those of a
    /// remembered query it narrows (the fewest), or among all of them.
    func hits(_ query: SearchQuery, in entries: [TaskList.SearchEntry]) -> [Int] {
        lock.withLock {
            if let at = recent.lastIndex(where: { $0.query == query }) {
                let found = recent.remove(at: at)
                recent.append(found)
                return found.hits
            }
            let base = recent.filter { query.narrows($0.query) }.min { $0.hits.count < $1.hits.count }?.hits
            let hits = base.map { $0.filter { query.matches(haystack: entries[$0].haystack) } }
                ?? entries.indices.filter { query.matches(haystack: entries[$0].haystack) }
            recent.append((query, hits))
            if recent.count > Self.kept { recent.removeFirst() }
            return hits
        }
    }
}

final class SnapshotCache<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var built: Value?

    func value(_ make: () -> Value) -> Value {
        lock.withLock {
            if let built { return built }
            let made = make()
            built = made
            return made
        }
    }
}

/// A project's items, as `IndexSnapshot.items(in:)` gives them.
struct ProjectLists: Sendable {
    var located: [IndexedItem] = []
    var tagged: [IndexedItem] = []
}

/// Health from what the index read. Pure, given the rows, so it's tested
/// without a disk.
enum HealthCheck {
    static func evaluate(project: ProjectInfo, folder: FolderRecord?, files: [FileRecord],
                         driftDoc: String?, hidden: Set<String>, settings: IndexSettings,
                         now: Date) -> ProjectHealth {
        func activity(excluding doc: String? = nil) -> Date? {
            let changed = files.filter { $0.path != doc && !$0.evicted }.map { Date(timeIntervalSince1970: $0.mtime) }.max()
            return [project.lastCommit, changed].compactMap { $0 }.max()
        }
        var signals: [HealthSignal] = []
        let lastActivity = activity()
        if let lastActivity, !hidden.contains(ProjectHealth.Check.recency.rawValue) {
            signals.append(Health.recency(lastActivity: lastActivity, now: now, thresholdDays: settings.staleDays))
        }
        if !hidden.contains(ProjectHealth.Check.docDrift.rawValue) {
            let prefix = project.ref.path.isEmpty ? "" : project.ref.path + "/"
            let docs = files.filter { file in
                guard file.reviewedDay != nil else { return false }
                if let driftDoc { return file.path == driftDoc }
                let rest = file.path.dropFirst(prefix.count)
                let ext = (file.path as NSString).pathExtension.lowercased()
                return file.path.hasPrefix(prefix) && !rest.contains("/") && (ext == "md" || ext == "markdown")
            }
            for doc in docs.sorted(by: { $0.path < $1.path }) {
                guard let day = doc.reviewedDay, let reviewed = date(day), let active = activity(excluding: doc.path),
                      let signal = Health.docDrift(doc: doc.path, reviewed: reviewed, lastActivity: active)
                else { continue }
                signals.append(signal)
            }
        }
        // Setup files are a repo's conventions, and a vault has none.
        // A file ignored on its own row is left out; with none left, no flag.
        if project.project.signals.contains(.git), !project.project.signals.contains(.vault),
           !hidden.contains(ProjectHealth.Check.missingSetup.rawValue),
           case .missingSetup(let files)? = Health.missingSetup(fileNames: folder?.markers ?? []) {
            let shown = files.filter { !hidden.contains(ProjectHealth.hiddenKey(setupFile: $0)) }
            if !shown.isEmpty { signals.append(.missingSetup(files: shown)) }
        }
        let fileTimes = files.filter { !$0.evicted }.map { Date(timeIntervalSince1970: $0.mtime) }
        let changes = project.commits + fileTimes
        // Its age: the reflog's start or its oldest file. A clone's reflog
        // starts far back, and someone else's repo counts as old.
        let started = project.isYours ? ([project.started, fileTimes.min()].compactMap(\.self).min()) : nil
        return ProjectHealth(project: project.ref, lastActivity: lastActivity, signals: signals,
                             weeks: weeks(changes, now: now),
                             span: ActivitySpan(changes, started: started, now: now))
    }

    /// Counts per week for the last eight, oldest first, the last ending now.
    static func weeks(_ dates: [Date], now: Date, count: Int = 8) -> [Int] {
        var weeks = Array(repeating: 0, count: count)
        let week: TimeInterval = 7 * 24 * 3600
        for date in dates {
            let ago = Int(now.timeIntervalSince(date) / week)
            if date <= now, ago < count { weeks[count - 1 - ago] += 1 }
        }
        return weeks
    }

    /// The start of a `YYYY-MM-DD` day, in the user's calendar.
    static func date(_ day: String) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

/// "3 tasks are in tests/. Ignore test folders?": a project whose test
/// or example folders hold tagged lines (fixtures and demo sites look like
/// real notes). Shown once,
/// until Yes writes the ignore or Not Now puts it away.
public struct TestFolderSuggestion: Hashable, Sendable {
    public var project: RootPath
    /// Open items in them.
    public var count: Int
    /// The folder names found, as written (`tests`, `Fixtures`).
    public var folders: [String]

    public static let testNames: Set<String> = ["tests", "Tests", "fixtures", "Fixtures"]
    /// Hugo's `exampleSite`, and `examples`: demo content with real-looking tags.
    public static let exampleNames: Set<String> = ["exampleSite", "examples"]
    public static let names = testNames.union(exampleNames)

    public var hasTests: Bool { !Self.testNames.isDisjoint(with: folders) }
    public var hasExamples: Bool { !Self.exampleNames.isDisjoint(with: folders) }
    static let dismissalKind = "testFolders"

    /// From a project's own items, paths root-relative.
    static func find(project: RootPath, items: [IndexedItem]) -> TestFolderSuggestion? {
        var folders: Set<String> = []
        var count = 0
        for indexed in items where !indexed.item.isDone {
            let inside = project.path.isEmpty ? indexed.item.path : String(indexed.item.path.dropFirst(project.path.count + 1))
            guard let name = inside.split(separator: "/").dropLast().first(where: { names.contains(String($0)) }) else { continue }
            folders.insert(String(name))
            count += 1
        }
        return count == 0 ? nil : TestFolderSuggestion(project: project, count: count, folders: folders.sorted())
    }
}

/// Eight slots of activity, oldest first, whose unit follows the project's
/// age (docs/design/projects.md, Activity span): a day each under 3 weeks
/// old, a week under 4 months, a fortnight after that.
public struct ActivitySpan: Equatable, Sendable {
    public enum Unit: Equatable, Sendable {
        case day, week, fortnight
    }

    public var unit: Unit
    /// Changes in each slot, the last ending now; nil for a slot from
    /// before the project started, drawn empty.
    public var slots: [Int?]

    public static let count = 8

    /// "8 days", "8 weeks" or "16 weeks".
    public var caption: String {
        switch unit {
        case .day: "\(Self.count) days"
        case .week: "\(Self.count) weeks"
        case .fortnight: "\(Self.count * 2) weeks"
        }
    }

    public init(unit: Unit, slots: [Int?]) {
        self.unit = unit
        self.slots = slots
    }

    /// `started` nil counts as old.
    init(_ dates: [Date], started: Date?, now: Date, calendar: Calendar = .current) {
        let count = Self.count
        let started = started ?? .distantPast
        if now.timeIntervalSince(started) < 21 * 86_400 {
            // Calendar days, so the last slot is today.
            let today = calendar.startOfDay(for: now)
            func daysAgo(_ date: Date) -> Int {
                calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: today).day ?? 0
            }
            let age = daysAgo(started)
            var slots: [Int?] = (0..<count).map { slot in count - 1 - slot > age ? nil : 0 }
            for date in dates where date <= now {
                let ago = daysAgo(date)
                if ago < count, slots[count - 1 - ago] != nil { slots[count - 1 - ago]! += 1 }
            }
            self.init(unit: .day, slots: slots)
            return
        }
        let fourMonths = calendar.date(byAdding: .month, value: -4, to: now) ?? now
        let unit: Unit = started > fourMonths ? .week : .fortnight
        let length: TimeInterval = (unit == .week ? 7 : 14) * 86_400
        // A slot that ended before the project started is empty.
        var slots: [Int?] = (0..<count).map { slot in
            now.addingTimeInterval(-Double(count - 1 - slot) * length) <= started ? nil : 0
        }
        for date in dates where date <= now {
            let ago = Int(now.timeIntervalSince(date) / length)
            if ago < count, slots[count - 1 - ago] != nil { slots[count - 1 - ago]! += 1 }
        }
        self.init(unit: unit, slots: slots)
    }
}
