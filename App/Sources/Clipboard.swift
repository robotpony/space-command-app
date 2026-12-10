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
        if Self.offersCopyForClaude { Task.detached(priority: .utility) { Self.pruneClaudeCopies() } }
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
        ownChange = pasteboard.changeCount
        lastChange = ownChange ?? lastChange
        flashCopied(entry.id)
    }

    private func flashCopied(_ id: UUID) {
        copied = id
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            if copied == id { copied = nil }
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
        pathCopied = entry.id
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            if pathCopied == entry.id { pathCopied = nil }
        }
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
        answersCopied = entry.id
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            if answersCopied == entry.id { answersCopied = nil }
        }
    }

    /// The app's own copy, so it isn't listed as a new one.
    func writeOwn(_ text: String, project: RootPath?) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        if let project { pasteboard.setString(library.folder(of: project), forType: Self.scopeType) }
        ownChange = pasteboard.changeCount
        lastChange = ownChange ?? lastChange
    }

    /// Copy Answers: "N. answer" lines, as the app's own copy, so it isn't
    /// listed as a new one.
    func copyAnswers(_ entry: Entry) {
        guard let questions = entry.questions else { return }
        let text = questions.answers(entry.answers)
        guard !text.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        if let project = entry.project { pasteboard.setString(library.folder(of: project), forType: Self.scopeType) }
        ownChange = pasteboard.changeCount
        lastChange = ownChange ?? lastChange
        QuestionLog.answered(entry.id, by: .copyAnswers, questions: questions, answers: entry.answers)
        answersCopied = entry.id
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            if answersCopied == entry.id { answersCopied = nil }
        }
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
        ownChange = pasteboard.changeCount
        lastChange = ownChange ?? lastChange
        copied = entry.id
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            if copied == entry.id { copied = nil }
        }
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
        ownChange = pasteboard.changeCount
        lastChange = ownChange ?? lastChange
        let key = "\(referenceFile(for: project).path):\(item.line)"
        copiedSaved = key
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            if copiedSaved == key { copiedSaved = nil }
        }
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

/// The Clipboard tab: the focus card (the project's, in a project scope),
/// the access card once when macOS asks before reads, then the scope's
/// copies, newest first.
struct ClipboardView: View {
    let state: PanelState
    let clipboard: ClipboardController
    let tasks: TasksController

    /// The project or site the tab is scoped to; nil for All copies.
    private var project: RootPath? {
        clipboard.place(named: state.scope(of: .clipboard))
    }

    var body: some View {
        let show = state.clipShow
        let entries = clipboard.entries(in: project, showing: show, matching: state.query)
        let filtered = show != .all || !state.query.isEmpty
        let place = project.map { clipboard.isSite($0) ? "site" : "project" } ?? ""
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Only once macOS has asked: before that, the app isn't in
                // Paste from Other Apps to change.
                if clipboard.access == .alwaysDeny {
                    AccessCard(clipboard: clipboard, denied: true)
                } else if clipboard.access == .ask, !clipboard.accessCardSeen {
                    AccessCard(clipboard: clipboard)
                }
                if show == .saved {
                    // A project's saved references, or in All copies the granted folder's.
                    let saved = (project ?? clipboard.allCopiesPlace).map { place in
                        (place, clipboard.saved(in: place).filter { SavedCard.matches($0, state.query) })
                    }
                    if let (place, items) = saved, !items.isEmpty {
                        SavedCard(project: place, items: items, allCopies: project == nil, clipboard: clipboard, tasks: tasks)
                    } else {
                        EmptyNote(text: !state.query.isEmpty ? "No saved items match."
                                  : "Nothing saved here yet. Save as Reference on a copy keeps it in REFERENCE.md.")
                    }
                } else if entries.isEmpty, filtered {
                    EmptyNote(text: !state.query.isEmpty ? "No copies match."
                              : show == .qa ? "No copies with questions." : "No copies with links or file paths.")
                } else if entries.isEmpty, clipboard.waiting == nil {
                    // Said plainly: what the tab watches, and when.
                    EmptyNote(text: clipboard.keepsWatching
                        ? (project == nil ? "Text copied to the clipboard shows here, with the panel open or closed."
                                          : "Text copied to the clipboard while this \(place) is in view shows here.")
                        : project == nil
                        ? "Text copied to the clipboard shows here, on any tab, while the panel is open."
                        : "Text copied to the clipboard while this \(place) is in view shows here. Copies made while the panel is closed aren't kept.")
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        if let waiting = clipboard.waiting, !filtered {
                            WaitingRow(waiting: waiting) { clipboard.readWaiting() }
                        }
                        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                            if index > 0 || (clipboard.waiting != nil && !filtered) {
                                Rectangle().fill(Palette.edge).frame(height: 1).padding(.horizontal, 8)
                            }
                            ClipRow(entry: entry, clipboard: clipboard, tasks: tasks, scope: project)
                        }
                    }
                    .padding(4)
                    .background(Palette.surface, in: .rect(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.edge))
                    // With Allow set, the line points to the switch that keeps copies with the panel closed.
                    Text(clipboard.keepsWatching ? "Text copied to the clipboard shows here, with the panel open or closed."
                         : clipboard.canRead ? "Text copied to the clipboard shows here while the panel is open. Turn on Keep copies while the panel is closed in Settings › Clipboard."
                         : "Text copied to the clipboard shows here while the panel is open.")
                        .font(Typeface.meta())
                        .foregroundStyle(Palette.faint)
                        .padding(.horizontal, 12)
                }
            }
            .padding(.vertical, 8)
            .dragsPanelBehind()
        }
        .scrollIndicators(.never)
        .fadesWhereCutOff()
        .padding(.top, -8)
        // A project scope leads with the project's focus, as in Posts.
        .pinned {
            TodaysFocus(state: state, tasks: tasks)
            if let picked = state.cardProject {
                ProjectCard(project: picked, state: state, tasks: tasks)
                    .id(picked)
            }
            // What a squash took, above the copies (question 71).
            if let notices = clipboard.notices {
                SquashNoticeLine(kind: .copies, notices: notices)
            }
        }
    }
}

/// Said once, plainly, after macOS has asked: it asks before every read,
/// and Allow, in Paste from Other Apps, stops it. Set to Deny, the tab can't
/// list anything, so that card stays until it's changed.
private struct AccessCard: View {
    let clipboard: ClipboardController
    var denied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(AttributedString.suggestion(denied
                ? "**Space Command is set to Deny in Paste from Other Apps,** so it can't list what you copy."
                : "**macOS asks every time an app reads what you copy.** Allow, in Paste from Other Apps, stops that for Space Command."))
                .font(Typeface.prose())
                .foregroundStyle(Palette.dim)
                .fixedSize(horizontal: false, vertical: true)
            ChoiceRow(choices: denied
                ? [Choice(title: "Open System Settings", help: "Open Paste from Other Apps in System Settings") { clipboard.openPasteSettings() }]
                : [Choice(title: "Not Now") { clipboard.dismissAccessCard(openSettings: false) },
                   Choice(title: "Open System Settings", help: "Open Paste from Other Apps in System Settings") { clipboard.dismissAccessCard(openSettings: true) }])
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            DashedCard(radius: 12)
                .stroke(Palette.sage.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
    }
}

