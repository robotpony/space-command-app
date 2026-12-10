import AppKit
import ImageIO
import SpaceCommandCore
import SpaceCommandIndex
import SwiftUI
import UniformTypeIdentifiers

/// The Clipboard tab: the last few text copies, made while the panel was
/// open, in memory only, each in the project or site in view when it was
/// copied (docs/architecture.md, Clipboard tools). Watching
/// polls `changeCount` only while the panel is open, since macOS has no
/// change notification. Copies marked concealed or transient (password
/// managers) are never read. When macOS asks before each read, nothing is
/// read without a click: the copy waits, showing only what kind it is.
@MainActor @Observable
final class ClipboardController {
    struct Entry: Identifiable {
        let id = UUID()
        var date: Date
        /// Markdown, the working format: rich text arrives converted.
        var text: String
        /// What was copied, as shown on the row and as the original.
        var original: String
        var isRich: Bool
        var analysis: ClipAnalysis
        var on: Set<ClipTransform>
        /// The Unindent chip's mode, which its clicks step through.
        var unindent: UnindentMode
        /// The project or site it's filed under: its annotation's, or the one
        /// in view when it was copied with the panel open; nil for All.
        var project: RootPath?
        /// An annotation's scope that matched nothing, shown as "in w42?".
        var unfiled: String?
        /// Its numbered questions, when it holds some; Q&A shows them as a
        /// card to answer, on from the start for a copy with the marker.
        let questions: QuestionList?
        var qa: Bool
        /// Answers by question index, kept while the copy is listed.
        var answers: [Int: QuestionList.Answer] = [:]
        /// A "␣⌘ Questions" copy not yet opened: its Terracotta dot, and the tab's.
        var unopened: Bool
        /// A "␣⌘ Agents" copy's sessions, drawn as a grouped list.
        let agents: AgentMap?
        /// A "␣⌘ Triage" copy's items to sort (docs/design/clipboard.md,
        /// Triage lists): Plan · Later · Drop on each, written as picked.
        let triage: TriageList?
        /// Each sorted item's choice, by index.
        var decided: [Int: TriageChoice] = [:]
        /// The phase heading the list's Plans went into, once one did.
        var phase: String?
        /// Sorted items opened again from their folded line: a view only.
        var unfolded: Set<Int> = []
        /// Notes on triage items, by index, for Copy Summary.
        var notes: [Int: String] = [:]
        /// A triage copy filed under a project from its File Under… menu.
        var filedByHand = false
        /// An image, or files copied in Finder, in place of text.
        var media: ClipMedia?
        /// What made it, when the app did: "Save to Post".
        var madeBy: String?
        /// The post Save to Post put it in, for "✓ in <post>".
        var savedTo: String?

        /// How it reads as a line: its text, or what the media is.
        var display: String { media?.summary ?? original }
        /// What search matches.
        var searchText: String { media?.searchText ?? original }

        /// Q&A is on and a question has no answer yet, or a triage list
        /// has an item still to sort: it isn't squashed.
        /// Kept past every roll-off and the copy cap: a Q&A copy tied to a
        /// project, or an image or file copy filed under one, a project's
        /// resource (docs/design/clipboard.md, Copies squash sooner).
        var stays: Bool {
            guard project != nil else { return false }
            switch media {
            case .image?, .files?: return true
            case .tooLarge?: return false
            case nil: return qa && questions != nil
            }
        }

        /// A notification from a session, its ␣⌘ line first (Questions,
        /// Triage, Agents): it keeps the newest copy's exemption from roll-off,
        /// which a plain copy, the newest included, no longer has; the system
        /// clipboard still holds that one (docs/design/clipboard.md, Copies
        /// squash sooner; the user, 2026-12-07).
        var fromSession: Bool { CopyMarker.parse(original) != nil }

        var answering: Bool {
            if let triage { return triage.items.indices.contains { decided[$0] == nil } }
            guard qa, let questions else { return false }
            return questions.questions.indices.contains { answers[$0]?.isEmpty ?? true }
        }

        init(text: String, original: String? = nil, rich: Bool = false, links: Bool = false, date: Date = Date(),
             project: RootPath? = nil, unindentByDefault: Bool = true, unindentMode: UnindentMode = .common,
             linkParameters: [String] = LinkCleaner.defaults) {
            self.date = date
            self.project = project
            // A ␣⌘ Copy line only files the copy: it isn't shown, or copied.
            let text = CopyMarker.removingFilingLine(text)
            self.text = text
            self.original = original.map(CopyMarker.removingFilingLine) ?? text
            isRich = rich
            analysis = ClipAnalysis.of(text, rich: rich, links: links, unindentByDefault: unindentByDefault, unindentMode: unindentMode,
                                       linkParameters: linkParameters)
            agents = AgentMap.parse(self.original)
            triage = agents == nil ? TriageList.parse(self.original) : nil
            // A map or a triage list steps the chips aside, so Copy writes it as it came.
            on = agents == nil && triage == nil ? analysis.suggested : []
            unindent = analysis.unindent
            // Q&A is a view, never a change to the copy, so a rich copy (a
            // terminal's styled text) is read for questions as its plain text.
            questions = agents == nil && triage == nil ? QuestionList.parse(self.original) : nil
            qa = questions?.isMarked == true
            // A list to sort waits with the dot, as questions do.
            unopened = questions?.isMarked == true || triage != nil
            // A recommendation starts picked, so leaving it alone answers with it.
            answers = questions?.defaults ?? [:]
        }

        /// What Copy writes, as Markdown or plain text, in the Markdown style
        /// in use. A transform whose chip is hidden in Settings isn't applied.
        func result(_ style: MarkdownStyle, hiding hidden: Set<ClipTransform> = [],
                    linkParameters: [String] = LinkCleaner.defaults) -> String {
            let on = on.subtracting(hidden)
            // Rich text with neither format on is copied as its plain text.
            let base = isRich && on.isDisjoint(with: [.markdown, .plain]) ? original : text
            return ClipTransform.apply(on, to: base, style: style, unindent: unindent, linkParameters: linkParameters)
        }
    }

    /// What a copy is, from its types alone, which reading them doesn't prompt.
    enum Kind { case text, image, files }

    /// Files from Finder, or an image with no text beside it (a screenshot,
    /// a browser's Copy Image), while Keep Images is on; text otherwise.
    /// Rich text that holds a picture stays text.
    static func kind(of types: [NSPasteboard.PasteboardType]) -> Kind? {
        let text = types.contains(where: { [.string, .rtf, .html].contains($0) })
        if Preferences.shared.keepImages {
            if types.contains(.fileURL) { return .files }
            if types.contains(where: ClipImageStore.imageTypes.contains), !types.contains(.string), !types.contains(.rtf) { return .image }
        }
        return text ? .text : nil
    }

    /// A copy noticed but not read, since macOS would ask: what kind it is
    /// comes from pattern detection, which doesn't prompt.
    struct Waiting: Equatable {
        var kind: String
        var changeCount: Int
        var project: RootPath?
    }

    let library: Library
    /// The squash notice, for Squash Clipboard Copies and copies rolling off.
    @ObservationIgnored var notices: SquashNotices?
    /// The project or site in view, which an untagged copy belongs to; nil
    /// while the panel is closed.
    @ObservationIgnored var currentProject: () -> RootPath? = { nil }
    /// The tab's scopes after All copies: each project, as Tasks names it,
    /// with the folder it stands for.
    @ObservationIgnored var scopes: () -> [(name: String, place: RootPath)] = { [] }
    /// The sites on Posts that aren't projects, by name: a marker naming
    /// one files its copy under the project it sits inside (question 68).
    @ObservationIgnored var sites: () -> [(name: String, place: RootPath)] = { [] }

    /// The folder a scope stands for; nil for All copies.
    func place(named name: String) -> RootPath? {
        scopes().first { $0.name == name }?.place
    }

    /// The pasteboard type that files a copy, for apps (the Obsidian plugin,
    /// our own copies): a folder's path, as `in <scope>` on a ␣⌘ line.
    static let scopeType = NSPasteboard.PasteboardType("ca.space-command.scope")

