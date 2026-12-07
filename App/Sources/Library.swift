import AppKit
import SpaceCommandCore
import SpaceCommandIndex

/// The app's side of the index: it opens the store, starts the index at
/// launch and stops it at quit, and keeps what Settings shows about each
/// granted folder current as scans finish.
@MainActor @Observable
final class Library {
    struct Root: Identifiable, Equatable {
        var info: RootInfo
        var projects: Int
        /// The folder itself is an Obsidian vault.
        var isVault: Bool
        var id: RootID { info.id }
    }

    /// A watched folder's name (question 165): when the folder is itself a
    /// project, that project's name, so the two are one; otherwise the
    /// user's name for it, or its last path component.
    func name(of root: Root) -> String {
        if let project = snapshot?.project(RootPath(root: root.id, path: "")) { return project.project.name }
        return Preferences.shared.folderNames[root.id] ?? root.info.url.lastPathComponent
    }

    private(set) var roots: [Root] = []
    /// How many folders are granted, read from the store at launch before
    /// anything else, so the panel never says "Add a folder" while it
    /// reads them (T197).
    private(set) var granted = 0
    /// From launch until the index's first read since: the panel shows
    /// last launch's lists dimmed (or, with no index yet, the wait), and
    /// nothing is written.
    private(set) var catchingUp = false
    /// When `start` ran, for the wait's half-second and three-second steps.
    @ObservationIgnored private(set) var launchedAt = Date.now
    /// Nothing to show yet, with folders granted: the panel's wait.
    var waiting: Bool { catchingUp && snapshot == nil }
    /// No folder granted, and none being read or added: "Add a folder".
    var nothingGranted: Bool { roots.isEmpty && adding.isEmpty && !catchingUp }
    /// The folder the launch read is opening, with its place in the count.
    var opening: ScanProgress.Opening? { index?.progress.currentOpening }
    /// What the panel shows, refreshed after each scan and each write: the
    /// index's whole snapshot, or in the demo, its one followed project with
    /// every folder's loose items (`IndexSnapshot.demo(following:)`).
    private(set) var snapshot: IndexSnapshot?
    /// Everything the index knows, for Settings, which the demo never limits.
    private(set) var full: IndexSnapshot?
    /// The demo's followed project and the rest, by name, for the board's
    /// "more projects" line; nil with a key that follows every project.
    private(set) var demo: Demo?

    struct Demo: Equatable {
        var followed: RootPath?
        var others: [ProjectInfo]
        /// The chosen project's name, when it isn't here and the demo
        /// follows `followed` for now (the card turns Amber).
        var fellBackFrom: String?
    }

    /// A project the demo doesn't follow, reached by a Reveal link: Tasks
    /// leads with its name, health and Follow Instead until that, Not Now,
    /// or another scope. `retry` follows the link again once it's followed.
    struct Unfollowed {
        var project: ProjectInfo
        var health: ProjectHealth?
        /// The Tasks scope it opened on, All tasks.
        var scope = PanelState.allTasks
        var retry: () -> Void
    }
    var unfollowed: Unfollowed?
    /// Counts the refreshes, so a view can tell when a write has been read
    /// back.
    @ObservationIgnored private(set) var refreshes = 0
    /// The same count, observed, for views that read files around the
    /// index (Settings' match counts).
    private(set) var reads = 0
    /// Writes a crash or a clash left half done, for the card under focus.
    private(set) var interrupted: [InterruptedWrite] = []
    /// Folders being granted and scanned for the first time.
    private(set) var adding: [URL] = []
    private(set) var rebuilding = false
    /// The last thing that went wrong, shown in Folders until the next success.
    private(set) var problem: String?
    /// Ignore edits written but not yet in the snapshot, by root, so
    /// Settings › Folders shows them at once.
    private(set) var ignoreEdits: [RootID: IgnoreEdit] = [:]

    struct IgnoreEdit {
        var adding: [String] = []
        var removing: [String] = []

        /// The root's ignores as they'll be once the index has the edit: an
        /// entry edited in place keeps its place.
        func applied(to ignores: [String]) -> [String] {
            if removing.count == 1, adding.count == 1, let at = ignores.firstIndex(of: removing[0]) {
                var edited = ignores
                edited[at] = adding[0]
                return edited
            }
            return ignores.filter { !removing.contains($0) } + adding.filter { !ignores.contains($0) }
        }
    }