/// A copy noticed but not read: a click reads it, and macOS asks first.
private struct WaitingRow: View {
    let waiting: ClipboardController.Waiting
    let read: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("New copy, \(waiting.kind)")
                .font(Typeface.body())
                .foregroundStyle(Palette.sage)
            Text("Click to read it. macOS asks first.")
                .font(Typeface.meta())
                .foregroundStyle(Palette.faint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .contentShape(.rect)
        .onTapGesture(perform: read)
        .accessibilityAddTraits(.isButton)
    }
}

/// A copy: two lines of it (mono unless it arrived as rich text, so its
/// indents and wraps show), then its age
/// and, in Sage, what the app noticed. A click opens the chips for this
/// copy, the suggested ones on, and the result with a Sage edge; a click on
/// the result shows the original. Nothing changes until Copy.
private struct ClipRow: View {
    let entry: ClipboardController.Entry
    let clipboard: ClipboardController
    let tasks: TasksController
    /// The project the tab is scoped to, which a save goes to.
    let scope: RootPath?
    @Environment(\.friendlyDate) private var dates
    @State private var hovering = false

    private var open: Bool { clipboard.expanded == entry.id }
    /// The trash shows while the pointer's over the tile, and always on an
    /// opened one, so a resting list stays quiet.
    private var showsTrash: Bool { hovering || open || clipboard.hoveredForSnapshot == entry.id }