    /// The scope an annotation names: a scope's name as the menu shows it,
    /// ignoring case, a renamed project's folder name, so older copies stay
    /// filed, or a folder path, which goes to the deepest scope holding it.
    /// Nil when none matches; nothing is ever made for it.
    func place(annotated scope: String) -> RootPath? {
        let scopes = scopes()
        guard CopyMarker.isPath(scope) else {
            func named(_ list: [(name: String, place: RootPath)]) -> RootPath? {
                list.first { $0.name.caseInsensitiveCompare(scope) == .orderedSame }?.place
            }
            return named(scopes) ?? named(sites()).flatMap { holding(library.folder(of: $0), in: scopes) }
                ?? library.snapshot.flatMap { TaskList.formerScope(scope, in: $0) }.flatMap(filed)
        }
        return holding(CopyMarker.expand(scope, home: Self.home), in: scopes)
    }

    /// The deepest scope whose folder holds `path`.
    private func holding(_ path: String, in scopes: [(name: String, place: RootPath)]) -> RootPath? {
        scopes.map { ($0.place, library.folder(of: $0.place)) }
            .filter { path == $1 || path.hasPrefix($1 + "/") }
            .max { $0.1.count < $1.1.count }?.0
    }

    /// Where a place's copies are filed: the place when it's a project,
    /// or the project it sits inside, as for a site that isn't one
    /// (question 68). Nil when no project holds it.
    func filed(_ place: RootPath) -> RootPath? {
        let scopes = scopes()
        if scopes.contains(where: { $0.place == place }) { return place }
        return holding(library.folder(of: place), in: scopes)
    }

    /// The user's own home, even in the sandbox, for `~/` in an annotation.
    private static let home: String = {
        guard let entry = getpwuid(getuid()), let dir = entry.pointee.pw_dir else { return NSHomeDirectory() }
        return String(cString: dir)
    }()

    /// Whether a scope is a site's of its own, rather than a project's.
    func isSite(_ place: RootPath) -> Bool {
        library.snapshot?.project(place) == nil
    }
    var entries: [Entry] = []
    private(set) var waiting: Waiting?
    /// The row opened by a click; the capture form when adding it as an
    /// item; the save form when saving it as a reference.
    var expanded: UUID?
    var capturing: UUID?
    var saving: UUID?
    /// The image whose Save to Post card is open.
    var savingToPost: UUID?
    /// A saved item just copied, by its file and line, for "Copied".
    private(set) var copiedSaved: String?
    @ObservationIgnored private var savedCache: [RootPath: (date: Date, items: [ReferenceFile.Item])] = [:]
    var showsOriginal: Set<UUID> = []
    /// How Markdown is written: the chip's style, remembered across copies
    /// and launches. Copy, Services and the hotkey all use it.
    var markdownStyle: MarkdownStyle {
        get {
            _ = styleChanged
            return Self.markdownStyle
        }
        set {
            Self.markdownStyle = newValue
            styleChanged += 1
        }
    }
    /// Bumped when the style changes, so the rows redraw.
    private var styleChanged = 0

    static var markdownStyle: MarkdownStyle {
        get {
            UserDefaults.app.string(forKey: markdownStyleKey).flatMap(MarkdownStyle.init(rawValue:)) ?? .standard
        }
        set { UserDefaults.app.set(newValue.rawValue, forKey: markdownStyleKey) }
    }

    /// Shown once, when macOS asks before reads.
    private(set) var accessCardSeen: Bool {
        didSet { UserDefaults.app.set(accessCardSeen, forKey: Self.accessCardKey) }
    }
    private(set) var copied: UUID?
    var refusal: (id: UUID, text: RefusalText)?

    /// Squashes and removals, newest last, for ⌘Z while the panel is open.
    @ObservationIgnored private var removed: [[Entry]] = []
    /// When each removal went, by its first copy, so ⌘Z takes the newest.
    @ObservationIgnored private var removedAt: [UUID: Date] = [:]
    /// Triage choices still on the library's undo list, newest last.
    @ObservationIgnored var triageUndos: [(id: UUID, at: Date)] = []
    /// Brought back by ⌘Z: they don't roll off again until the panel closes.
    @ObservationIgnored private var restored: Set<UUID> = []
    /// Squashed since the last new copy: opening the panel doesn't pick the
    /// current copy up again, as it does on a fresh launch.
    @ObservationIgnored private var cleared = false
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastChange = NSPasteboard.general.changeCount
    #if DEBUG
    private static let launchChange = NSPasteboard.general.changeCount
    private static let testRun = CommandLine.arguments.contains("--store")
    #endif
    /// Our own Copy, which isn't a new copy to list.
    @ObservationIgnored private var ownChange: Int?
    @ObservationIgnored private var fixture = false
    /// A fixture's row drawn as if hovered, for --snapshot.
    @ObservationIgnored var hoveredForSnapshot: UUID?

    /// Kept across every scope.
    static let historySize = 20
    private static let accessCardKey = "clipboard.accessCardSeen"
    private static let lastFileKey = "clipboard.lastFile"
    private static let markdownStyleKey = "clipboard.markdownStyle"
    /// The agent map kept by 0.119's ★, `text` and `date`: listed again
    /// once, as a copy to Save as Reference, then forgotten.
    private static let savedMapKey = "clipboard.savedAgentMap"
    /// Cleared by Reset Panel State….
    static let keys = [accessCardKey, lastFileKey]

    init(library: Library) {
        self.library = library
        accessCardSeen = UserDefaults.app.bool(forKey: Self.accessCardKey)
        // Copies aren't kept across launches, so neither are their images.
        ClipImageStore.clear()
        // Copy for Claude's copies from a day ago or more.
        Task.detached(priority: .utility) { Self.pruneClaudeCopies() }
        #if DEBUG
        _ = Self.launchChange
        loadFixture()
        #endif
        if !fixture, let kept = UserDefaults.app.dictionary(forKey: Self.savedMapKey),
           let text = kept["text"] as? String, let date = kept["date"] as? Double {
            let entry = Entry(text: text, date: Date(timeIntervalSince1970: date))
            if entry.agents != nil { entries = [entry] }
            UserDefaults.app.removeObject(forKey: Self.savedMapKey)
        }
    }

    func reset() {
        accessCardSeen = false
        UserDefaults.app.removeObject(forKey: Self.lastFileKey)
    }

    // MARK: Watching

    /// macOS lets the app read without asking: Allow, in System Settings ›
    /// Privacy & Security › Paste from Other Apps.
    var canRead: Bool { NSPasteboard.general.accessBehavior == .alwaysAllow }

    /// What macOS says about reading, refreshed on each poll so the cards
    /// follow a change made in System Settings. Until macOS has asked once
    /// it's `.default`, and the app isn't in Paste from Other Apps yet
    /// (AppKit's NSPasteboard.h).
    private(set) var access = NSPasteboard.general.accessBehavior

    /// The panel opened: pick up the current copy, then poll while it's open.
    func start() {
        guard timer == nil, !fixture else { return }
        check(force: entries.isEmpty && !cleared)
        let poll = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        // Common modes: it keeps polling while a menu is open or a scroll tracks.
        RunLoop.main.add(poll, forMode: .common)
        timer = poll
    }

    /// The panel went away: ⌘Z can't bring squashed copies back after this,
    /// except those a squash notice still shows, whose Undo works until its
    /// minute is up. With Keep copies while the panel is closed, and Allow,
    /// it keeps watching.
    func stop() {
        let noticed = notices?.live(.copies)?.parts.reduce(into: Set<UUID>()) { $0.formUnion($1.copies) } ?? []
        removed = removed.filter { !Set($0.map(\.id)).isDisjoint(with: noticed) }
        restored = []
        pruneImages()
        guard !keepsWatching else { return }
        timer?.invalidate()
        timer = nil
    }

    /// Keep copies while the panel is closed is on, and macOS lets the app
    /// read without asking; without Allow it would alert on every copy.
    var keepsWatching: Bool { Preferences.shared.keepCopiesClosed && canRead }