    /// After each refresh: the menu bar's `#p0` dot follows.
    @ObservationIgnored var onRefresh: (IndexSnapshot) -> Void = { _ in }
    /// A folder just added and scanned, or a folder just made a project:
    /// the panel opens it (question 5).
    enum Added { case folder(RootID), project(RootPath) }
    @ObservationIgnored var onAdded: (Added) -> Void = { _ in }
    /// Why nothing may be written, when the app is read-only (a beta
    /// without its key, or one that's ended): every write is refused with it.
    @ObservationIgnored var readOnly: () -> String? = { nil }
    /// Whether the panel follows one project (the demo), asked at each refresh.
    @ObservationIgnored var followsOneProject: () -> Bool = { false }

    private var index: IndexService?
    /// App-side changes ⌘Z takes back (Squash Done, a promotion or stopping
    /// one, a kept focus), newest last: they take turns with writes by time.
    /// One made with a write (the last tick ending a kept focus) takes that
    /// write back too, in the same ⌘Z.
    @ObservationIgnored private var appSide: [(at: Date, withWrite: Bool, undo: @Sendable (IndexService) async throws -> Void,
                                               id: UUID)] = []
    private var watch: Task<Void, Never>?
    private var watchBuilt: Task<Void, Never>?
    @ObservationIgnored private var watchDay: Task<Void, Never>?
    /// How many times each folder's `public/` has changed since launch: a
    /// site's live drafts look again when its count moves.
    private(set) var builtChanges: [RootPath: Int] = [:]
    /// Forgetting every folder at launch, which a grant waits for.
    private var forgetting: Task<Void, Never>?

    /// The database, in Application Support (the container, for the store build).
    /// Debug builds take `--store <path>`, so a test run leaves the real one alone.
    static var storeURL: URL {
        #if DEBUG
        let args = CommandLine.arguments
        if let flag = args.firstIndex(of: "--store"), flag + 1 < args.count {
            return URL(filePath: args[flag + 1])
        }
        #endif
        return URL.applicationSupportDirectory.appending(path: "Space Command/index.sqlite")
    }

    /// Debug builds take `--config-dir <dir>`: each folder's
    /// `.spacecommand.toml` is read from and written to a file of its own
    /// there, never the folder's, so a test run keeps its ignores, follows,
    /// promotions and formats to itself (`tools/debug.sh test`).
    static let configDirectory: URL? = {
        #if DEBUG
        let args = CommandLine.arguments
        if let flag = args.firstIndex(of: "--config-dir"), flag + 1 < args.count {
            return URL(filePath: args[flag + 1], directoryHint: .isDirectory)
        }
        #endif
        return nil
    }()

    /// A folder's `.spacecommand.toml`: in the folder, or a test run's own.
    static func configURL(of folder: URL) -> URL {
        configDirectory.map { IndexService.configFile(for: folder, in: $0) } ?? folder.appending(path: ".spacecommand.toml")
    }

    /// `forgettingFolders` removes every granted folder first: `--reset-all`.
    func start(settings: IndexSettings, forgettingFolders: Bool = false) {
        WriteLog.prune()
        QuestionLog.prune()
        AnswerDrops.prune()
        if let directory = Self.configDirectory {
            // --reset-all starts a test run's configs empty too.
            if forgettingFolders { try? FileManager.default.removeItem(at: directory) }
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        do {
            let index = IndexService(store: try Store(url: Self.storeURL), settings: settings,
                                     configDirectory: Self.configDirectory)
            self.index = index
            let trace = LaunchTrace.trace
            trace?("index opened")
            let forgetting: Task<Void, Never>? = forgettingFolders ? Task { _ = try? await index.removeAllRoots() } : nil
            self.forgetting = forgetting
            let launch = forgettingFolders ? IndexService.Launch(granted: 0, cached: false) : index.launch()
            granted = launch.granted
            catchingUp = launch.granted > 0
            launchedAt = .now
            trace?("grants read: \(launch.granted) folder\(launch.granted == 1 ? "" : "s"), \(launch.cached ? "an index from last launch" : "no index yet")")
            watch = Task { [weak self] in
                await forgetting?.value
                // Last launch's lists at once, from the cache (B, T197).
                if launch.cached, launch.granted > 0 {
                    await self?.refresh(early: true)
                    trace?("last launch's lists read")
                }
                do {
                    try await index.start(hold: LaunchTrace.hold, trace: trace)
                } catch {
                    self?.problem = "Couldn't open the index: \(error.localizedDescription)"
                }
                await self?.refresh()
                self?.catchingUp = false
                trace?("first snapshot")
                for await _ in index.changes {
                    await self?.refresh()
                }
            }
            // A dated snooze wakes at the start of its day, with nothing
            // written: the lists are read again when the day turns, so it
            // counts as open everywhere (docs/design/tasks.md, Snooze dates).
            watchDay = Task { [weak self] in
                for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged) {
                    await self?.refresh()
                }
            }
            watchBuilt = Task { [weak self] in
                for await folders in index.builtChanges {
                    for folder in folders { self?.builtChanges[folder, default: 0] += 1 }
                }
            }
        } catch {
            problem = "Couldn't open the index: \(error.localizedDescription)"
        }
    }