    var body: some View {
        let target = clipboard.openTarget(entry)
        VStack(alignment: .leading, spacing: 3) {
            if let media = entry.media {
                MediaHeader(media: media, open: open)
                    .padding(.trailing, 20)
                    .padding(.bottom, 2)
                mediaMeta(media)
            } else if let triage = entry.triage {
                // A list to sort reads as its title.
                Text(triage.title ?? "A list to sort")
                    .foregroundStyle(Palette.text)
                    .font(Typeface.body(.semibold))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.trailing, 20)
            } else if let map = entry.agents {
                // A map reads as what it holds.
                Text(map.summary)
                    .foregroundStyle(Palette.text)
                    .font(Typeface.body(.semibold))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.trailing, 20)
            } else {
                // A link shows as Clean Link leaves it, so toggling the chip shows what it took out.
                // With Q&A on, a lead heading the card shows isn't said twice.
                Text(target.flatMap { if case .link = $0 { clipboard.result(entry) } else { nil } }
                     ?? (entry.qa ? entry.questions?.withoutLeadHeading(entry.original) : nil) ?? entry.original)
                    .font(entry.isRich ? Typeface.body() : Typeface.code())
                    .foregroundStyle(Palette.text)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Clear of the trash.
                    .padding(.trailing, 20)
            }
            if entry.media == nil { HStack(spacing: 0) {
                Text(age)
                    .foregroundStyle(Palette.faint)
                // Questions waiting to be opened; still, as the #p0 dot.
                let dotted = entry.unopened && !Preferences.shared.quietMode
                if dotted {
                    // It stands in for the " · " before the hint.
                    Circle().fill(Palette.terracotta)
                        .frame(width: 5, height: 5)
                        .padding(.horizontal, 5)
                        .accessibilityLabel("Not opened yet")
                }
                if case .link(let url)? = target, let host = url.host() ?? (url.scheme == "mailto" ? "email" : nil) {
                    Text(" · " + host).foregroundStyle(Palette.faint)
                }
                // A copy that offers Q&A is a question list, whatever else it holds.
                if let hint = entry.triage != nil ? "Triage" : entry.agents != nil ? "Agents" : entry.questions != nil ? "Questions" : entry.analysis.hint {
                    if !dotted { Text(" · ").foregroundStyle(Palette.faint) }
                    Text(hint).foregroundStyle(Palette.sage)
                }
                if let sender = entry.agents?.marker.sender ?? entry.triage?.marker.sender {
                    Text(" · from \(sender)").foregroundStyle(Palette.faint).lineLimit(1)
                }
                if let triage = entry.triage {
                    let left = triage.items.indices.count { entry.decided[$0] == nil }
                    Text(" · " + (left == 0 ? "All sorted" : "\(left) to sort")).foregroundStyle(Palette.dim).lineLimit(1)
                }
                // Its annotation named a scope that isn't there, so it's only in All copies.
                if let unfiled = entry.unfiled {
                    Text(" · ").foregroundStyle(Palette.faint)
                    Text("in \(unfiled)?").foregroundStyle(Palette.dim)
                }
                if let madeBy = entry.madeBy {
                    Text(" · from \(madeBy)").foregroundStyle(Palette.faint).lineLimit(1)
                }
            }
            .font(Typeface.meta()) }
            if open {
                if clipboard.savingToPost == entry.id {
                    if entry.media?.image != nil { imageChips.padding(.top, 10) }
                    SaveToPostForm(entry: entry, clipboard: clipboard, tasks: tasks, scope: scope)
                        .padding(.top, 10)
                } else if clipboard.capturing == entry.id {
                    CaptureForm(entry: entry, clipboard: clipboard)
                        .padding(.top, 10)
                } else if clipboard.saving == entry.id {
                    SaveForm(entry: entry, clipboard: clipboard, tasks: tasks, scope: scope)
                        .padding(.top, 10)
                } else {
                    // One block, so it fades in as one when it opens.
                    VStack(alignment: .leading, spacing: 3) { details }
                        .transition(Motion.reveal)
                }
                if let refusal = clipboard.refusal, refusal.id == entry.id {
                    Text(refusal.text.message)
                        .font(Typeface.prose())
                        .foregroundStyle(Palette.terracotta)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(open ? Palette.text.opacity(0.04) : .clear, in: .rect(cornerRadius: 8))
        .overlay(alignment: .topTrailing) {
            if showsTrash {
                RemoveButton { withAnimation(Motion.open) { clipboard.remove(entry) } }
                    .padding(.top, 4)
                    .padding(.trailing, 4)
            }
        }
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .onTapGesture { withAnimation(Motion.open) { clipboard.toggleRow(entry) } }
        .contextMenu {
            // Copy, then Remove, as the tile's own controls go; ⌘C beside
            // whichever it does in the mode in view.
            if entry.triage != nil {
                Button("Copy") { clipboard.copy(entry) }
                Button("Copy Summary") { clipboard.copySummary(entry) }
                    .keyboardShortcut("c")
                    .disabled(entry.decided.isEmpty && !entry.notes.values.contains { !$0.isEmpty })
            } else if entry.qa, entry.questions != nil {
                Button("Copy") { clipboard.copy(entry) }
                Button("Copy Answers") { clipboard.copyAnswers(entry) }
                    .keyboardShortcut("c")
                    .disabled(!entry.answers.values.contains { !$0.isEmpty })
            } else {
                Button("Copy") { clipboard.copy(entry) }
                    .keyboardShortcut("c")
                // A file or image that's there to copy (question 13).
                if ClipboardController.offersCopyForClaude, let media = entry.media,
                   media.image != nil || (media.files.map { !$0.gone } ?? false) {
                    Button("Copy for Claude") { clipboard.copyForClaude(entry) }
                }
                // A Finder file's place: only here since question 19.
                if let files = entry.media?.files {
                    Divider()
                    if !files.gone { Button("Reveal in Finder") { clipboard.revealFiles(entry) } }
                    Button("Copy Path") { clipboard.copyPath(entry) }
                }
            }
            Divider()
            Button("Remove") { withAnimation(Motion.open) { clipboard.remove(entry) } }
        }
    }

    private var age: String {
        let seconds = Date().timeIntervalSince(entry.date)
        if seconds < 60 { return "just now" }
        if seconds < 3600 { return "\(Int(seconds / 60)) min ago" }
        return dates.string(for: entry.date)
    }

    /// An image's or file's line: its age, what it is in Sage, its size
    /// (as the options make it, once opened), where it came from, the post
    /// Save to Post put it in, and a file that's gone.
    private func mediaMeta(_ media: ClipMedia) -> some View {
        let image = media.image
        let made = open ? image.flatMap { $0.made[$0.options] } : nil
        var parts: [Text] = [Text(age).foregroundColor(Palette.faint)]
        switch media {
        case .image(let image): parts.append(Text(image.kind).foregroundColor(Palette.sage))
        case .files: parts.append(Text("File from Finder").foregroundColor(Palette.sage))
        case .tooLarge: parts.append(Text("Image").foregroundColor(Palette.sage))
        }
        if let image {
            parts.append(Text(ClipImage.dimensions(made?.pixels ?? image.pixels)).foregroundColor(Palette.faint))
            parts.append(Text(ClipImage.size(made?.bytes ?? image.bytes)).foregroundColor(Palette.faint))
        }
        if let source = image?.source, case .image = media { parts.append(Text("from \(source)").foregroundColor(Palette.faint)) }
        if let post = entry.savedTo { parts.append(Text("✓ in \(post)").foregroundColor(Palette.moss)) }
        if case .files(let files) = media, files.gone { parts.append(Text("Moved or deleted").foregroundColor(Palette.amber)) }
        if let unfiled = entry.unfiled { parts.append(Text("in \(unfiled)?").foregroundColor(Palette.dim)) }
        return parts.dropFirst().reduce(parts[0]) { Text("\($0)\(Text(" · ").foregroundColor(Palette.faint))\($1)") }
            .font(Typeface.meta())
            .lineLimit(2)
    }

    /// Half Size (a Retina image at 1×) and JPEG, like a text copy's chips.
    @ViewBuilder private var imageChips: some View {
        if let image = entry.media?.image {
            ChipFlow(spacing: 6) {
                if image.canHalve {
                    Chip(title: "Half Size", on: image.half) { clipboard.toggleHalf(entry) }
                        .help("Halve it, as a Retina screenshot shows on screen")
                }
                Chip(title: "JPEG", on: image.jpeg) { clipboard.toggleJPEG(entry) }
                    .help("Smaller, for photos")
            }
        }
    }

    /// An image: its options, then Save to Post… · Open · Copy for Claude ·
    /// Copy. Finder files: Save to Post… on an image file, Copy for Claude ·
    /// Copy, with Reveal in Finder and Copy Path on the right-click
    /// (question 19); a file that's gone has only the right-click's Copy Path.
    @ViewBuilder private var mediaDetails: some View {
        let copy = Choice(title: clipboard.copied == entry.id ? "Copied" : "Copy", action: { clipboard.copy(entry) }, help: "Copy (⌘C)")
        // Before Copy, the direct build only (question 17).
        let claude = ClipboardController.offersCopyForClaude
            ? [Choice(title: clipboard.claudeCopied == entry.id ? "Copied" : "Copy for Claude",
                      help: "Copy it to /tmp/space-command and copy its path, for a Claude Code session") { clipboard.copyForClaude(entry) }] : []
        let save = clipboard.offersSaveToPost(entry, scope: scope)
            ? [Choice(title: "Save to Post…", help: "Save it into a draft and copy its Markdown") { clipboard.startSaveToPost(entry) }] : []
        switch entry.media {
        case .image?:
            imageChips.padding(.top, 10)
            ChoiceRow(choices: save + [Choice(title: "Open", help: "Open it in Preview") { clipboard.openImage(entry) }] + claude + [copy])
                .padding(.top, 10)
        case .files(let files)?:
            // Reveal in Finder and Copy Path are on the right-click (question 19).
            if !files.gone {
                if files.image != nil { imageChips.padding(.top, 10) }
                ChoiceRow(choices: save + claude + [copy])
                    .padding(.top, 10)
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder private var details: some View {
        if entry.media != nil {
            mediaDetails
        } else if let triage = entry.triage {
            TriageCard(list: triage, entry: entry, clipboard: clipboard)
                .padding(.top, 10)
            let written = entry.decided.values.count { $0 != .drop }
            HStack(spacing: 6) {
                Text(clipboard.planFile(for: entry) == nil ? "Not filed under a project yet, for Plan and Later:"
                     : written > 0 ? "\(written) written to PLAN.md" : "Each choice writes as you pick it. ⌘Z takes it back.")
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.faint)
                    .fixedSize(horizontal: false, vertical: true)
                // Filed by hand: it can move while nothing's written (question 39).
                if entry.filedByHand || clipboard.planFile(for: entry) == nil, written == 0 {
                    Menu {
                        ForEach(clipboard.fileUnderChoices, id: \.project) { choice in
                            Button(choice.name) {
                                clipboard.fileUnder(choice.project, entry)
                            }
                        }
                    } label: {
                        Text(entry.project == nil ? "File Under…" : "Move…")
                            .font(Typeface.meta())
                            .foregroundStyle(Palette.sage)
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .fixedSize()
                    .help("The project whose PLAN.md Plan and Later write to")
                }
            }
            .padding(.top, 10)
            let summarised = !entry.decided.isEmpty || entry.notes.values.contains { !$0.isEmpty }
            ChoiceRow(choices: [Choice(title: clipboard.copied == entry.id ? "Copied" : "Copy", help: "Copy (⌘C)") { clipboard.copy(entry) },
                                Choice(title: clipboard.answersCopied == entry.id ? "Copied" : "Copy Summary",
                                       action: { clipboard.copySummary(entry) }, enabled: summarised, help: "Copy Summary (⌘C)")])
                .padding(.top, 6)
        } else if let map = entry.agents {
            // The chips step aside, as for Q&A: the map is for reading.
            AgentMapList(map: map)
                .padding(.top, 10)
            ChoiceRow(choices: [Choice(title: "Save as Reference", action: { clipboard.startSave(entry) },
                                       help: "Keep this map in the reference file; a newer one replaces it"),
                                Choice(title: clipboard.copied == entry.id ? "Copied" : "Copy", action: { clipboard.copy(entry) }, help: "Copy (⌘C)")])
                .padding(.top, 10)
        } else if entry.qa, let questions = entry.questions {
            // Q&A is a view, not a transform: the other chips step aside while it's on.
            qaChip
                .padding(.top, 10)
            QACard(questions: questions, entry: entry, clipboard: clipboard)
                .padding(.top, 10)
            let answered = entry.answers.values.contains { !$0.isEmpty }
            let session = entry.questions?.isMarked == true
                ? [Choice(title: clipboard.sendTitle(entry), action: { clipboard.sendAnswers(entry) },
                          enabled: answered && clipboard.canSendAnswers(entry),
                          help: "The session that asked reads these before your next prompt to it. Needs Space Command for Claude Code.")]
                : []
            // ⌘C does Copy Answers while Q&A is on.
            ChoiceRow(choices: [Choice(title: clipboard.copied == entry.id ? "Copied" : "Copy", help: "Copy (⌘C)") { clipboard.copy(entry) }] + session + [
                                Choice(title: clipboard.answersCopied == entry.id ? "Copied" : "Copy Answers",
                                       action: { clipboard.copyAnswers(entry) }, enabled: answered, help: "Copy Answers (⌘C)")])
                .padding(.top, 10)
        } else {
            transforms
        }
    }

    private var qaChip: some View {
        Chip(title: "Q&A", on: entry.qa) {
            clipboard.toggleQA(entry)
        }
    }

    @ViewBuilder private var transforms: some View {
        // Chips turned off in Settings › Clipboard are left out.
        let offered = entry.analysis.offered.filter { !Preferences.shared.hiddenTransforms.contains($0) }
        if !offered.isEmpty || entry.questions != nil {
            // Markdown, Plain and Slack, offered together, are one Format chip
            // where the first sat, every chip staying in view (Scheme B).
            let formats = offered.filter(ClipTransform.formats.contains)
            ChipFlow(spacing: 6) {
                if entry.questions != nil { qaChip }
                ForEach(offered.filter { !formats.dropFirst().contains($0) }, id: \.self) { transform in
                    if transform == formats.first, formats.count > 1 || transform == .markdown {
                        // Named for the format on, or the one a click turns on; a
                        // click while one is on opens the menu.
                        let current = formats.first(where: entry.on.contains)
                        Chip(title: (current ?? transform).title, on: current != nil,
                             menu: current == nil ? nil : { clipboard.formatMenu(entry, offered: formats) }) {
                            clipboard.toggle(transform, on: entry)
                        }
                    } else {
                        // Unindent names its mode, and a click while on steps to the next.
                        Chip(title: transform == .unindent && entry.on.contains(.unindent) ? entry.unindent.title : transform.title,
                             on: entry.on.contains(transform)) {
                            clipboard.toggle(transform, on: entry)
                        }
                    }
                }
            }
            .padding(.top, 10)
            let original = clipboard.showsOriginal.contains(entry.id)
            // Plain text in mono, original and result; a rich copy keeps the
            // body font while its rich form shows, and a Markdown or Plain
            // result made from it is text, so mono.
            let on = entry.on.subtracting(Preferences.shared.hiddenTransforms)
            let richShown = entry.isRich && (original || on.isDisjoint(with: [.markdown, .plain]))
            Preview(text: original ? entry.original : clipboard.result(entry), original: original,
                    mono: !richShown || (!original && on.contains(.verbatim))) {
                clipboard.showsOriginal.formSymmetricDifference([entry.id])
            }
            .padding(.top, 10)
        }
        // A link or a path: Open is the primary, Copy beside it.
        let target = clipboard.openTarget(entry)
        ChoiceRow(choices: [Choice(title: "Save as Reference", help: "Save this copy in a project's reference file") { clipboard.startSave(entry) },
                            Choice(title: "Add as Item", help: "Add this copy as a task or idea") { clipboard.startCapture(entry) },
                            Choice(title: clipboard.copied == entry.id ? "Copied" : "Copy", action: { clipboard.copy(entry) }, help: "Copy (⌘C)")]
                  + (target.map { target in [Choice(title: "Open") { clipboard.open(target, with: tasks.opener) }] } ?? []))
            .padding(.top, 10)
    }
}

/// An agent map, opened: each place a quiet heading with its path at the
/// right, then a row per session with the place's colour, its short name,
/// its role, its lane and who it hands work to (docs/design/clipboard.md,
/// Agent map copies; mocks/clipboard-agents.html, A).
private struct AgentMapList: View {
    let map: AgentMap

    /// Each place's dot, in turn; `elsewhere` stays Faint.
    static let colours = [Palette.sage, Palette.clay, Palette.oak, Palette.amber, Palette.moss, Palette.terracotta]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(map.places.enumerated()), id: \.offset) { index, place in
                let colour = place.path == nil ? Palette.faint : Self.colours[index % Self.colours.count]
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(place.name.uppercased())
                            .font(Typeface.ui(10.5, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(Palette.dim)
                            .lineLimit(1)
                            .layoutPriority(1)
                        Spacer(minLength: 0)
                        if let path = place.path {
                            Text(path)
                                .font(Typeface.mono(10))
                                .foregroundStyle(Palette.faint)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    ForEach(Array(place.sessions.enumerated()), id: \.offset) { _, session in
                        HStack(alignment: .top, spacing: 7) {
                            Circle().fill(colour)
                                .frame(width: 8, height: 8)
                                .padding(.top, 5)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("\(Text(place.shortName(session.name)).font(Typeface.ui(12.5, weight: .semibold)).foregroundStyle(Palette.text))\(Text(" · " + session.role).font(Typeface.prose()).foregroundStyle(Palette.dim))")
                                if let lane = session.lane {
                                    Text(lane)
                                        .font(Typeface.ui(11.5))
                                        .foregroundStyle(Palette.dim)
                                }
                                ForEach(Array(session.handoffs.enumerated()), id: \.offset) { _, handoff in
                                    Text("→ \(Text(place.shortName(handoff.to)).fontWeight(.semibold).foregroundStyle(Palette.dim)): \(handoff.what)")
                                        .font(Typeface.meta())
                                        .foregroundStyle(Palette.faint)
                                }
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 3)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // A click in the map reads it; it doesn't fold the tile.
        .contentShape(.rect)
        .onTapGesture {}
    }
}

/// The tile's trash: Remove at once, with no confirm, since ⌘Z brings the
/// copy back (docs/design/clipboard.md, Remove from the tile).
private struct RemoveButton: View {
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "trash")
                .font(.system(size: 12))
                .foregroundStyle(hovering ? Palette.text : Palette.dim)
                .frame(width: 24, height: 24)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Remove")
        .accessibilityLabel("Remove")
    }
}

/// A triage list, opened (docs/design/clipboard.md, Triage lists, decided;
/// mocks/triage.html, B): "N to sort" with its bar, then each item with its
/// reason, Plan · Later · Drop and a note's pencil. A sorted item folds to a
/// Faint line saying where it went, and a click opens it again.
private struct TriageCard: View {
    let list: TriageList
    let entry: ClipboardController.Entry
    let clipboard: ClipboardController
    @FocusState private var focused: Int?

    private var numberTemplate: String {
        String(repeating: "0", count: list.items.map { String($0.number).count }.max() ?? 1) + "."
    }

    private var editing: Int? {
        clipboard.editingNote.flatMap { $0.entry == entry.id ? $0.question : nil }
    }

    var body: some View {
        let left = list.items.indices.count { entry.decided[$0] == nil }
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(left == 0 ? "All sorted" : "\(left) to sort")
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.dim)
                    .monospacedDigit()
                Spacer(minLength: 0)
                ProgressBar(fraction: Double(list.items.count - left) / Double(max(list.items.count, 1)))
                    .frame(maxWidth: 90)
            }
            ForEach(list.items.indices, id: \.self) { index in
                row(index)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // A click in the card sorts; it doesn't fold the tile.
        .contentShape(.rect)
        .onTapGesture {}
        .onChange(of: focused) { was, now in
            if let was, now != was, editing == was { withAnimation(QACard.growing) { clipboard.editingNote = nil } }
        }
    }

    @ViewBuilder private func row(_ index: Int) -> some View {
        let item = list.items[index]
        if let choice = entry.decided[index], !entry.unfolded.contains(index) {
            TriageFoldedLine(number: item.number, text: item.text, record: record(choice)) {
                withAnimation(Motion.open) { clipboard.unfold(index, in: entry) }
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                ZStack(alignment: .trailing) {
                    Text(numberTemplate).hidden()
                    Text("\(item.number).")
                }
                .font(Typeface.body())
                .foregroundStyle(Palette.dim)
                .monospacedDigit()
                VStack(alignment: .leading, spacing: 6) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.text)
                            .font(Typeface.body())
                            .foregroundStyle(Palette.text)
                            .fixedSize(horizontal: false, vertical: true)
                        if let reason = item.reason {
                            Text(reason)
                                .font(Typeface.meta())
                                .foregroundStyle(Palette.faint)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    let open = editing == index
                    ChipFlow(spacing: 6, fieldLast: open) {
                        TriageChips(picked: entry.decided[index], recommended: item.recommended) { choice in
                            withAnimation(Motion.open) { clipboard.sort(index, as: choice, in: entry) }
                        }
                        if open {
                            field(index)
                                .onAppear { DispatchQueue.main.async { focused = index } }
                        } else {
                            NotePencil(note: entry.notes[index] ?? "") {
                                withAnimation(QACard.growing) { clipboard.editingNote = (entry.id, index) }
                            }
                        }
                    }
                }
            }
        }
    }

    private func record(_ choice: TriageChoice) -> TriageRecord {
        switch choice {
        case .plan: .planned(entry.phase.map(TriagePlan.record) ?? "Plan")
        case .later: .later
        case .drop: .dropped
        }
    }

    private func field(_ index: Int) -> some View {
        TextField("", text: Binding(
            get: { entry.notes[index] ?? "" },
            set: { clipboard.setTriageNote($0, for: index, in: entry) }))
            .textFieldStyle(.plain)
            .font(Typeface.body())
            .foregroundStyle(Palette.text)
            .background(alignment: .leading) {
                if (entry.notes[index] ?? "").isEmpty {
                    Text("Note").font(Typeface.body()).foregroundStyle(Palette.faint).allowsHitTesting(false)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(minHeight: 24)
            .background(Palette.overlay, in: .rect(cornerRadius: 5))
            .focused($focused, equals: index)
            .onSubmit { focused = nil }
            .accessibilityLabel("Note on \(list.items[index].number)")
    }
}

/// Q&A: the copy's numbered questions, each with its quick answers where
/// the wording makes them clear, and a one-line field for words
/// (docs/design/clipboard.md, Q&A, answering a session's questions).
private struct QACard: View {
    let questions: QuestionList
    let entry: ClipboardController.Entry
    let clipboard: ClipboardController
    /// The note field with the keyboard, by question index.
    @FocusState private var focused: Int?
    /// The pencil's button and the field it grows into share a frame.
    @Namespace private var noteSpace

    /// The pencil growing into its field, and back: the system spring, or a
    /// crossfade with less motion.
    static var growing: Animation {
        Preferences.shared.reducesMotion ? .easeOut(duration: 0.2) : .snappy(duration: 0.2)
    }

    /// Shares the frame between the pencil's button and its field, so one
    /// grows into the other; with less motion they crossfade in place.
    struct Grows: ViewModifier {
        let id: Int
        let `in`: Namespace.ID

        func body(content: Content) -> some View {
            if Preferences.shared.reducesMotion {
                content.transition(.opacity)
            } else {
                content.matchedGeometryEffect(id: "note\(id)", in: `in`)
            }
        }
    }

    /// As wide as the list's widest number: "00." for one up to 99.
    private var numberTemplate: String {
        let digits = questions.questions.map { String($0.number).count }.max() ?? 1
        return String(repeating: "0", count: digits) + "."
    }

    /// The question whose note is open beside its chips.
    private var editing: Int? {
        clipboard.editingNote.flatMap { $0.entry == entry.id ? $0.question : nil }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Not when the tile's first line already shows the marker.
            if let caption = questions.caption,
               entry.original.split(separator: "\n", omittingEmptySubsequences: false).first?
                   .trimmingCharacters(in: .whitespaces) != caption {
                Text(caption)
                    .font(Typeface.meta())
                    .foregroundStyle(Palette.faint)
            }
            ForEach(Array(questions.parts.enumerated()), id: \.offset) { _, part in
                switch part {
                case .heading(let text):
                    Text(text)
                        .font(Typeface.meta(.semibold))
                        .foregroundStyle(Palette.dim)
                        .fixedSize(horizontal: false, vertical: true)
                case .question(let index):
                    row(index)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // A click in the card answers; it doesn't fold the tile.
        .contentShape(.rect)
        .onTapGesture {}
        // An open note folds back to its pencil once its field lets go of the keyboard.
        .onChange(of: focused) { was, now in
            if let was, now != was, editing == was { withAnimation(Self.growing) { clipboard.editingNote = nil } }
        }

    }

    private func row(_ index: Int) -> some View {
        let question = questions.questions[index]
        let answer = entry.answers[index] ?? QuestionList.Answer()
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            // One width for every number, the widest's, trailing-aligned with
            // tabular figures, so "6." and "14." end together and the
            // questions share a left edge.
            ZStack(alignment: .trailing) {
                Text(numberTemplate).hidden()
                Text("\(question.number).")
            }
            .font(Typeface.body())
            .foregroundStyle(Palette.dim)
            .monospacedDigit()
            VStack(alignment: .leading, spacing: 6) {
                Text(question.text)
                    .font(Typeface.body())
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                // Chips, then a pencil for a note; open, the field takes the
                // rest of the line, or its own line when the chips leave it
                // less than about 80 pt. With no chips, the field is the answer.
                if question.choices.isEmpty {
                    field(index, question: question, answer: answer)
                } else {
                    // Wrapping, so a long row never widens the panel. The
                    // pencil's button ends the chips and grows in place into
                    // the note's one field, which takes the keyboard: the
                    // rest of the line when 80 pt or more is left, its own
                    // line otherwise (docs/design/clipboard.md, Q&A's pencil
                    // in a button that becomes the field).
                    let open = editing == index
                    ChipFlow(spacing: 6, fieldLast: open) {
                        chipButtons(index, question: question, answer: answer)
                        if open {
                            field(index, question: question, answer: answer)
                                .modifier(Grows(id: index, in: noteSpace))
                                .onAppear {
                                    // Once it's in the window, so focus has somewhere to go.
                                    DispatchQueue.main.async { focused = index }
                                }
                        } else {
                            NotePencil(note: answer.note) {
                                withAnimation(Self.growing) { clipboard.editingNote = (entry.id, index) }
                            }
                            .modifier(Grows(id: index, in: noteSpace))
                        }
                    }
                }
            }
        }
    }

    /// The quick answers, wrapping onto more lines rather than widening the
    /// card (and with it the panel).
    private func chips(_ index: Int, question: QuestionList.Question, answer: QuestionList.Answer) -> some View {
        ChipFlow(spacing: 6) { chipButtons(index, question: question, answer: answer) }
    }

    private func chipButtons(_ index: Int, question: QuestionList.Question, answer: QuestionList.Answer) -> some View {
        ForEach(question.choices, id: \.self) { choice in
            AnswerChip(title: choice, on: answer.choice == choice,
                       recommended: question.recommended == choice) {
                clipboard.choose(choice, for: index, in: entry)
            }
        }
    }

    /// Its own prompt, in Faint, so an empty field doesn't read as an answer.
    private func field(_ index: Int, question: QuestionList.Question, answer: QuestionList.Answer) -> some View {
        TextField("", text: Binding(
            get: { entry.answers[index]?.note ?? "" },
            set: { clipboard.setNote($0, for: index, in: entry) }))
            .textFieldStyle(.plain)
            .font(Typeface.body())
            .foregroundStyle(Palette.text)
            .background(alignment: .leading) {
                if answer.note.isEmpty {
                    Text(question.choices.isEmpty ? "Answer" : "Note")
                        .font(Typeface.body())
                        .foregroundStyle(Palette.faint)
                        .allowsHitTesting(false)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(minHeight: 24)
            .background(Palette.overlay, in: .rect(cornerRadius: 5))
            .focused($focused, equals: index)
            .onSubmit { focused = nil }
            .accessibilityLabel(question.choices.isEmpty ? "Answer to \(question.number)" : "Note on \(question.number)")
    }
}

/// A note on a quick answer, folded to a pencil in a button at the end of
/// the chips' line: Dim while empty; once it holds text, the same pencil in
/// the label colour on a faint fill, at the chips' weight, with the note as
/// its tooltip (docs/design/clipboard.md, Q&A's note as a
/// pencil).
private struct NotePencil: View {
    let note: String
    let open: () -> Void
    @State private var hovering = false

    private var written: Bool { !note.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        // Drawn as the answer chips are: their padding, height, border and corners.
        Button(action: open) {
            Image(systemName: "pencil")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(written || hovering ? Palette.text : Palette.dim)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .frame(minWidth: 36, minHeight: 24)
                .background(written ? Palette.text.opacity(0.08) : .clear, in: .rect(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Palette.overlay))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(written ? note : "Add a note")
        .accessibilityLabel(written ? "Note: \(note)" : "Add a note")
    }
}

/// A quick answer: Sage when picked. A recommended one keeps a Sage
/// outline, picked or not, so a default shows it was the recommendation.
private struct AnswerChip: View {
    let title: String
    let on: Bool
    let recommended: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Typeface.control())
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(on ? Palette.sage : hovering ? Palette.text : Palette.dim)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .frame(minWidth: 24, minHeight: 24)
                .background(on ? Palette.sage.opacity(0.14) : .clear, in: .rect(cornerRadius: 5))
                .overlay {
                    if recommended || !on {
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(recommended ? Palette.sage : Palette.overlay)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(recommended ? "\(title), recommended" : title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Chips in rows, wrapping whole chips to the next line when they don't fit.
/// With `fieldLast`, the last subview is a field that fills the rest of the
/// last line when at least `fieldMinimum` is left there, and a line of its
/// own otherwise.
private struct ChipFlow: Layout {
    var spacing: CGFloat
    var fieldLast = false
    var fieldMinimum: CGFloat = 80

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let placed = places(subviews, width: width)
        let height = placed.map { $0.frame.maxY }.max() ?? 0
        // Never wider than offered, even for one chip that's wider still.
        let widest = placed.map { $0.frame.maxX }.max() ?? 0
        return CGSize(width: proposal.width.map { min($0, widest) } ?? widest, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, place) in places(subviews, width: bounds.width).enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + place.frame.minX, y: bounds.minY + place.frame.minY),
                                  proposal: ProposedViewSize(place.frame.size))
        }
    }

    /// Each subview's frame, from the top left.
    private func places(_ subviews: Subviews, width: CGFloat) -> [(frame: CGRect, line: Int)] {
        var frames: [(frame: CGRect, line: Int)] = []
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, line = 0
        func newLine() {
            y += lineHeight + spacing
            x = 0
            lineHeight = 0
            line += 1
        }
        for (index, subview) in subviews.enumerated() {
            var size = subview.sizeThatFits(.unspecified)
            if fieldLast, index == subviews.count - 1, width.isFinite {
                // The field: the rest of the line, or a line of its own.
                if x > 0, width - x < fieldMinimum { newLine() }
                size.width = width - x
            } else {
                // One wider than the line is offered the line, and truncates.
                size.width = min(size.width, width)
                if x > 0, x + size.width > width { newLine() }
            }
            frames.append((CGRect(x: x, y: y, width: size.width, height: size.height), line))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        // Lines share a height: a shorter subview sits at its line's top.
        return frames
    }
}

/// A transform chip: Sage when on. One with a `menu` opens it on a click,
/// with the drawn ▾ after its name.
private struct Chip: View {
    let title: String
    let on: Bool
    var menu: (() -> NSMenu)?
    let action: () -> Void
    @State private var hovering = false
    @State private var anchor = MenuAnchor()

    var body: some View {
        if let menu {
            label
                .overlay(ClickTarget(opensMenu: true, onHover: { hovering = $0 }, anchor: anchor) { menu().popUp(below: $0) })
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { if let view = anchor.view { menu().popUp(below: view) } }
        } else {
            Button(action: action) { label }
                .buttonStyle(.plain)
                .onHover { hovering = $0 }
                .accessibilityAddTraits(on ? .isSelected : [])
        }
    }

    private var label: some View {
        let colour = on ? Palette.sage : hovering ? Palette.text : Palette.faint
        return HStack(spacing: 3) {
            Text(title)
                .font(Typeface.control())
                .lineLimit(1)
                .fixedSize()
            if menu != nil {
                Chevron()
                    .stroke(colour, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    .frame(width: 12, height: 12)
            }
        }
        .foregroundStyle(colour)
        .padding(.leading, 8)
        .padding(.trailing, menu == nil ? 8 : 5)
        .padding(.vertical, 4)
        .background(on ? Palette.sage.opacity(0.14) : .clear, in: .rect(cornerRadius: 5))
        .overlay { if !on { RoundedRectangle(cornerRadius: 5).strokeBorder(Palette.overlay) } }
        .contentShape(.rect)
    }
}

/// The result, with a Sage edge; the original, in Dim, with a Faint one.
/// All of it shows: past about half the panel's height it scrolls in its
/// own box, so a long list copied from a session can be read in full.
private struct Preview: View {
    let text: String
    let original: Bool
    let mono: Bool
    let toggle: () -> Void
    @Environment(\.panelHeight) private var panelHeight
    @Environment(\.colorScheme) private var colorScheme
    @State private var height: CGFloat = 0

    var body: some View {
        // The original reads Dim with a Faint edge; the result, Text with Sage.
        ScrollView {
            PreviewText(text: text, font: mono ? Typeface.nsCode() : Typeface.nsBody(),
                        colour: NSColor(original ? Palette.dim : Palette.text), link: NSColor(Palette.sage),
                        help: original ? "Show the result" : "Show the original", scheme: colorScheme, click: toggle)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollIndicators(.automatic)
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(height, panelHeight / 2))
        .background(Palette.overlay, in: .rect(cornerRadius: 7))
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 7, bottomLeadingRadius: 7)
                .fill(original ? Palette.faint : Palette.sage)
                .frame(width: 2)
                .allowsHitTesting(false)
        }
    }
}

/// The preview's text, in AppKit, so a link can underline on hover, which
/// SwiftUI's Text can't do (docs/design/clipboard.md, Copied URLs). Links are
/// Sage, with no underline at rest. A click on one opens it; a click anywhere
/// else, its margins included, is `click`. Nothing in it can be selected and
/// it never takes the keyboard, so ⌘C and the list's keys still reach the panel.
private struct PreviewText: NSViewRepresentable {
    let text: String
    let font: NSFont
    let colour: NSColor
    let link: NSColor
    let help: String
    /// Only so a change of appearance redraws its resolved colours.
    let scheme: ColorScheme
    let click: () -> Void

    private static let margins = NSSize(width: 12, height: 10)
    private static let linkKey = NSAttributedString.Key("spaceCommand.previewLink")
    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    final class LinkText: NSTextView {
        var click: () -> Void = {}
        private var hovered: NSRange?

        override var acceptsFirstResponder: Bool { false }
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func menu(for event: NSEvent) -> NSMenu? { nil }
        // Only ever the arrow or, set below, the pointing hand.
        override func resetCursorRects() {}
        override func cursorUpdate(with event: NSEvent) { hover(at: event) }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .cursorUpdate, .activeAlways, .inVisibleRect],
                                           owner: self))
        }

        override func mouseMoved(with event: NSEvent) { hover(at: event) }
        override func mouseEntered(with event: NSEvent) { hover(at: event) }
        override func mouseExited(with event: NSEvent) { underline(nil) }

        // Taken from the text view's own handling: nothing here selects.
        override func mouseDown(with event: NSEvent) {}
        override func mouseDragged(with event: NSEvent) {}

        override func mouseUp(with event: NSEvent) {
            let place = convert(event.locationInWindow, from: nil)
            guard bounds.contains(place) else { return }
            if let (url, _) = link(at: place) {
                NSWorkspace.shared.open(url)
            } else {
                click()
            }
        }

        private func hover(at event: NSEvent) {
            let found = link(at: convert(event.locationInWindow, from: nil))
            underline(found?.1)
            (found == nil ? NSCursor.arrow : NSCursor.pointingHand).set()
        }

        /// The link under `place`: a character's own box, not just the
        /// nearest character, so the blank end of a line isn't a link.
        private func link(at place: NSPoint) -> (URL, NSRange)? {
            guard let layoutManager, let textContainer, let textStorage, textStorage.length > 0 else { return nil }
            let inContainer = NSPoint(x: place.x - textContainerOrigin.x, y: place.y - textContainerOrigin.y)
            var fraction: CGFloat = 0
            let index = layoutManager.characterIndex(for: inContainer, in: textContainer, fractionOfDistanceBetweenInsertionPoints: &fraction)
            guard index < textStorage.length else { return nil }
            let glyphs = layoutManager.glyphRange(forCharacterRange: NSRange(location: index, length: 1), actualCharacterRange: nil)
            guard layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer).contains(inContainer) else { return nil }
            var range = NSRange()
            guard let url = textStorage.attribute(PreviewText.linkKey, at: index, effectiveRange: &range) as? URL else { return nil }
            return (url, range)
        }

        /// A temporary attribute, so the text itself never changes.
        func underline(_ range: NSRange?) {
            guard range != hovered, let layoutManager else { return }
            if let hovered, let length = textStorage?.length, NSMaxRange(hovered) <= length {
                layoutManager.removeTemporaryAttribute(.underlineStyle, forCharacterRange: hovered)
            }
            hovered = range
            if let range {
                layoutManager.addTemporaryAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, forCharacterRange: range)
            }
        }

        func forgetHover() { hovered = nil }
    }

    func makeNSView(context: Context) -> LinkText {
        // TextKit 1: a layout manager from the start, for the hit tests and
        // temporary attributes above.
        let storage = NSTextStorage()
        let layout = NSLayoutManager()
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        let view = LinkText(frame: .zero, textContainer: container)
        view.isEditable = false
        view.isSelectable = false
        view.drawsBackground = false
        view.isVerticallyResizable = false
        view.isHorizontallyResizable = false
        view.textContainerInset = Self.margins
        return view
    }

    func updateNSView(_ view: LinkText, context: Context) {
        view.click = click
        view.toolTip = help
        let new = attributed
        if view.textStorage?.isEqual(to: new) != true {
            view.forgetHover()
            view.textStorage?.setAttributedString(new)
            view.invalidateIntrinsicContentSize()
        }
        #if DEBUG
        // `--hover-link`: draws the first link hovered, for `--snapshot`.
        if CommandLine.arguments.contains("--hover-link"), let storage = view.textStorage {
            storage.enumerateAttribute(Self.linkKey, in: NSRange(location: 0, length: storage.length)) { value, range, stop in
                guard value != nil else { return }
                view.underline(range)
                stop.pointee = true
            }
        }
        #endif
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView view: LinkText, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, let layout = view.layoutManager, let container = view.textContainer else { return nil }
        container.size = NSSize(width: max(width - Self.margins.width * 2, 1), height: .greatestFiniteMagnitude)
        layout.ensureLayout(for: container)
        return CGSize(width: width, height: ceil(layout.usedRect(for: container).height) + Self.margins.height * 2)
    }

    private var attributed: NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4
        let out = NSMutableAttributedString(string: text, attributes: [.font: font, .foregroundColor: colour, .paragraphStyle: paragraph])
        Self.detector?.enumerateMatches(in: text, range: NSRange(location: 0, length: out.length)) { match, _, _ in
            guard let match, let url = match.url, ["http", "https", "mailto"].contains(url.scheme?.lowercased() ?? "") else { return }
            out.addAttributes([Self.linkKey: url, .foregroundColor: link], range: match.range)
        }
        return out
    }
}

/// Add as Item, in the edit card: "New task in space-command › TODO.md ▾",
/// the line, where it goes, then Task | Idea on the foot's left, Cancel and
/// Add Task (docs/design/tasks.md, Inline edits share one card).
private struct CaptureForm: View {
    let entry: ClipboardController.Entry
    let clipboard: ClipboardController
    @State private var text = ""
    @State private var idea = false
    @State private var file: RootPath?
    @State private var anchor = MenuAnchor()