    /// At launch, and when the setting changes: watching with the panel
    /// closed starts or stops. `panelOpen` keeps it going while the panel's up.
    func watchWhileClosed(panelOpen: Bool) {
        if keepsWatching { start() } else if !panelOpen { stop() }
    }

    // MARK: Squashing

    /// Squash Clipboard Copies: the list in view goes (a project scope's copies, or
    /// all of them). The system clipboard keeps what was copied.
    func squash(in project: RootPath?) {
        let going = entries(in: project)
        guard !going.isEmpty || waiting != nil else { return }
        if !going.isEmpty {
            push(going)
            notices?.add(.copies, .init(count: going.count, automatic: false, copies: Set(going.map(\.id))))
        }
        let ids = Set(going.map(\.id))
        entries.removeAll { ids.contains($0.id) }
        if project == nil || waiting?.project == project { waiting = nil }
        cleared = true
        expanded = nil
    }

    /// The copies Squash in Today would take: the scope's, but not the
    /// newest, an opened one, or a Q&A copy with questions unanswered
    /// (question 17 of 2026-10-28).
    func oldCopies(in project: RootPath?) -> [Entry] {
        guard let newest = entries.first?.id else { return [] }
        return entries(in: project).filter { $0.id != newest && $0.id != expanded && !$0.answering && !$0.stays }
    }

    /// Squash in Today's copies: they go, and their ids come back for the
    /// notice. The system clipboard keeps what was copied.
    func squashOld(in project: RootPath?) -> Set<UUID> {
        let going = oldCopies(in: project)
        guard !going.isEmpty else { return [] }
        let ids = Set(going.map(\.id))
        push(going)
        entries.removeAll { ids.contains($0.id) }
        return ids
    }

    /// Copies roll off once Settings › Clipboard › Squash clipboard copies'
    /// delay has passed since they were copied, as finished tasks do
    /// (docs/design/clipboard.md, Squash details decided). An opened tile,
    /// a copy with questions or triage items still to answer, and the newest
    /// copy when it's from a session stay until they're none of those; a
    /// copy that `stays` always does. A plain newest copy goes like any other. The notice's Undo, or ⌘Z, brings them
    /// back (question 71).
    func squashDue(now: Date = Date()) {
        guard !fixture, let newest = entries.first?.id else { return }
        let delay = Preferences.shared.squashCopies
        let due = entries.filter { entry in
            !(entry.id == newest && entry.fromSession) && entry.id != expanded && !entry.answering && !entry.stays
                && !restored.contains(entry.id)
                && delay.clears(doneAt: entry.date) <= now
        }
        guard !due.isEmpty else { return }
        let ids = Set(due.map(\.id))
        push(due)
        entries.removeAll { ids.contains($0.id) }
        notices?.add(.copies, .init(count: due.count, automatic: true, copies: ids))
    }

    /// Remove, on one copy's right-click menu.
    func remove(_ entry: Entry) {
        guard entries.contains(where: { $0.id == entry.id }) else { return }
        push([entry])
        entries.removeAll { $0.id == entry.id }
        if expanded == entry.id { expanded = nil }
    }

    /// ⌘Z on the Clipboard tab: the last squash or removal comes back, in
    /// its place by when it was copied. False when there's none to undo.
    func undo() -> Bool {
        // The newest first (question 44): a triage choice made since the
        // last removal is the library's to undo.
        if let choice = triageUndos.last, choice.at > removedAt[removed.last?.first?.id ?? UUID()] ?? .distantPast { return false }
        guard let back = removed.popLast() else { return false }
        notices?.undid(copies: Set(back.map(\.id)))
        restore(back)
        return true
    }

    /// A squash's copies back out of turn: the squash notice's Undo.
    func undo(copies ids: Set<UUID>) {
        guard let at = removed.lastIndex(where: { !Set($0.map(\.id)).isDisjoint(with: ids) }) else { return }
        restore(removed.remove(at: at))
    }

    /// A squash or removal on the undo stack, with when it went.
    private func push(_ going: [Entry]) {
        removed.append(going)
        if let first = going.first?.id { removedAt[first] = .now }
    }

    private func restore(_ back: [Entry]) {
        restored.formUnion(back.map(\.id))
        let present = Set(entries.map(\.original))
        entries = (entries + back.filter { !present.contains($0.original) }).sorted { $0.date > $1.date }
        trim()
    }

    private func check(force: Bool = false) {
        squashDue()
        let pasteboard = NSPasteboard.general
        if pasteboard.accessBehavior != access { access = pasteboard.accessBehavior }
        // Denied, a click couldn't read a copy either, so none waits.
        if access == .alwaysDeny {
            waiting = nil
            return
        }
        let change = pasteboard.changeCount
        guard force || change != lastChange else { return }
        lastChange = change
        #if DEBUG
        // A test run (--store) is its own: what was on the clipboard when it
        // started isn't listed, only what's copied while it runs.
        if Self.testRun, change == Self.launchChange { return }
        #endif
        // A new copy replaces whatever was waiting: a click must never read
        // something newer than the copy it shows (a password, say).
        waiting = nil
        let types = pasteboard.types ?? []
        if change == ownChange || Self.isPrivate(types) { return }
        guard let kind = Self.kind(of: types) else { return }
        if canRead {
            read(pasteboard)
        } else if kind != .text {
            waiting = Waiting(kind: kind == .files ? "a file" : "an image", changeCount: change, project: currentProject())
        } else {
            waiting = Waiting(kind: "text", changeCount: change, project: currentProject())
            Task { [weak self] in
                // Detection doesn't prompt (spikes/clipboard).
                nonisolated(unsafe) let board = NSPasteboard.general
                let found = (try? await board.detectedPatterns(for: [\.probableWebURL, \.number])) ?? []
                let kind = found.contains(\.probableWebURL) ? "a link" : found.contains(\.number) ? "a number" : "text"
                if self?.waiting?.changeCount == change { self?.waiting?.kind = kind }
            }
        }
    }

    /// A click on the waiting copy: reading it is the user's say, and macOS
    /// asks first.
    func readWaiting() {
        guard let noticed = waiting else { return }
        waiting = nil
        // Only the copy it showed: anything copied since is checked afresh.
        guard NSPasteboard.general.changeCount == noticed.changeCount else { return check(force: true) }
        read(NSPasteboard.general, project: noticed.project) { [weak self] in
            guard let self else { return }
            expanded = entries.first?.id
            if !entries.isEmpty { entries[0].unopened = false }
        }
    }

    /// Password managers mark what they copy; it's never read or listed.
    private static func isPrivate(_ types: [NSPasteboard.PasteboardType]) -> Bool {
        types.contains { $0.rawValue == "org.nspasteboard.ConcealedType" || $0.rawValue == "org.nspasteboard.TransientType" }
    }