    /// How far the scan of folders being added has got.
    var scanProgress: ScanProgress.Counts? {
        index?.progress.current
    }

    /// Where a granted folder is now.
    func url(of root: RootID) -> URL? {
        roots.first { $0.id == root }?.info.url
    }

    /// A project's or vault's folder as a path, which keys its editor override.
    func folder(of ref: RootPath) -> String {
        let root = url(of: ref.root)?.standardizedFileURL.path ?? ""
        return ref.path.isEmpty ? root : "\(root)/\(ref.path)"
    }

    func stop() async {
        watch?.cancel()
        watchBuilt?.cancel()
        watchDay?.cancel()
        await index?.stop()
    }

    /// Grants folders the user chose. A folder that's already granted is
    /// skipped. Each one opens in the panel once it's scanned, unless
    /// `opening` is false (`--grant`).
    /// `name`, for one folder: what it shows under if it is, or becomes, a
    /// project (`docs/design/projects.md`, Rename a project).
    func add(_ urls: [URL], opening: Bool = true, name: String? = nil) {
        guard let index else { return }
        let granted = Set(roots.map { $0.info.url.standardizedFileURL.path })
        let new = urls.filter { !granted.contains($0.standardizedFileURL.path) && !adding.contains($0) }
        if adding.isEmpty { index.progress.reset() }
        adding += new
        Task { [forgetting] in
            await forgetting?.value
            for url in new {
                var added: RootID?
                do {
                    added = try await index.addRoot(url)
                    if let added, let name, urls.count == 1 {
                        try await index.setProjectName(RootPath(root: added, path: ""), to: name)
                    }
                    problem = nil
                } catch {
                    problem = "Couldn't add \(url.lastPathComponent): \(error.localizedDescription)"
                }
                adding.removeAll { $0 == url }
                await refresh()
                if opening, let added { onAdded(.folder(added)) }
            }
        }
    }

    /// Tries unavailable folders again: a volume was mounted, or Settings
    /// opened. Each one that's back is scanned and watched.
    func retryUnavailable() {
        guard let index, roots.contains(where: { $0.info.unavailable != nil }) else { return }
        Task {
            if (try? await index.retryUnavailable()) == true { await refresh() }
        }
    }

    /// Stops watching a folder and forgets it. Nothing in the folder changes.
    func remove(_ id: RootID) {
        guard let index else { return }
        Task {
            do {
                try await index.removeRoot(id)
            } catch {
                problem = "Couldn't remove the folder: \(error.localizedDescription)"
            }
            await refresh()
        }
    }

    func rebuild() {
        guard let index, !rebuilding else { return }
        rebuilding = true
        Task {
            do {
                try await index.rebuild()
                problem = nil
            } catch {
                problem = "Couldn't rebuild the index: \(error.localizedDescription)"
            }
            rebuilding = false
            await refresh()
        }
    }

    func update(_ settings: IndexSettings) {
        guard let index else { return }
        Task {
            do {
                try await index.update(settings: settings)
            } catch {
                problem = "Couldn't apply the new settings: \(error.localizedDescription)"
            }
            await refresh()
        }
    }

    /// Not Now on "Ignore test folders?", kept app-side.
    func dismissTestFolders(_ project: RootPath) {
        guard let index else { return }
        Task {
            try? await index.setTestFoldersDismissed(project, true)
            await refresh()
        }
    }

    /// A tag that matches several projects: the one picked, kept app-side.
    func linkTag(_ tag: String, to project: RootPath) {
        guard let index else { return }
        Task {
            try? await index.setTagLink(tag, to: project)
            await refresh()
        }
    }

    /// Ignore on a missing setup file's row: that file isn't flagged for
    /// this project again. Kept app-side.
    func hideSetupFile(_ file: String, in project: RootPath) {
        guard let index else { return }
        Task {
            try? await index.setSetupFileHidden(file, for: project, true)
            await refresh()
        }
    }

    /// An app-side change through the index, then a refresh.
    private func change(_ body: @escaping @Sendable (IndexService) async throws -> Void) {
        guard let index else { return }
        Task {
            try? await body(index)
            await refresh()
        }
    }