    var body: some View {
        let files = clipboard.targetFiles(project: entry.project)
        let target = file ?? files.first
        let name = target.map { ($0.path as NSString).lastPathComponent } ?? ""
        EditCard(action: idea ? "New idea in" : "New task in",
                 destination: target.map(destination) ?? Text("No task files yet"),
                 choose: files.count > 1 ? { menu(files, current: target).popUp(below: $0) } : nil,
                 chooseHelp: "Choose the file to add it to", anchor: anchor,
                 note: target == nil ? nil : Text("Goes at the top of \(name) as \(idea ? "an idea" : "a task"). The copy stays."),
                 verb: idea ? "Add Idea" : "Add Task", canSubmit: target != nil && NewTask.line(text) != nil,
                 cancel: { clipboard.capturing = nil }, submit: add,
                 field: AnyView(CardField(text: $text, placeholder: "Item text", label: idea ? "New idea" : "New task",
                                          onSubmit: { _ in add() }, onCancel: { clipboard.capturing = nil })),
                 choice: AnyView(Picker("Kind", selection: $idea) {
                     Text("Task").tag(false)
                     Text("Idea").tag(true)
                 }
                 .pickerStyle(.segmented)
                 .labelsHidden()
                 .fixedSize()))
            .padding(-EditCard.Metrics.margin.leading)
            .onAppear {
                // One line, without Markdown's marks; runs of spaces, from
                // blank lines that held some, become one.
                text = ClipTransform.plain.apply(to: clipboard.result(entry)).replacing(/\s+/, with: " ")
                    .trimmingCharacters(in: .whitespaces)
            }
    }