    /// Reads the copy and lists it; `then` runs once it's listed. An image or
    /// a file is made ready off the main thread, so it's listed a moment later.
    private func read(_ pasteboard: NSPasteboard, project: RootPath?? = nil, then: (() -> Void)? = nil) {
        let types = pasteboard.types ?? []
        if Self.isPrivate(types) { return }
        if let kind = Self.kind(of: types), kind != .text {
            let project = project ?? currentProject()
            readMedia(pasteboard, kind: kind, types: types) { [weak self] media in
                guard let self else { return }
                cleared = false
                add(Entry(media: media.media, key: media.key, project: project))
                then?()
            }
            return
        }
        let plain = pasteboard.string(forType: .string)
        // An annotation says where it goes, first on the pasteboard, then on
        // its ␣⌘ line; one that matches nothing goes to All copies. Without
        // one, the place in view.
        let annotation = pasteboard.string(forType: Self.scopeType) ?? plain.flatMap { CopyMarker.parse($0)?.scope }
        let filed = annotation.flatMap(place(annotated:))
        // An agent map is about every project, so it's in All copies only.
        let everywhere = plain.flatMap(CopyMarker.parse)?.kind == CopyMarker.agents
        let project = everywhere ? nil : annotation != nil ? filed : project ?? currentProject()
        var entry: Entry?
        if let rich = Self.attributed(from: pasteboard), let text = plain ?? Optional(rich.string) {
            let runs = Self.runs(rich)
            if runs.contains(where: { $0.link != nil || $0.bold || $0.italic }) {
                entry = Entry(text: ClipFormats.markdown(runs), original: text, rich: true,
                              links: runs.contains { $0.link != nil }, project: project,
                              unindentByDefault: Preferences.shared.unindentByDefault, unindentMode: Preferences.shared.unindentMode,
                              linkParameters: Preferences.shared.linkParameters)
            }
        }
        if entry == nil, let plain, !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            entry = Entry(text: plain, project: project, unindentByDefault: Preferences.shared.unindentByDefault, unindentMode: Preferences.shared.unindentMode,
                          linkParameters: Preferences.shared.linkParameters)
        }
        guard var entry else { return }
        if filed == nil, let annotation {
            entry.unfiled = CopyMarker.isPath(annotation) ? (annotation as NSString).lastPathComponent : annotation
        }
        cleared = false
        add(entry)
    }

    func add(_ entry: Entry) {
        // The same text copied again moves to the top, into the scope it's copied in now.
        entries.removeAll { $0.original == entry.original }
        entries.insert(entry, at: 0)
        if let questions = entry.questions {
            QuestionLog.arrived(entry.id, questions: questions, filedFolder: entry.project.map(library.folder(of:)), home: Self.home)
        }
        trim()
    }

    /// The history's cap.
    private func trim() {
        // The oldest go first; a copy that stays never counts against the cap.
        var over = entries.count { !$0.stays } - Self.historySize
        while over > 0, let last = entries.lastIndex(where: { !$0.stays }) {
            entries.remove(at: last)
            over -= 1
        }
        pruneImages()
    }

    // MARK: Images and files

    /// An image or Finder files from the pasteboard, with the key that
    /// finds the same copy again. An image over 20 MB isn't kept. The
    /// pasteboard is read here; converting, hashing, keeping and decoding
    /// happen off the main thread (an image can be 200 MB), then `done` runs
    /// on it (CR-7).
    private func readMedia(_ pasteboard: NSPasteboard, kind: Kind, types: [NSPasteboard.PasteboardType],
                           done: @escaping @MainActor ((media: ClipMedia, key: String)) -> Void) {
        let front = NSWorkspace.shared.frontmostApplication
        let source = front?.processIdentifier == getpid() ? nil : front?.localizedName
        switch kind {
        case .files:
            let urls = (pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
            guard !urls.isEmpty else { return }
            let key = "file:" + urls.map(\.path).joined(separator: "\n")
            Task {
                let decoded = await Task.detached(priority: .userInitiated) { Self.decodedFile(urls) }.value
                done((.files(Self.files(urls, decoded: decoded)), key))
            }
        case .image:
            guard let (data, type) = ClipImageStore.rawImage(from: pasteboard) else { return }
            let screenshot = !types.contains(.html)
            Task {
                let prepared = await Task.detached(priority: .userInitiated) { ClipImageStore.prepare(data, type: type) }.value
                switch prepared {
                case .image(let url, let bytes, let key, let decoded)?:
                    done((.image(ClipImage.make(decoded, url: url, bytes: bytes, screenshot: screenshot, source: source)), key))
                case .tooLarge(let bytes, let key)?:
                    done((.tooLarge(bytes: bytes), key))
                case nil:
                    break
                }
            }
        case .text:
            break
        }
    }

    /// A single Finder image file, decoded for its thumbnail: off the main thread.
    nonisolated private static func decodedFile(_ urls: [URL]) -> (decoded: ClipImage.Decoded, bytes: Int)? {
        guard urls.count == 1, let url = urls.first, UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true,
              let imageSource = CGImageSourceCreateWithURL(url as CFURL, nil),
              let decoded = ClipImage.Decoded(imageSource) else { return nil }
        return (decoded, (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
    }

    /// Finder files: the first one's thumbnail when it's an image.
    static func files(_ urls: [URL]) -> ClipFiles {
        files(urls, decoded: decodedFile(urls))
    }

    private static func files(_ urls: [URL], decoded: (decoded: ClipImage.Decoded, bytes: Int)?) -> ClipFiles {
        var files = ClipFiles(urls: urls)
        if let decoded, let url = urls.first {
            var image = ClipImage.make(decoded.decoded, url: url, bytes: decoded.bytes, screenshot: false, source: nil)
            image.half = false
            files.image = image
        }
        return files
    }

    /// Kept images no copy, listed or waiting on ⌘Z, still holds go.
    private func pruneImages() {
        guard !fixture else { return }
        let held = (entries + removed.flatMap(\.self)).compactMap { entry -> URL? in
            if case .image(let image)? = entry.media { return image.url }
            return nil
        }
        ClipImageStore.prune(keeping: Set(held))
    }

    /// Half Size and JPEG: like the text chips, they change only what Copy
    /// and Save to Post write.
    func toggleHalf(_ entry: Entry) { setOptions(entry) { $0.half.toggle() } }
    func toggleJPEG(_ entry: Entry) { setOptions(entry) { $0.jpeg.toggle() } }

    private func setOptions(_ entry: Entry, _ change: (inout ClipImage) -> Void) {
        guard let at = entries.firstIndex(where: { $0.id == entry.id }), var media = entries[at].media else { return }
        switch media {
        case .image(var image):
            change(&image)
            media = .image(image)
        case .files(var files):
            guard var image = files.image else { return }
            change(&image)
            files.image = image
            media = .files(files)
        case .tooLarge:
            return
        }
        entries[at].media = media
        measure(entries[at])
    }

    /// Works out the size the options make, once each, for the tile's line.
    func measure(_ entry: Entry) {
        guard let image = entry.media?.image, image.made[image.options] == nil else { return }
        let options = image.options
        let id = entry.id
        let (url, type, pixels) = (image.url, image.type, image.pixels)
        Task.detached(priority: .userInitiated) {
            guard let made = ClipImage.render(url, type: type, pixels: pixels, options: options) else { return }
            let measured = ClipImage.Made(pixels: made.pixels, bytes: made.data.count)
            await MainActor.run { [weak self] in
                guard let self, let at = entries.firstIndex(where: { $0.id == id }) else { return }
                switch entries[at].media {
                case .image(var image)?:
                    image.made[options] = measured
                    entries[at].media = .image(image)
                case .files(var files)?:
                    files.image?.made[options] = measured
                    entries[at].media = .files(files)
                default: break
                }
            }
        }
    }

    /// Copy on an image: what its options make, as PNG or JPEG (and TIFF,
    /// for apps that take only that). On Finder files: the files, as Finder
    /// puts them. Our own copy, so it isn't listed again.
    private func copyMedia(_ entry: Entry) {
        guard let media = entry.media else { return }
        let pasteboard = NSPasteboard.general
        switch media {
        case .files(let files):
            pasteboard.clearContents()
            pasteboard.writeObjects(files.urls as [NSURL])
        case .image(let image):
            guard let made = ClipImage.render(image.url, type: image.type, pixels: image.pixels, options: image.options) else {
                NSSound.beep()
                return
            }
            pasteboard.clearContents()
            let item = NSPasteboardItem()
            item.setData(made.data, forType: image.options.jpeg || image.ext == "jpg" ? NSPasteboard.PasteboardType(UTType.jpeg.identifier) : .png)
            if let tiff = NSImage(data: made.data)?.tiffRepresentation { item.setData(tiff, forType: .tiff) }
            pasteboard.writeObjects([item])
        case .tooLarge:
            return
        }
        markOwn(pasteboard)
        flash(\.copied, entry.id)
    }

    /// The pasteboard's change is the app's own, so it isn't listed as a new copy.
    private func markOwn(_ pasteboard: NSPasteboard) {
        ownChange = pasteboard.changeCount
        lastChange = ownChange ?? lastChange
    }

    /// A control's "Copied", for a moment: `value` in `state` for 1.2 s,
    /// unless another copy has taken its place by then.
    func flash<Value: Equatable>(_ state: ReferenceWritableKeyPath<ClipboardController, Value?>, _ value: Value) {
        self[keyPath: state] = value
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            if self[keyPath: state] == value { self[keyPath: state] = nil }
        }
    }

    /// Open on an image: in Preview, as it was copied.
    func openImage(_ entry: Entry) {
        guard let image = entry.media?.image else { return }
        let preview = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Preview")
        if let preview {
            NSWorkspace.shared.open([image.url], withApplicationAt: preview, configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.open(image.url)
        }
    }

    func revealFiles(_ entry: Entry) {
        guard case .files(let files)? = entry.media else { return }
        NSWorkspace.shared.activateFileViewerSelecting(files.urls)
    }

    /// Copy Path: each file's path, a line each, as text.
    func copyPath(_ entry: Entry) {
        guard case .files(let files)? = entry.media else { return }
        writeOwn(files.urls.map(\.path).joined(separator: "\n"), project: nil)
        flash(\.pathCopied, entry.id)
    }

    private(set) var pathCopied: UUID?
    /// Copy for Claude's "Copied", for a moment.
    var claudeCopied: UUID?

    static func attributed(from pasteboard: NSPasteboard) -> NSAttributedString? {
        if let data = pasteboard.data(forType: .rtf) {
            return NSAttributedString(rtf: data, documentAttributes: nil)
        }
        if let data = pasteboard.data(forType: .html) {
            return NSAttributedString(html: data, documentAttributes: nil)
        }
        return nil
    }

    static func runs(_ text: NSAttributedString) -> [ClipFormats.Run] {
        var runs: [ClipFormats.Run] = []
        text.enumerateAttributes(in: NSRange(location: 0, length: text.length)) { attributes, range, _ in
            let traits = (attributes[.font] as? NSFont)?.fontDescriptor.symbolicTraits ?? []
            let link = (attributes[.link] as? URL)?.absoluteString ?? attributes[.link] as? String
            runs.append(ClipFormats.Run(text.attributedSubstring(from: range).string, bold: traits.contains(.bold),
                                        italic: traits.contains(.italic), link: link))
        }
        return runs
    }

    // MARK: Actions

    func toggleRow(_ entry: Entry) {
        refusal = nil
        capturing = nil
        saving = nil
        savingToPost = nil
        expanded = expanded == entry.id ? nil : entry.id
        if let index = entries.firstIndex(where: { $0.id == entry.id }) { entries[index].unopened = false }
        if expanded == entry.id { measure(entry) }
    }

    /// Any "␣⌘ Questions" copy waiting to be opened, for the tab's dot.
    var hasUnopenedQuestions: Bool { entries.contains(where: \.unopened) }

    func toggle(_ transform: ClipTransform, on entry: Entry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        // Unindent steps through its three modes, then turns off.
        if transform == .unindent, entries[index].on.contains(.unindent) {
            let next = entries[index].unindent.next
            if next == entries[index].analysis.unindent { entries[index].on.remove(.unindent) }
            entries[index].unindent = next
            showsOriginal.remove(entry.id)
            return
        }
        entries[index].on = ClipTransform.toggling(transform, in: entries[index].on)
        showsOriginal.remove(entry.id)
    }

    /// The Format chip's menu: `format` checked, the others it clashes with off.
    func setFormat(_ format: ClipTransform, on entry: Entry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        if !entries[index].on.contains(format) { entries[index].on = ClipTransform.toggling(format, in: entries[index].on) }
        showsOriginal.remove(entry.id)
    }

    /// The Format chip's Off: no format on.
    func formatOff(_ entry: Entry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[index].on.subtract(ClipTransform.formats)
        showsOriginal.remove(entry.id)
    }

    /// The Q&A chip: a view of the copy's questions, not a transform.
    func toggleQA(_ entry: Entry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[index].qa.toggle()
    }

    /// A quick answer's chip: picks it, or clears it when it's the one picked.
    func choose(_ choice: String, for question: Int, in entry: Entry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        var answer = entries[index].answers[question] ?? QuestionList.Answer()
        answer.choice = answer.choice == choice ? nil : choice
        entries[index].answers[question] = answer
    }

    func setNote(_ note: String, for question: Int, in entry: Entry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        #if DEBUG
        // What typing reached the note, for --trace-windows (the pencil's focus, 0.85.4).
        if CommandLine.arguments.contains("--trace-windows") { NSLog("[windows] note %ld: %@", question, note) }
        #endif
        entries[index].answers[question, default: QuestionList.Answer()].note = note
    }

    // MARK: Triage

    /// The plan a triage copy's Plan and Later go to: its project's PLAN.md.
    func planFile(for entry: Entry) -> RootPath? {
        entry.project.map { RootPath(root: $0.root, path: $0.path.isEmpty ? "PLAN.md" : $0.path + "/PLAN.md") }
    }

    /// A triage chip (docs/design/clipboard.md, Triage lists, decided): Plan
    /// writes the item into the list's phase of the project's PLAN.md, made
    /// after its last phase by the first Plan; Later writes it under
    /// `## Future`; Drop writes nothing. Another chip moves it; the one
    /// already picked takes it back out. Each is one ⌘Z, the copy's choice
    /// with it.
    func sort(_ index: Int, as choice: TriageChoice, in entry: Entry) {
        guard let list = entry.triage, list.items.indices.contains(index) else { return }
        let was = entry.decided[index]
        let now: TriageChoice? = was == choice ? nil : choice
        let item = list.items[index].text
        let oldPhase = entry.phase
        var newPhase = entry.phase
        var changes: [FileChange] = []
        refusal = nil
        if [was, now].contains(where: { $0 == .plan || $0 == .later }) {
            guard let file = planFile(for: entry), let url = url(of: file) else {
                refusal = (entry.id, RefusalText(message: "This copy isn't filed under a project, so there's no plan to write to."))
                return
            }
            let title = list.title
            let existing = try? String(contentsOf: url, encoding: .utf8)
            if now == .plan {
                // The phase, worked out now for the copy to remember; the
                // write works it out again from the file as it stands.
                newPhase = TriagePlan.plan(item, title: title, joining: oldPhase, in: existing ?? Self.newPlan).phase
            }
            let joining = oldPhase
            let edit: @Sendable (String) -> String? = { text in
                var text = text
                if was == .plan || was == .later {
                    guard let out = TriagePlan.removing(item, phase: was == .plan ? joining : nil, in: text) else { return nil }
                    text = out
                }
                switch now {
                case .plan?: text = TriagePlan.plan(item, title: title, joining: joining, in: text).text
                case .later?: text = TriagePlan.later(item, in: text)
                case .drop?, nil: break
                }
                return text
            }
            if existing != nil {
                changes = [FileChange(file, .edit { text in
                    edit(text).map { .success($0) } ?? .failure(.notApplicable("It's no longer in the plan."))
                })]
            } else if let created = edit(Self.newPlan) {
                changes = [FileChange(file, .create(created))]
            }
        }
        let id = entry.id
        let apply: @MainActor (TriageChoice?, String?) -> Void = { [weak self] choice, phase in
            guard let self, let at = entries.firstIndex(where: { $0.id == id }) else { return }
            entries[at].decided[index] = choice
            entries[at].phase = phase
            entries[at].unfolded.remove(index)
        }
        Task {
            if !changes.isEmpty {
                let label = now.map { "Triage \($0.title)" } ?? "Triage"
                if let refused = await library.perform(label, changes) {
                    if let message = RefusalText(refused, rootName: { _ in nil }) { refusal = (id, message) }
                    return
                }
            }
            apply(now, newPhase)
            let undoID = UUID()
            triageUndos.append((undoID, .now))
            // Weakly: the undo list outlives any one copy.
            library.recordAppSide(withWrite: !changes.isEmpty) { [weak self] in
                self?.triageUndos.removeAll { $0.id == undoID }
                apply(was, oldPhase)
            }
        }
    }

    /// The projects a triage copy can be filed under, named as on Tasks.
    var fileUnderChoices: [(name: String, project: RootPath)] {
        library.snapshot.map { TaskList.scopes(in: $0).compactMap { entry in
            if case .project(let ref) = entry.scope { (entry.name, ref) } else { nil }
        } } ?? []
    }

    /// A triage copy with no project, filed under one from its menu
    /// (question 39), so Plan and Later have a plan to go to. It can move
    /// until something's written there.
    func fileUnder(_ project: RootPath, _ entry: Entry) {
        guard let at = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[at].project = project
        entries[at].unfiled = nil
        entries[at].filedByHand = true
        if refusal?.id == entry.id { refusal = nil }
    }

    /// A plan made by a triage list's first Plan or Later, before either.
    nonisolated static let newPlan = "# Plan\n"

    /// A sorted item's folded line, opened again to pick another choice.
    func unfold(_ index: Int, in entry: Entry) {
        guard let at = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[at].unfolded.insert(index)
    }

    func setTriageNote(_ note: String, for index: Int, in entry: Entry) {
        guard let at = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[at].notes[index] = note
    }

    /// Copy Summary: "3. Plan" lines in the copy's own numbering, with any
    /// note after a comma, as the app's own copy.
    func copySummary(_ entry: Entry) {
        guard let list = entry.triage else { return }
        let text = list.items.indices.compactMap { index -> String? in
            let note = entry.notes[index]?.trimmingCharacters(in: .whitespaces) ?? ""
            guard let choice = entry.decided[index] else {
                return note.isEmpty ? nil : "\(list.items[index].number). \(note)"
            }
            return "\(list.items[index].number). \(choice.title)" + (note.isEmpty ? "" : ", \(note)")
        }.joined(separator: "\n")
        guard !text.isEmpty else { return }
        writeOwn(text, project: entry.project)
        flash(\.answersCopied, entry.id)
    }

    /// The app's own copy, so it isn't listed as a new one.
    func writeOwn(_ text: String, project: RootPath?) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        if let project { pasteboard.setString(library.folder(of: project), forType: Self.scopeType) }
        markOwn(pasteboard)
    }

    /// Copy Answers: "N. answer" lines, as the app's own copy, so it isn't
    /// listed as a new one.
    func copyAnswers(_ entry: Entry) {
        guard let questions = entry.questions else { return }
        let text = questions.answers(entry.answers)
        guard !text.isEmpty else { return }
        writeOwn(text, project: entry.project)
        QuestionLog.answered(entry.id, by: .copyAnswers, questions: questions, answers: entry.answers)
        flash(\.answersCopied, entry.id)
    }

    private(set) var answersCopied: UUID?

    /// Answers sent to a session, by copy: what was sent, the file holding
    /// them, and whether that file's still waiting to be read.
    private(set) var sentAnswers: [UUID: (text: String, file: URL, waiting: Bool)] = [:]

    /// Whether a copy's answers can go to a session: it came from one, and
    /// its ␣⌘ line or filing says which folder that's in.
    func canSendAnswers(_ entry: Entry) -> Bool {
        answerDrop(entry) != nil
    }

    private func answerDrop(_ entry: Entry) -> AnswerDrop? {
        guard let questions = entry.questions, questions.isMarked else { return nil }
        return AnswerDrop.make(caption: questions.caption, answers: questions.answers(entry.answers),
                               filedFolder: entry.project.map(library.folder(of:)), home: Self.home, at: .now)
    }

    /// The Send to Session button's word for where these answers stand.
    func sendTitle(_ entry: Entry) -> String {
        guard let sent = sentAnswers[entry.id], sent.text == entry.questions?.answers(entry.answers) else { return "Send to Session" }
        return sent.waiting ? "Waiting for Session" : "Session Has Them"
    }

    /// Send to Session: the session reads them before its next prompt, through
    /// Space Command for Claude Code. Answers sent again replace ones not read.
    func sendAnswers(_ entry: Entry) {
        guard let drop = answerDrop(entry) else { return }
        if let old = sentAnswers[entry.id], old.waiting { try? FileManager.default.removeItem(at: old.file) }
        guard let file = AnswerDrops.write(drop) else {
            NSSound.beep()
            return
        }
        sentAnswers[entry.id] = (drop.answers, file, true)
        if let questions = entry.questions {
            QuestionLog.answered(entry.id, by: .sendToSession, questions: questions, answers: entry.answers)
        }
        Task { [weak self] in
            // Until the hook takes it, or it's replaced.
            while AnswerDrops.isWaiting(file) {
                try? await Task.sleep(for: .seconds(2))
            }
            guard let self, sentAnswers[entry.id]?.file == file else { return }
            sentAnswers[entry.id]?.waiting = false
            QuestionLog.taken(entry.id)
        }
    }

    /// The Q&A note open for editing: one at a time, by copy and question index.
    var editingNote: (entry: UUID, question: Int)?

    /// The Format chip's menu (docs/design/clipboard.md, the naming pass):
    /// the formats `offered`, the one on checked, then Markdown's styles
    /// that are on in Settings › Clipboard while Markdown is, then Off.
    func formatMenu(_ entry: Entry, offered: [ClipTransform]) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        if offered.count > 1 {
            for format in offered {
                let item = ClosureMenuItem(title: format.title) { [weak self] in
                    self?.setFormat(format, on: entry)
                }
                item.state = entry.on.contains(format) ? .on : .off
                menu.addItem(item)
            }
        }
        if entry.on.contains(.markdown) {
            if offered.count > 1 { menu.addItem(.separator()) }
            menu.addItem(.sectionHeader(title: "Markdown Style"))
            for style in MarkdownStyle.allCases {
                let item = ClosureMenuItem(title: style.title) { [weak self] in
                    self?.markdownStyle = style
                    self?.showsOriginal.remove(entry.id)
                }
                item.state = style == markdownStyle ? .on : .off
                menu.addItem(item)
            }
        }
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "Off") { [weak self] in
            self?.formatOff(entry)
        })
        return menu
    }

    /// Copy: plain (Markdown), HTML and rich text at once, so each app takes
    /// the format it understands. A verbatim result is a monospaced block.
    func copy(_ entry: Entry) {
        if entry.media != nil { return copyMedia(entry) }
        let pasteboard = NSPasteboard.general
        Self.write(result(entry), to: pasteboard, scope: entry.project.map(library.folder(of:)))
        markOwn(pasteboard)
        flash(\.copied, entry.id)
    }

    /// What Open opens for a copy that's one link or one path: the link, as
    /// Clean Link leaves it, in its app (a browser, Mail); a file or folder
    /// through the usual editor order (docs/design/clipboard.md, Copied URLs).
    enum OpenTarget: Equatable {
        case link(URL)
        case file(URL)
    }

    func openTarget(_ entry: Entry) -> OpenTarget? {
        let text = result(entry).trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = LinkCleaner.link(in: text) { return .link(url) }
        guard !entry.isRich, !text.isEmpty, !text.contains(where: \.isNewline) else { return nil }
        let path: String
        if text.hasPrefix("file://"), let url = URL(string: text), url.isFileURL {
            path = url.path(percentEncoded: false)
        } else if text.hasPrefix("/") || text.hasPrefix("~/") {
            path = (text as NSString).expandingTildeInPath
        } else {
            return nil
        }
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        return .file(URL(filePath: path))
    }

    /// Open: never on its own, only from the row's button.
    func open(_ target: OpenTarget, with opener: Opener) {
        switch target {
        case .link(let url):
            NSWorkspace.shared.open(url)
        case .file(let url):
            if url.hasDirectoryPath || (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                opener.open(folder: url, root: nil)
            } else {
                opener.open(url, root: nil)
            }
        }
    }

    /// What Copy writes for `entry`: its result in the style in use,
    /// without the transforms whose chips are hidden.
    func result(_ entry: Entry) -> String {
        entry.result(markdownStyle, hiding: Preferences.shared.hiddenTransforms, linkParameters: Preferences.shared.linkParameters)
    }

    /// `result` as plain (Markdown), HTML and rich text in one item, with
    /// the folder it's filed under, if any, as `scopeType`.
    static func write(_ result: String, to pasteboard: NSPasteboard, scope: String? = nil) {
        let html = ClipFormats.html(result)
        pasteboard.clearContents()
        let item = NSPasteboardItem()
        item.setString(result, forType: .string)
        item.setString(html, forType: .html)
        if let rich = NSAttributedString(html: Data(html.utf8), documentAttributes: nil),
           let rtf = rich.rtf(from: NSRange(location: 0, length: rich.length), documentAttributes: [:]) {
            item.setData(rtf, forType: .rtf)
        }
        if let scope { item.setString(scope, forType: scopeType) }
        pasteboard.writeObjects([item])
    }

    func startCapture(_ entry: Entry) {
        refusal = nil
        saving = nil
        savingToPost = nil
        capturing = entry.id
    }

    // MARK: Saved references

    func startSave(_ entry: Entry) {
        refusal = nil
        capturing = nil
        savingToPost = nil
        saving = entry.id
    }

    /// Where All copies saves: the top of a granted folder, the only one, or
    /// the one Settings › Clipboard › All copies save to names. Nil while
    /// there are several and none is picked, so the form asks.
    var allCopiesPlace: RootPath? {
        let roots = library.roots
        let root = roots.count == 1 ? roots[0].id
            : Preferences.shared.referencesFolder.flatMap { id in roots.contains { $0.id == id } ? id : nil }
        return root.map { RootPath(root: $0, path: "") }
    }

    /// A project's reference file: Settings › Tasks › Save references to,
    /// in its top folder; for All copies, a granted folder's (`allCopiesPlace`).
    func referenceFile(for project: RootPath) -> RootPath {
        let name = Preferences.shared.referencesName
        return RootPath(root: project.root, path: project.path.isEmpty ? name : project.path + "/" + name)
    }

    func url(of file: RootPath) -> URL? {
        library.url(of: file.root).map { $0.appending(path: file.path) }
    }

    func exists(_ file: RootPath) -> Bool {
        url(of: file).map { FileManager.default.fileExists(atPath: $0.path) } ?? false
    }

    /// Save as Reference: the copy as a `##` section at the end of the
    /// project's reference file, through the Writer. `creating` makes the
    /// file, which the form asks about first. An agent map takes the place
    /// of one saved before, so the file keeps only the latest. A folder
    /// picked in All copies is remembered.
    func save(title: String, from entry: Entry, to project: RootPath, allCopies: Bool = false) {
        let file = referenceFile(for: project)
        let text = result(entry)
        let map = entry.agents != nil
        let change = exists(file)
            ? FileChange(file, .edit { old in
                .success((map ? ReferenceFile.replacing(title: title, text: text, in: old, where: Self.isAgentMap) : nil)
                    ?? ReferenceFile.appending(title: title, text: text, to: old))
            })
            : FileChange(file, .create(ReferenceFile.newFile(title: title, text: text)))
        if allCopies, project.path.isEmpty, library.roots.count > 1 { Preferences.shared.referencesFolder = project.root }
        refusal = nil
        Task {
            guard let refused = await library.perform("Save as Reference", [change]) else {
                saving = nil
                return
            }
            if let message = RefusalText(refused, rootName: { _ in nil }) { refusal = (entry.id, message) }
        }
    }

    /// A saved item that's an agent map, which a newer one replaces.
    nonisolated static func isAgentMap(_ item: ReferenceFile.Item) -> Bool {
        AgentMap.parse(item.text) != nil
    }

    /// The items saved for a project, read again only when the file changes.
    func saved(in project: RootPath) -> [ReferenceFile.Item] {
        let file = referenceFile(for: project)
        guard let url = url(of: file),
              let date = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
        else { return [] }
        if let cached = savedCache[file], cached.date == date { return cached.items }
        guard let data = FileManager.default.contents(atPath: url.path), let text = String(data: data, encoding: .utf8)
        else { return [] }
        let items = ReferenceFile.items(in: text)
        savedCache[file] = (date, items)
        return items
    }

    /// A click on a saved item copies its text, as Copy writes it, filed
    /// under the project, or under nothing from All copies.
    func copy(_ item: ReferenceFile.Item, from project: RootPath, allCopies: Bool = false) {
        let pasteboard = NSPasteboard.general
        Self.write(item.text, to: pasteboard, scope: allCopies ? nil : library.folder(of: project))
        markOwn(pasteboard)
        flash(\.copiedSaved, "\(referenceFile(for: project).path):\(item.line)")
    }

    func isCopied(_ item: ReferenceFile.Item, in project: RootPath) -> Bool {
        copiedSaved == "\(referenceFile(for: project).path):\(item.line)"
    }

    /// Add as Item: the copy as a `#todo` or `#idea` in the file picked,
    /// through the Writer: a checkbox, or a tagged line where the file has
    /// no checkboxes.
    func add(_ text: String, idea: Bool, to file: RootPath, from entry: Entry) {
        let tagged = text + (idea ? " #idea" : "")
        guard let checkbox = NewTask.line(tagged) else { return }
        let bullet = "- " + checkbox.dropFirst("- [ ] ".count)
        refusal = nil
        UserDefaults.app.set(try? JSONEncoder().encode(file), forKey: Self.lastFileKey)
        let change = FileChange(file, .edit { text in
            let line = NewTask.usesCheckboxes(text) ? checkbox : bullet
            return NewTask.appending(line, to: text).map { .success($0) } ?? .failure(.notApplicable("Couldn't place it."))
        })
        Task {
            guard let refused = await library.perform(idea ? "Add Idea" : "Add Task", [change]) else {
                capturing = nil
                return
            }
            if let message = RefusalText(refused, rootName: { _ in nil }) { refusal = (entry.id, message) }
        }
    }

    /// The copies a scope shows: all of them for All, or one project's.
    func entries(in project: RootPath?) -> [Entry] {
        guard let project else { return entries }
        // Copies filed under a site before it had no place of its own
        // show under the project it sits in.
        return entries.filter { entry in entry.project.map { $0 == project || filed($0) == project } == true }
    }

    /// The copies the filter bar's choice and search leave: those with
    /// questions for Q&A, a link or a file path for Links; search matches
    /// a copy's text, every word, ignoring case.
    func entries(in project: RootPath?, showing show: PanelState.ClipShow, matching query: String) -> [Entry] {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace)
        return entries(in: project).filter { entry in
            switch show {
            case .qa: guard entry.questions != nil || entry.triage != nil else { return false }
            case .links: guard openTarget(entry) != nil else { return false }
            case .all, .saved: break
            }
            let text = entry.searchText.lowercased()
            return words.allSatisfy { text.contains($0) }
        }
    }

    /// The files a copy can go to: the last one used, then the copy's
    /// project's new-tasks file (Settings › Tasks › Add new tasks to) and its
    /// TODO.md, PLAN.md and BUGS.md, where they exist, then files holding
    /// open tasks, most recently changed first (docs/design/clipboard.md).
    func targetFiles(project: RootPath?) -> [RootPath] {
        guard let snapshot = library.snapshot else { return [] }
        let last = UserDefaults.app.data(forKey: Self.lastFileKey).flatMap { try? JSONDecoder().decode(RootPath.self, from: $0) }
        var own: [RootPath] = []
        if let project, let folder = library.url(of: project.root) {
            for name in [Preferences.shared.newTasksName, "TODO.md", "PLAN.md", "BUGS.md"] {
                let file = RootPath(root: project.root, path: project.path.isEmpty ? name : project.path + "/" + name)
                let path = folder.appending(path: file.path).path
                if FileManager.default.fileExists(atPath: path), !own.contains(file) { own.append(file) }
            }
        }
        let withTasks = Set(snapshot.items.filter { !$0.item.isDone && $0.item.kind != .idea }.map(\.file))
        let recent = withTasks.sorted { (snapshot.changed[$0] ?? .distantPast) > (snapshot.changed[$1] ?? .distantPast) }
        // The eight newest stay offered as before; the project's own files lead them.
        var files: [RootPath] = []
        for file in (last.map { [$0] } ?? []) + own + recent.prefix(8) where !files.contains(file) { files.append(file) }
        return files
    }

    /// A file as it reads in the picker: its path in its granted folder.
    func label(_ file: RootPath) -> String {
        let root = library.roots.first { $0.id == file.root }?.info.url.lastPathComponent
        return [root, file.path].compactMap(\.self).joined(separator: "/")
    }

    func dismissAccessCard(openSettings: Bool) {
        accessCardSeen = true
        if openSettings { openPasteSettings() }
    }

    /// System Settings › Privacy & Security › Paste from Other Apps.
    func openPasteSettings() { Self.openPasteSettings() }

    static func openPasteSettings() {
        // The Paste pane's deep link is unverified; Privacy & Security otherwise.
        let pane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Pasteboard")
        if let pane, NSWorkspace.shared.open(pane) { return }
        if let privacy = URL(string: "x-apple.systempreferences:com.apple.preference.security") { NSWorkspace.shared.open(privacy) }
    }

    #if DEBUG
    /// `--clipboard-fixture <file>`: rows from a JSON file instead of the
    /// clipboard, for snapshots. Each is `{"text": …, "minutesAgo": 4}`,
    /// with optional `"html"` for a rich copy, `"open": true` to start
    /// opened, `"hover": true` to draw it hovered, `"answers"` for its
    /// Q&A, `"qa": true` to turn Q&A on, `"note": N` to open a note,
    /// `"decided"` (and `"phase"`) for a triage copy's sorted items, and
    /// `"dot"` to show (or not) its unopened questions' dot, and an image
    /// or file in place of text (`mediaFixture`). A copy whose
    /// ␣⌘ line says "in <scope>" is filed there once the first scan is in,
    /// as a real copy is; `"project": "<name>"` files it under that project
    /// instead. The real clipboard isn't read.
    private func loadFixture() {
        let args = CommandLine.arguments
        guard let flag = args.firstIndex(of: "--clipboard-fixture"), flag + 1 < args.count,
              let data = FileManager.default.contents(atPath: args[flag + 1]),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return }
        fixture = true
        // Filed by name once there's a snapshot to find the project in.
        var filing: [(id: UUID, scope: String)] = []
        entries = rows.compactMap { row -> Entry? in
            let date = Date().addingTimeInterval(-60 * ((row["minutesAgo"] as? Double) ?? 0))
            if let html = row["html"] as? String, let rich = NSAttributedString(html: Data(html.utf8), documentAttributes: nil) {
                let runs = Self.runs(rich)
                return Entry(text: ClipFormats.markdown(runs), original: rich.string.trimmingCharacters(in: .whitespacesAndNewlines),
                             rich: true, links: runs.contains { $0.link != nil }, date: date)
            }
            guard var entry = Self.mediaFixture(row, date: date, beside: (args[flag + 1] as NSString).deletingLastPathComponent) ?? (row["text"] as? String).map({ Entry(text: $0, date: date) })
            else { return nil }
            // `"answers": {"70": {"choice": "Yes", "note": "…"}}`, by question number.
            if let given = row["answers"] as? [String: [String: String]], let questions = entry.questions {
                for (number, answer) in given {
                    guard let at = questions.questions.firstIndex(where: { String($0.number) == number }) else { continue }
                    entry.answers[at] = QuestionList.Answer(choice: answer["choice"], note: answer["note"] ?? "")
                }
            }
            // `"note": 72`: that question's note starts open, for --snapshot.
            if let number = row["note"] as? Int, let at = entry.questions?.questions.firstIndex(where: { $0.number == number }) {
                editingNote = (entry.id, at)
            }
            // `"decided": {"1": "plan", "3": "drop"}`: a triage copy's items
            // sorted, folded, by number; `"phase"` names the phase a Plan went to.
            if let given = row["decided"] as? [String: String], let triage = entry.triage {
                for (number, word) in given {
                    guard let at = triage.items.firstIndex(where: { String($0.number) == number }),
                          let choice = TriageChoice(word: word) else { continue }
                    entry.decided[at] = choice
                }
                entry.phase = row["phase"] as? String
            }
            // `"qa": true`: Q&A on for a copy without the marker.
            if row["qa"] as? Bool == true, entry.questions != nil { entry.qa = true }
            // `"dot"`: whether it waits with its Terracotta dot, whatever its text.
            if let dot = row["dot"] as? Bool { entry.unopened = dot }
            else if row["open"] as? Bool == true { entry.unopened = false }
            if let scope = (row["project"] as? String) ?? (row["text"] as? String).flatMap(CopyMarker.parse)?.scope {
                filing.append((entry.id, scope))
            }
            return entry
        }
        // --squash-due: the roll-off run once on the fixture's copies, what's
        // left printed, to check Squash clipboard copies offscreen.
        if args.contains("--squash-due") {
            fixture = false
            let before = entries.map(\.text)
            squashDue()
            let after = Set(entries.map(\.text))
            for text in before {
                FileHandle.standardError.write(Data("[squash] \(after.contains(text) ? "kept" : "went"): \(text.prefix(40))\n".utf8))
            }
            fixture = true
        }
        if !filing.isEmpty {
            Task { [weak self] in
                // Soon enough for --snapshot, which draws once the first scan is in.
                for _ in 0..<3000 where self?.library.snapshot == nil { try? await Task.sleep(for: .milliseconds(20)) }
                guard let self else { return }
                for (id, scope) in filing {
                    guard let at = entries.firstIndex(where: { $0.id == id }) else { continue }
                    if let place = place(annotated: scope) {
                        entries[at].project = place
                        entries[at].unfiled = nil
                    } else {
                        entries[at].unfiled = CopyMarker.isPath(scope) ? (scope as NSString).lastPathComponent : scope
                    }
                }
            }
        }
        // `"hover": true` draws that row as if the pointer were over it.
        if let hovered = rows.firstIndex(where: { $0["hover"] as? Bool == true }), entries.indices.contains(hovered) {
            hoveredForSnapshot = entries[hovered].id
        }
        // `"open": true` starts that row opened.
        if let open = rows.firstIndex(where: { $0["open"] as? Bool == true }), entries.indices.contains(open) {
            expanded = entries[open].id
            measure(entries[open])
            // `"saveToPost": true`: its Save to Post card open too.
            if rows[open]["saveToPost"] as? Bool == true { savingToPost = entries[open].id }
        }
    }

    /// A fixture's image or file: `"image": "<png>"` (with `"screenshot"`,
    /// `"source"`, `"half"`, `"jpeg"` and `"savedTo"`), `"file": "<path>"`
    /// as a Finder copy, or `"tooLarge": <MB>`. A relative path is read
    /// beside the fixture, so a committed fixture can carry its picture.
    private static func mediaFixture(_ row: [String: Any], date: Date, beside folder: String) -> Entry? {
        var entry: Entry?
        func resolved(_ key: String) -> String? {
            guard let path = row[key] as? String else { return nil }
            return path.hasPrefix("/") ? path : (folder as NSString).appendingPathComponent(path)
        }
        if let path = resolved("image"), let data = FileManager.default.contents(atPath: path),
           let imageSource = CGImageSourceCreateWithData(data as CFData, nil),
           var image = ClipImage.make(imageSource, url: URL(filePath: path), bytes: data.count,
                                      screenshot: row["screenshot"] as? Bool ?? true, source: row["source"] as? String) {
            if let half = row["half"] as? Bool { image.half = half }
            if let jpeg = row["jpeg"] as? Bool { image.jpeg = jpeg }
            entry = Entry(media: .image(image), key: "image:" + path, date: date)
        } else if let path = resolved("file") {
            entry = Entry(media: .files(files([URL(filePath: path)])), key: "file:" + path, date: date)
        } else if let megabytes = row["tooLarge"] as? Double {
            entry = Entry(media: .tooLarge(bytes: Int(megabytes * 1024 * 1024)), key: "large:\(megabytes)", date: date)
        }
        entry?.savedTo = row["savedTo"] as? String
        return entry
    }
    #endif
}