    /// Treat as Project on a suggestion, kept app-side, or (false) Stop
    /// Treating as Project. Either is undone with ⌘Z.
    func promote(_ folder: RootPath, _ promoted: Bool = true) {
        guard let index else { return }
        Task {
            do {
                try await index.setPromoted(folder, promoted)
                appSide.append((Date(), false, { try await $0.setPromoted(folder, !promoted) }, UUID()))
            } catch {
                NSSound.beep()
                return await refresh()
            }
            await refresh()
            if promoted { onAdded(.project(folder)) }
        }
    }

    /// The name a project shows under, or nil for its folder's. Kept app-side,
    /// and undone with ⌘Z.
    func renameProject(_ project: RootPath, to name: String?) {
        guard let index else { return }
        Task {
            do {
                let before = try await index.projectNameState(of: project)
                try await index.setProjectName(project, to: name)
                appSide.append((Date(), false, { try await $0.restoreProjectName(project, to: before) }, UUID()))
            } catch {
                NSSound.beep()
            }
            await refresh()
        }
    }

    /// Forget on an earlier name, undone with ⌘Z.
    func forgetProjectName(_ project: RootPath, _ name: String) {
        guard let index else { return }
        Task {
            do {
                let before = try await index.projectNameState(of: project)
                try await index.forgetProjectName(project, name)
                appSide.append((Date(), false, { try await $0.restoreProjectName(project, to: before) }, UUID()))
            } catch {
                NSSound.beep()
            }
            await refresh()
        }
    }

    /// Treat as Blog, or (false) Stop Treating as Blog, kept app-side and
    /// undone with ⌘Z (question 150).
    func treatAsBlog(_ folder: RootPath, _ on: Bool = true) {
        guard let index else { return }
        Task {
            do {
                try await index.setBlog(folder, on)
                appSide.append((Date(), false, { try await $0.setBlog(folder, !on) }, UUID()))
            } catch {
                NSSound.beep()
            }
            await refresh()
        }
    }

    #if DEBUG
    /// `--treat-blog` folders still to make blogs, so `--snapshot` waits for them.
    var debugBlogsPending = 0