    /// "space-command › TODO.md": the folder, then the file in mono.
    private func destination(_ file: RootPath) -> Text {
        let label = clipboard.label(file)
        let path = file.path
        let folder = label.count > path.count ? String(label.dropLast(path.count + 1)) : ""
        return Text("\(folder.isEmpty ? "" : folder + " › ")\(Text(path).font(Typeface.code(byMeta: true)))")
    }

    private func menu(_ files: [RootPath], current: RootPath?) -> NSMenu {
        let menu = NSMenu()
        for candidate in files {
            let item = ClosureMenuItem(title: clipboard.label(candidate)) { file = candidate }
            item.attributedTitle = NSAttributedString(string: clipboard.label(candidate),
                                                      attributes: [.font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)])
            item.state = candidate == current ? .on : .off
            menu.addItem(item)
        }
        return menu
    }

    private func add() {
        guard let target = file ?? clipboard.targetFiles(project: entry.project).first else { return }
        clipboard.add(text, idea: idea, to: target, from: entry)
    }
}

/// Save as Reference, in the edit card: "Save in space-command ›
/// REFERENCE.md", a title (the copy's first line, to edit, or "Agent map"),
/// what it adds, then Cancel and Save. A project scope saves to the
/// project's reference file; All copies to a granted folder's, which the
/// destination picks when there are several. Asks on the card's foot
/// before making the file, as Add Task asks before making TODO.md.
private struct SaveForm: View {
    let entry: ClipboardController.Entry
    let clipboard: ClipboardController
    let tasks: TasksController
    let scope: RootPath?
    @State private var title = ""
    @State private var chosen: RootID?