    /// `--treat-blog <folder>`: Treat as Blog in the test index, once its
    /// granted folder is in, with no ⌘Z entry.
    func debugTreatAsBlog(_ folder: URL) {
        debugBlogsPending += 1
        func attempt(_ tries: Int) {
            let path = folder.standardizedFileURL.path(percentEncoded: false)
            let root = roots.first { root in
                let top = root.info.url.standardizedFileURL.path(percentEncoded: false)
                return path == top || path.hasPrefix(top.hasSuffix("/") ? top : top + "/")
            }
            guard let root, let index else {
                if tries > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { attempt(tries - 1) } } else { debugBlogsPending -= 1 }
                return
            }
            let top = root.info.url.standardizedFileURL.path(percentEncoded: false)
            let inside = String(path.dropFirst(top.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            Task {
                try? await index.setBlog(RootPath(root: root.id, path: inside), true)
                await refresh()
                debugBlogsPending -= 1
            }
        }
        attempt(240)
    }
    #endif

    /// Not Now on "notes looks like a blog", or (false) back from Hidden.
    func dismissBlogSuggestion(_ folder: RootPath, _ dismissed: Bool = true) {
        change { try await $0.setBlogSuggestionDismissed(folder, dismissed) }
    }

    /// Not Now on "Treat as project?", or (false) back from Hidden.
    func dismissSuggestion(_ folder: RootPath, _ dismissed: Bool = true) {
        change { try await $0.setSuggestionDismissed(folder, dismissed) }
    }

    /// Unlink on a tag chip: the tag stops filing items with the project.
    func unlinkTag(_ tag: String) { change { try await $0.setTagLink(tag, to: nil) } }

    /// Redirect on a tag chip: the tag files items with another project.
    func redirectTag(_ tag: String, to project: RootPath) { change { try await $0.setTagLink(tag, to: project) } }

    /// Back to linking by name: Hidden's Link Again.
    func relinkTag(_ tag: String) { change { try await $0.clearTagLink(tag) } }

    /// A hidden health check or setup file, back from Hidden.
    func showHealthCheck(_ check: String, for project: RootPath) {
        change { try await $0.showHealthCheck(check, for: project) }
    }

    /// "#app matches 2 projects" or "Ignore test folders?", back from Hidden.
    func showTagChoice(_ tag: String) { change { try await $0.setTagChoiceDismissed(tag, false) } }
    func showTestFolders(_ project: RootPath) { change { try await $0.setTestFoldersDismissed(project, false) } }

    /// Not Now on "#app matches 2 projects", kept app-side by the tag.
    func dismissTagChoice(_ tag: String) {
        guard let index else { return }
        Task {
            try? await index.setTagChoiceDismissed(tag, true)
            await refresh()
        }
    }

    // MARK: Writing

    /// Writes one undoable change through the Writer. Returns why nothing
    /// was written, or nil when it was.
    func perform(_ label: String, _ changes: [FileChange]) async -> WriteRefusal? {
        if case .failure(let refused) = await performing(label, changes) { return refused }
        return nil
    }

    /// As `perform`, with the change's number on the undo list, for an
    /// Undo out of turn (`undo(change:appSide:)`).
    func performing(_ label: String, _ changes: [FileChange]) async -> Result<Int64, WriteRefusal> {
        if let reason = writeRefusal() { return .failure(.readOnly(reason)) }
        guard let index else { return .failure(.failed("The index isn't open.")) }
        do {
            let receipt = try await index.perform(label, changes)
            log(receipt)
            await refresh()
            return .success(receipt.change)
        } catch {
            // A refusal often means the index was behind the file.
            await refresh()
            return .failure(error)
        }
    }

    /// Each write in the app-side log `sc writes` reads (WriteLog).
    /// An undo's label already reads "Undo Complete".
    private func log(_ receipt: WriteReceipt) {
        WriteLog.record(receipt, url: url(of:))
    }

    /// The paths of a root's files the index holds, for match counts.
    func paths(in root: RootID) async -> [String] {
        guard let index else { return [] }
        return (try? await index.paths(in: root)) ?? []
    }

    /// Settings › Tasks › Your formats: a root's `[[tasks]]` tables, added,
    /// removed or fixed through the Writer, so ⌘Z takes it back. Adding to
    /// a root without a `.spacecommand.toml` creates one.
    enum FormatEdit {
        case add(glob: String, shape: TaskShape, kind: ItemKind)
        case remove(RootConfig.TaskEntry)
        case readAs(TaskShape, RootConfig.TaskEntry)
    }

    func editFormats(_ root: Root, _ edit: FormatEdit) async -> WriteRefusal? {
        let file = RootPath(root: root.id, path: ".spacecommand.toml")
        let exists = FileManager.default.fileExists(atPath: Self.configURL(of: root.info.url).path)
        let (label, kind): (String, FileChange.Kind) = switch edit {
        case let .add(glob, shape, kind):
            ("Add Format", exists ? .edit { ConfigEditor.addTask(glob: glob, shape: shape, kind: kind, to: $0) }
                                  : .create(ConfigEditor.newFile(glob: glob, shape: shape, kind: kind)))
        case .remove(let entry):
            ("Remove Format", .edit { ConfigEditor.removeTask(at: entry.line, glob: entry.glob, from: $0) })
        case let .readAs(shape, entry):
            ("Fix Format", .edit { ConfigEditor.setShape(shape, forTaskAt: entry.line, glob: entry.glob, in: $0) })
        }
        return await perform(label, [FileChange(file, kind)])
    }

    /// Settings › Folders: adds or removes entries in a root's own `ignore`,
    /// through the Writer, so ⌘Z takes it back. Adding to a root without a
    /// `.spacecommand.toml` creates one.
    func editIgnores(_ root: Root, adding: [String] = [], removing: [String] = []) async -> WriteRefusal? {
        ignoreEdits[root.id] = IgnoreEdit(adding: adding, removing: removing)
        defer { ignoreEdits[root.id] = nil }
        return await edit("ignore", in: root, adding: adding, removing: removing,
                          label: removing.isEmpty ? "Add Ignore" : adding.isEmpty ? "Remove Ignore" : "Edit Ignore")
    }

    /// An array in a root's `.spacecommand.toml` (`ignore`, `follow`).
    private func edit(_ key: String, in root: Root, adding: [String], removing: [String], label: String) async -> WriteRefusal? {
        let file = RootPath(root: root.id, path: ".spacecommand.toml")
        let exists = FileManager.default.fileExists(atPath: Self.configURL(of: root.info.url).path)
        let kind: FileChange.Kind
        if adding.count == 1, removing.count == 1 {
            // An entry edited in place, where it stands.
            kind = .edit { ConfigEditor.replace(removing[0], with: adding[0], in: key, text: $0) }
        } else if !adding.isEmpty {
            kind = exists ? .edit { ConfigEditor.add(adding, to: key, in: $0) } : .create(ConfigEditor.newFile(key, adding))
        } else {
            kind = .edit { ConfigEditor.remove(removing, from: key, in: $0) }
        }
        return await perform(label, [FileChange(file, kind)])
    }

    /// Follow on a symlinked folder: its target, approved in the open
    /// panel, becomes a granted folder of its own, and the root's `follow`
    /// notes the link. A pick other than the target is refused.
    func follow(_ link: FolderLink, in root: Root) async -> String? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.directoryURL = link.target
        panel.prompt = "Follow"
        panel.message = "\(link.path)/ points here. Follow it to watch this folder too."
        // One focus rule: the app is active before a picker opens.
        NSApp.activate()
        guard panel.runModal() == .OK, let picked = panel.url else { return nil }
        guard picked.realPath == link.target.realPath else {
            return "That isn't where \(link.path)/ points. Choose \((link.target.path as NSString).abbreviatingWithTildeInPath)."
        }
        add([picked])
        guard link.state != .followedNotGranted else { return nil }
        return await edit("follow", in: root, adding: [link.path + "/"], removing: [], label: "Follow Link").map { _ in
            "Couldn't note it in .spacecommand.toml."
        }
    }

    /// Unfollow: the target stops being watched, and `follow` forgets the link.
    func unfollow(_ link: FolderLink, in root: Root) async -> String? {
        if case .followed(let target) = link.state { remove(target) }
        return await edit("follow", in: root, adding: [], removing: [link.path + "/", link.path], label: "Unfollow Link").map { _ in
            "Couldn't change .spacecommand.toml."
        }
    }

    /// Moves a folder the app wrote (the tour) to the Trash, and ⌘Z moves it
    /// back while it's still there. Returns what went wrong, or nil.
    func trash(_ folder: RootPath) async -> String? {
        if let reason = writeRefusal() { return reason }
        guard let base = url(of: folder.root), !folder.path.isEmpty else { return "Its folder isn't available." }
        let original = base.appending(path: folder.path)
        var trashed: NSURL?
        do {
            try FileManager.default.trashItem(at: original, resultingItemURL: &trashed)
        } catch {
            return "Couldn't move it to the Trash: \(error.localizedDescription)"
        }
        if let back = trashed as URL? {
            appSide.append((Date(), false, { _ in try FileManager.default.moveItem(at: back, to: original) }, UUID()))
        }
        await refresh()
        return nil
    }

    /// An app-side change made elsewhere (a kept focus), for ⌘Z to take
    /// back; `withWrite` when it went with the write just made.
    /// Returns its id, for `undo(appSide:)`.
    @discardableResult
    func recordAppSide(withWrite: Bool = false, undo: @escaping @MainActor @Sendable () -> Void) -> UUID {
        let id = UUID()
        appSide.append((Date(), withWrite, { _ in await undo() }, id))
        return id
    }

    /// Squash Done: finished items roll off now. App-side, and undone with
    /// ⌘Z in turn, or out of turn by the squash notice's Undo; `undone`
    /// runs either way. Returns its id on the undo list.
    @discardableResult
    func squash(_ items: [IndexedItem], undone: @escaping @MainActor @Sendable () -> Void = {}) async -> UUID? {
        guard let index, !items.isEmpty else { return nil }
        let id = UUID()
        do {
            try await index.setSquashed(items, true)
            appSide.append((Date(), false, { service in
                try await service.setSquashed(items, false)
                await undone()
            }, id))
        } catch {
            NSSound.beep()
            await refresh()
            return nil
        }
        await refresh()
        return id
    }

    #if DEBUG
    /// `--new-lines <n>`: the n open tasks and ideas in the most recently
    /// changed files, as if added this morning, the first an hour ago and
    /// each next one 20 minutes earlier, so Today's New has lines to draw.
    func markNew(_ count: Int) async {
        guard let index, let snapshot else { return }
        let changed = snapshot.changed
        // Only lines All projects' list shows (tests and the like aren't
        // New's), so each one marked draws.
        let listed = TaskList.build(snapshot, scope: .all).groups.flatMap { $0.sections.flatMap { $0.rows } }
        let open = listed.filter { !$0.item.isDone && !$0.item.isSnoozed && ($0.item.kind == .todo || $0.item.kind == .idea) }
            .sorted { a, b in
                let (da, db) = (changed[a.file] ?? .distantPast, changed[b.file] ?? .distantPast)
                return da != db ? da > db : a.file.path != b.file.path ? a.file.path < b.file.path : a.item.line < b.item.line
            }
        let morning = Calendar.current.startOfDay(for: .now)
        let lines = open.prefix(count).enumerated().map { ($1, max(morning, Date.now.addingTimeInterval(Double(-3600 - 1200 * $0)))) }
        try? await index.markSeen(lines)
        await refresh()
    }