    private var roots: [Library.Root] { clipboard.library.roots }

    /// Where it goes: the project in view, or All copies' folder, the one
    /// picked here first.
    private var place: RootPath? {
        scope ?? chosen.map { RootPath(root: $0, path: "") } ?? clipboard.allCopiesPlace
    }

    /// The place's name, for the create prompt.
    private var name: String {
        guard let place else { return "" }
        if scope != nil {
            return tasks.projectScopeNames.first { name in
                if case .project(let ref)? = tasks.scope(named: name) { ref == place } else { false }
            } ?? "This project"
        }
        return roots.first { $0.id == place.root }.map { WelcomeView.abbreviated($0.info.url) } ?? "This folder"
    }

    var body: some View {
        let file = place.map(clipboard.referenceFile)
        let fileName = file.map { ($0.path as NSString).lastPathComponent } ?? Preferences.shared.referencesName
        let missing = file.map { !clipboard.exists($0) } ?? false
        let heading = title.trimmingCharacters(in: .whitespaces)
        EditCard(action: "Save in", destination: destination(file),
                 choose: scope == nil && roots.count > 1 ? { folderMenu().popUp(below: $0) } : nil,
                 chooseHelp: "Choose the folder; All copies remembers it",
                 note: missing ? Text("\(name) has no \(fileName). Create it, with this item?")
                     : Text("Adds it as \(Text("## " + (heading.isEmpty ? "…" : heading)).font(Typeface.code(byMeta: true))) at the end of \(fileName), listed under Saved. The copy stays."),
                 verb: missing ? "Create \(fileName)" : "Save", canSubmit: place != nil && !heading.isEmpty,
                 cancel: { clipboard.saving = nil }, submit: save,
                 field: AnyView(CardField(text: $title, placeholder: "Title", label: "Reference title",
                                          onSubmit: { _ in save() }, onCancel: { clipboard.saving = nil })))
            .padding(-EditCard.Metrics.margin.leading)
            .onAppear {
                title = entry.agents != nil ? "Agent map" : ReferenceFile.defaultTitle(for: clipboard.result(entry))
            }
    }

    /// "space-command › REFERENCE.md", the file in mono; in All copies, the
    /// folder's path, or "Choose a folder" until there's one.
    private func destination(_ file: RootPath?) -> Text {
        guard let file else { return Text("Choose a folder").foregroundColor(Palette.sage) }
        let name = (file.path as NSString).lastPathComponent
        let folder = scope != nil ? self.name
            : roots.first { $0.id == file.root }.map { WelcomeView.abbreviated($0.info.url) } ?? ""
        let within = (file.path as NSString).deletingLastPathComponent
        return Text("\(folder)\(within.isEmpty || scope != nil ? "" : "/" + within) › \(Text(name).font(Typeface.code(byMeta: true)))")
    }

    private func folderMenu() -> NSMenu {
        let menu = NSMenu()
        for root in roots {
            let item = ClosureMenuItem(title: WelcomeView.abbreviated(root.info.url)) { chosen = root.id }
            item.state = place?.root == root.id ? .on : .off
            menu.addItem(item)
        }
        return menu
    }

    private func save() {
        guard let place else { return }
        clipboard.save(title: title, from: entry, to: place, allCopies: scope == nil)
    }
}

/// A project's saved references, the Clipboard tab's Saved choice: each
/// item's title over its first line. A click copies it; the → opens the file.
private struct SavedCard: View {
    let project: RootPath
    /// What the choice and search leave.
    let items: [ReferenceFile.Item]
    /// All copies' card: the granted folder's file, its copies filed under nothing.
    var allCopies = false
    let clipboard: ClipboardController
    let tasks: TasksController