    /// `--keep-done`: every done line, a sorted triage line among them, as
    /// finished a minute ago, so it's still listed rather than rolled off
    /// as already done when first read. The test index only.
    func keepDone() async {
        guard let index, let snapshot else { return }
        try? await index.markDone(snapshot.items.filter(\.item.isDone), at: Date.now.addingTimeInterval(-60))
        await refresh()
    }
    #endif

    /// Squash Stale: open lines leave Today and Stale until their line
    /// changes. App-side, and undone as Squash Done is.
    @discardableResult
    func squashStale(_ items: [IndexedItem], undone: @escaping @MainActor @Sendable () -> Void = {}) async -> UUID? {
        guard let index, !items.isEmpty else { return nil }
        let id = UUID()
        do {
            try await index.setStaleSquashed(items, true)
            appSide.append((Date(), false, { service in
                try await service.setStaleSquashed(items, false)
                await undone()
            }, id))
        } catch {
            NSSound.beep()
            await refresh()
            return nil
        }
        await refresh()
        return id
    }

    /// A write undone out of turn, with the app-side entry that stood for
    /// it on the undo list: Squash Phase's notice's Undo.
    func undo(change: Int64, appSide id: UUID?) async -> WriteRefusal? {
        guard let index else { return .nothingToUndo }
        if let reason = writeRefusal() { return .readOnly(reason) }
        if let id, let at = appSide.firstIndex(where: { $0.id == id }) { appSide.remove(at: at) }
        do {
            log(try await index.undo(change))
            await refresh()
            return nil
        } catch {
            await refresh()
            return error
        }
    }

    /// One app-side change undone out of turn: the squash notice's Undo.
    func undo(appSide id: UUID) async {
        guard let index, let at = appSide.firstIndex(where: { $0.id == id }) else { return }
        let change = appSide.remove(at: at)
        try? await change.undo(index)
        await refresh()
    }

    /// As Settings › Folders lists them: by folder path, case-insensitive,
    /// with each folder watched by following a link right under the folder
    /// the link is in.
    static func ordered(_ roots: [Root]) -> [Root] {
        func byPath(_ a: URL, _ b: URL) -> Bool { a.path.caseInsensitiveCompare(b.path) == .orderedAscending }
        func source(_ root: Root) -> Root? {
            root.info.followedFrom.flatMap { link in
                roots.filter { link.path.hasPrefix($0.info.url.path + "/") }.max { $0.info.url.path.count < $1.info.url.path.count }
            }
        }
        var ordered = roots.filter { source($0) == nil }.sorted { byPath($0.info.url, $1.info.url) }
        var waiting = roots.filter { source($0) != nil }.sorted { byPath($0.info.followedFrom!, $1.info.followedFrom!) }
        // Placed once their source is, so a link inside a followed folder works too.
        while let next = waiting.firstIndex(where: { root in ordered.contains { $0.id == source(root)?.id } }) {
            let root = waiting.remove(at: next)
            var at = ordered.firstIndex { $0.id == source(root)?.id }! + 1
            // After its source's other followed folders that sort before it.
            while at < ordered.count, let from = ordered[at].info.followedFrom, source(ordered[at])?.id == source(root)?.id,
                  byPath(from, root.info.followedFrom!) { at += 1 }
            ordered.insert(root, at: at)
        }
        return ordered + waiting
    }

    /// ⌘Z: takes back the last write, or an app-side change made since.
    func undoLast() async -> WriteRefusal? {
        guard let index else { return .nothingToUndo }
        if let change = appSide.last {
            let write = (try? await index.lastUndoable())?.at ?? .distantPast
            if change.at > write {
                appSide.removeLast()
                try? await change.undo(index)
                if change.withWrite, let receipt = try? await index.undoLast() { log(receipt) }
                await refresh()
                return nil
            }
        }
        if let reason = writeRefusal() { return .readOnly(reason) }
        do {
            log(try await index.undoLast())
            await refresh()
            return nil
        } catch {
            return error
        }
    }

    /// Keep File (`restore: false`) or Restore Original.
    func resolveInterrupted(_ id: Int64, restore: Bool) async -> WriteRefusal? {
        guard let index else { return nil }
        // Keep File writes nothing; Restore Original puts the old text back.
        if restore, let reason = writeRefusal() { return .readOnly(reason) }
        do {
            try await index.resolveInterrupted(id, restore: restore)
            await refresh()
            return nil
        } catch {
            return error
        }
    }