    var body: some View {
        let file = clipboard.referenceFile(for: project)
        VStack(alignment: .leading, spacing: 0) {
            ItemSection(title: "Saved", source: file.path, onOpenSource: { tasks.open(file) }) {
                ForEach(items, id: \.line) { item in
                    SavedRow(item: item, copied: clipboard.isCopied(item, in: project)) {
                        clipboard.copy(item, from: project, allCopies: allCopies)
                    }
                }
            }
            .padding(EdgeInsets(top: 8, leading: 12, bottom: 10, trailing: 12))
        }
        .background(Palette.surface, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.edge))
    }

    /// Search on Saved: every word in the item's title or text.
    static func matches(_ item: ReferenceFile.Item, _ query: String) -> Bool {
        let text = (item.title + "\n" + item.text).lowercased()
        return query.lowercased().split(whereSeparator: \.isWhitespace).allSatisfy { text.contains($0) }
    }
}

private struct SavedRow: View {
    let item: ReferenceFile.Item
    let copied: Bool
    let copy: () -> Void
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.title)
                .font(Typeface.body())
                .foregroundStyle(Palette.text)
            // A map reads as what it holds, as its tile does.
            Text(copied ? "Copied" : AgentMap.parse(item.text)?.summary ?? item.text.split(whereSeparator: \.isNewline).first { !$0.allSatisfy(\.isWhitespace) }.map(String.init) ?? "")
                .font(Typeface.meta())
                .foregroundStyle(copied ? Palette.moss : Palette.faint)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 5)
        .padding(.horizontal, 4)
        .background(hovering ? Palette.overlay : .clear, in: .rect(cornerRadius: 7))
        .contentShape(.rect)
        .onHover { hovering = $0 }
        .onTapGesture(perform: copy)
        .help("Copy")
        .accessibilityAddTraits(.isButton)
    }
}