    /// `early`: last launch's lists, before the index has opened its
    /// folders; interrupted writes wait for the real read.
    private func refresh(early: Bool = false) async {
        guard let index, let snapshot = try? await index.snapshot() else { return }
        // The roots with the snapshot, before anything awaits: the welcome
        // read a snapshot without them as no folders granted (T168).
        roots = Self.ordered(snapshot.roots.map { info in
            let isVault = snapshot.vaults.contains(RootPath(root: info.id, path: ""))
            // A folder that is a vault says so; its own project isn't counted again.
            return Root(info: info,
                        projects: snapshot.projects.count { $0.ref.root == info.id && !(isVault && $0.ref.path.isEmpty) },
                        isVault: isVault)
        })
        full = snapshot
        applyDemo()
        refreshes += 1
        reads += 1
        onRefresh(self.snapshot ?? snapshot)
        if early { return }
        interrupted = (try? await index.interruptedWrites()) ?? []
    }

    /// Narrows the panel's snapshot to the demo's project, or widens it
    /// again, from the full one. The pick is kept app-side: the most active
    /// project until the user picks with Follow Instead, and a picked
    /// project whose folder is away for now comes back with it.
    func applyDemo() {
        guard let full else { return }
        guard followsOneProject() else {
            snapshot = full
            demo = nil
            unfollowed = nil
            return
        }
        // Matched by ID, then by the folder's path, so a folder granted
        // again keeps the choice; a choice that's gone is kept, not replaced.
        let match = full.demoMatch(Preferences.shared.demoFollowed.first)
        if let pick = match.pick, Preferences.shared.demoFollowed != [pick] { Preferences.shared.demoFollowed = [pick] }
        let following: Set<RootPath> = match.followed.map { [$0] } ?? []
        demo = Demo(followed: match.followed, others: full.demoUnfollowed(following), fellBackFrom: match.fellBackFrom?.title)
        snapshot = full.demo(following: following)
    }

    /// Follow Instead: the demo follows `project` in place of the one it did.
    func follow(_ project: RootPath) {
        let folder = roots.first { $0.id == project.root }.map { IndexSnapshot.folderPath($0.info.url) }
        Preferences.shared.demoFollowed = [DemoPick(project, folder: folder, name: full?.project(project)?.project.name)]
        let retry = unfollowed?.project.ref == project ? unfollowed?.retry : nil
        unfollowed = nil
        applyDemo()
        retry?()
        if let snapshot { onRefresh(snapshot) }
    }

    /// A key added or removed: the lists widen or narrow at once.
    func licenceChanged() {
        applyDemo()
        if let snapshot { onRefresh(snapshot) }
    }

    /// Why nothing may be written now: a read-only beta, or the launch
    /// read not in yet (its lists may be out of date).
    func writeRefusal() -> String? {
        readOnly() ?? (catchingUp ? "Space Command is still catching up on your folders. Try again in a moment." : nil)
    }
}

/// Debug's launch tools (T197): `--trace-launch` logs each launch step's
/// time since the process started to stderr, and `--hold-read <seconds>`
/// holds the index's first read that long, so the wait can be seen.
enum LaunchTrace {
    static let trace: (@Sendable (String) -> Void)? = {
        #if DEBUG
        guard CommandLine.arguments.contains("--trace-launch") else { return nil }
        let started = processStart
        return { step in
            let line = String(format: "[launch] %7.3f s  %@\n", Date.now.timeIntervalSince(started), step)
            FileHandle.standardError.write(Data(line.utf8))
        }
        #else
        return nil
        #endif
    }()

    static let hold: Duration = {
        #if DEBUG
        let args = CommandLine.arguments
        if let at = args.firstIndex(of: "--hold-read"), at + 1 < args.count, let seconds = Double(args[at + 1]) {
            return .milliseconds(Int(seconds * 1000))
        }
        #endif
        return .zero
    }()

    /// Once per launch: the panel's first draw with lists, or with the wait.
    @MainActor private static var drawn: Set<String> = []

    @MainActor static func drew(_ what: String) {
        guard let trace, drawn.insert(what).inserted else { return }
        trace("first draw: \(what)")
    }

    /// When the process began, from the kernel.
    private static var processStart: Date {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0 else { return .now }
        let start = info.kp_proc.p_starttime
        return Date(timeIntervalSince1970: Double(start.tv_sec) + Double(start.tv_usec) / 1e6)
    }
}
