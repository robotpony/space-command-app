import Foundation
import SpaceCommandCore

/// The index: granted roots, watched with FSEvents and scanned into the
/// store. The app grants roots, starts it at launch, stops it at quit, and
/// reads `snapshot()` whenever `changes` says something moved.
public actor IndexService {
    public nonisolated let store: Store
    public private(set) var settings: IndexSettings
    /// How far the walks have got, for the welcome's first scan.
    public nonisolated let progress = ScanProgress()
    /// The root that changed, after each scan that changed something.
    public nonisolated let changes: AsyncStream<RootID>
    private let changed: AsyncStream<RootID>.Continuation
    /// The folders whose `public/` changed in a batch, once per batch: a
    /// site's built pages, which decide its live drafts. `public/` is never
    /// scanned; this only says to look again.
    public nonisolated let builtChanges: AsyncStream<Set<RootPath>>
    private let builtChanged: AsyncStream<Set<RootPath>>.Continuation

    private struct Live {
        var context: RootContext
        var access: HeldAccess
        var watcher: RootWatcher?
        var task: Task<Void, Never>?
    }

    private var live: [RootID: Live] = [:]
    /// Roots whose bookmark didn't resolve, with why.
    private var unavailable: [RootID: String] = [:]
    /// Roots whose last FSEvents batch failed: walked whole at the next one.
    private var needsWalk: Set<RootID> = []
    /// FSEvents latency, shorter in tests.
    private let latency: TimeInterval
    /// Off for one-shot tools (`sc-snapshot`), which scan and quit.
    private let watching: Bool
    /// Fault injection for the Writer's tests.
    private(set) var writerHooks = Writer.Hooks()

    func setWriterHooks(_ hooks: Writer.Hooks) {
        writerHooks = hooks
    }

    /// Where each folder's `.spacecommand.toml` is kept instead of in the
    /// folder: a test run's own (`--config-dir`). Nil reads the folder's.
    private let configDirectory: URL?

    /// Where `folder`'s `.spacecommand.toml` is kept in a directory of them.
    public nonisolated static func configFile(for folder: URL, in directory: URL) -> URL {
        RootContext.configFile(for: folder, in: directory)
    }

    public init(store: Store, settings: IndexSettings = IndexSettings(), latency: TimeInterval = 0.3,
                watching: Bool = true, configDirectory: URL? = nil) {
        self.configDirectory = configDirectory
        self.store = store
        self.settings = settings
        self.latency = latency
        self.watching = watching
        (changes, changed) = AsyncStream.makeStream(of: RootID.self)
        (builtChanges, builtChanged) = AsyncStream.makeStream(of: Set<RootPath>.self)
    }

    private var scanner: RootScanner { RootScanner(store: store, settings: settings, progress: progress) }

    // MARK: Roots

    /// Grants a root the user chose (open panel or drop), scans it, and
    /// starts watching it.
    @discardableResult
    public func addRoot(_ url: URL) throws -> RootID {
        // A folder granted twice would show every item twice.
        let path = url.realPath.path
        if let existing = try store.grants().first(where: { URL(filePath: $0.path).realPath.path == path }) {
            return existing.rootID
        }
        let bookmark = try RootAccess.bookmark(for: url)
        let id = UUID().uuidString
        try store.save(GrantRecord(rootID: id, bookmark: bookmark, path: url.path,
                                   position: try store.nextGrantPosition(), addedAt: Date()))
        try open(id, url: url)
        try rewalkRoots(containing: url.realPath.path, except: id)
        return id
    }

    public func removeRoot(_ id: RootID) throws {
        let grant = try store.grants().first { $0.rootID == id }
        let path = live[id]?.context.path ?? grant.map { URL(filePath: $0.path).realPath.path }
        close(id, saving: false)
        unavailable[id] = nil
        try store.removeRoot(id)
        changed.yield(id)
        if let path { try rewalkRoots(containing: path, except: id) }
    }

    /// Forgets every granted folder, before `start`: Debug's `--reset-all`.
    /// Nothing in the folders changes.
    public func removeAllRoots() throws {
        for grant in try store.grants() { try removeRoot(grant.rootID) }
    }

    /// A root inside another was granted or removed: the outer roots walk
    /// again, to hand its files over or take them back.
    private func rewalkRoots(containing path: String, except id: RootID) throws {
        for (other, root) in live where other != id && root.context.contains(path) && root.context.path != path {
            try fullWalk(other, reparse: false)
            try saveState(other, eventID: RootWatcher.currentEventID)
        }
    }

    /// The real paths of every granted root but `id`, leaving out the
    /// unavailable ones, whose files the outer root covers meanwhile.
    private func otherRoots(than id: RootID) -> [String] {
        ((try? store.grants()) ?? []).filter { $0.rootID != id && unavailable[$0.rootID] == nil }.map { live[$0.rootID]?.context.path ?? URL(filePath: $0.path).realPath.path }
    }

    /// What the store knows before `start`, read straight from it: how
    /// many folders are granted, and whether the cache holds a read of any
    /// of them (none on a first launch or after Rebuild Index). The panel
    /// shows the grants at once rather than "no folders" (T197).
    public struct Launch: Sendable, Equatable {
        public var granted: Int
        public var cached: Bool

        public init(granted: Int, cached: Bool) {
            self.granted = granted
            self.cached = cached
        }
    }

    public nonisolated func launch() -> Launch {
        let grants = (try? store.grants()) ?? []
        let cached = grants.contains { ((try? store.rootState($0.rootID)) ?? nil) != nil }
        return Launch(granted: grants.count, cached: cached)
    }

    /// At launch: resolves every grant, catches up on what changed while
    /// the app was closed (replaying FSEvents from the saved ID, or walking
    /// when history can't be trusted), and starts watching. `hold` waits
    /// that long in all, spread over the folders, before opening them
    /// (Debug's `--hold-read`), and `trace` hears each step (`--trace-launch`).
    public func start(hold: Duration = .zero, trace: (@Sendable (String) -> Void)? = nil) async throws {
        // Resolve every grant before opening any, so an outer root knows
        // which nested roots are unavailable and covers their files.
        var resolved: [(RootID, URL)] = []
        for grant in try store.grants() where live[grant.rootID] == nil {
            if let url = resolve(grant) { resolved.append((grant.rootID, url)) }
        }
        trace?("grants resolved: \(resolved.count) of \(try store.grants().count)")
        defer { progress.opening(nil) }
        for (at, (id, url)) in resolved.enumerated() {
            progress.opening(.init(name: url.lastPathComponent, number: at + 1, of: resolved.count))
            if hold > .zero { try? await Task.sleep(for: hold / resolved.count) }
            let began = ContinuousClock.now
            do {
                try open(id, url: url, trace: trace)
            } catch {
                unavailable[id] = "\(error)"
            }
            if let trace {
                let files = (try? store.fileCount(in: id)) ?? 0
                trace("opened \(url.lastPathComponent): \(files) files in \(Self.seconds(ContinuousClock.now - began))")
            }
        }
        // Changelogs indexed before they stopped being task sources, or
        // while their project's setting was different, read again.
        var began = ContinuousClock.now
        try? reparseChangelogs()
        trace?("changelogs read again in \(Self.seconds(ContinuousClock.now - began))")
        // Writes a crash cut short, now that their roots are open.
        began = ContinuousClock.now
        try? writer.recover()
        trace?("interrupted writes recovered in \(Self.seconds(ContinuousClock.now - began))")
    }

    static func seconds(_ duration: Duration) -> String {
        let (s, atto) = duration.components
        return String(format: "%.3f s", Double(s) + Double(atto) / 1e18)
    }

    /// Tries the unavailable roots again (a volume was mounted, or Settings
    /// opened). One that resolves takes its files back from an outer root.
    /// Returns true when any came back.
    @discardableResult
    public func retryUnavailable() throws -> Bool {
        let waiting = try store.grants().filter { unavailable[$0.rootID] != nil && live[$0.rootID] == nil }
        var back = false
        for grant in waiting {
            guard let url = resolve(grant) else { continue }
            do {
                try open(grant.rootID, url: url)
                try rewalkRoots(containing: url.realPath.path, except: grant.rootID)
                changed.yield(grant.rootID)
                back = true
            } catch {
                unavailable[grant.rootID] = "\(error)"
            }
        }
        return back
    }

    /// Resolves a grant's bookmark, saving a refreshed one, or marks the
    /// root unavailable.
    private func resolve(_ grant: GrantRecord) -> URL? {
        do {
            let resolved = try RootAccess.resolve(grant.bookmark)
            var updated = grant
            updated.path = resolved.url.path
            if let refreshed = resolved.refreshed { updated.bookmark = refreshed }
            if updated.path != grant.path || updated.bookmark != grant.bookmark { try store.save(updated) }
            unavailable[grant.rootID] = nil
            return resolved.url
        } catch {
            unavailable[grant.rootID] = "\(error)"
            return nil
        }
    }

    /// At quit: saves where each root's history was left, so the next
    /// launch replays from there. Quiet roots save the current ID too.
    public func stop() async {
        for id in Array(live.keys) {
            let now = RootWatcher.currentEventID
            if let watcher = live[id]?.watcher {
                watcher.stop()
            }
            await live[id]?.task?.value
            close(id, saving: true, eventID: now)
        }
    }

    /// Settings › Advanced › Rebuild Index: drops the cache and walks every
    /// root from scratch. Grants and overrides stay.
    public func rebuild() async throws {
        await stop()
        try store.clearCache()
        try await start()
    }

    /// New global settings. Changing what's ignored walks every root again.
    public func update(settings new: IndexSettings) throws {
        let rewalk = new.globalIgnores != settings.globalIgnores || new.honourGitignore != settings.honourGitignore
        let changelogs = new.changelogProjects != settings.changelogProjects
        let ownership = new.ownership != settings.ownership
        let references = new.referenceFile.caseInsensitiveCompare(settings.referenceFile) != .orderedSame
            // A well-known file turned off or on reads differently.
            || new.wellKnownOff != settings.wellKnownOff
        let microsites = new.micrositesAreProjects != settings.micrositesAreProjects
            || (new.micrositesAreProjects && new.notSites != settings.notSites)
        let notes = new.draftNoteFields != settings.draftNoteFields
        let names = new.folderNames != settings.folderNames
        settings = new
        if ownership || notes || names { changed.yield("") }
        if microsites, !rewalk, !references {
            for id in live.keys.sorted() {
                try refreshProjects(id, gitChanged: [])
                changed.yield(id)
            }
        }
        if rewalk || references {
            // A new reference file name reads every file again, as either name may hold tasks.
            for id in live.keys.sorted() {
                try fullWalk(id, reparse: references)
            }
        } else if changelogs {
            try reparseChangelogs()
        }
    }

    /// Reads every changelog again, after a project's ⓘ turned its
    /// changelogs on or off.
    private func reparseChangelogs() throws {
        for id in live.keys.sorted() {
            guard let context = live[id]?.context else { continue }
            var changed = false
            for (path, record) in try store.files(in: id)
            where TaskFormat.isChangelog(path, custom: context.config.tasks) {
                guard let stat = FileStat(path: context.absolute(path)) else { continue }
                changed = try scanner.process(path, stat: stat, existing: record, root: context, reparse: true) || changed
            }
            if changed { self.changed.yield(id) }
        }
    }

    /// Opens a root; one that throws (it can't be listed, say) is closed
    /// again, so it's unavailable and `retryUnavailable` tries it later.
    private func open(_ id: RootID, url: URL, trace: (@Sendable (String) -> Void)? = nil) throws {
        do {
            try opening(id, url: url, trace: trace)
        } catch {
            close(id, saving: false)
            throw error
        }
    }

    private func opening(_ id: RootID, url: URL, trace: (@Sendable (String) -> Void)?) throws {
        var began = ContinuousClock.now
        let access = HeldAccess(url)
        let context = RootContext.load(id: id, url: url, others: otherRoots(than: id), configDirectory: configDirectory)
        live[id] = Live(context: context, access: access)

        let state = try store.rootState(id)
        let device = RootWatcher.deviceUUID(forPath: context.path)
        trace?("  \(url.lastPathComponent): config and state read in \(Self.seconds(ContinuousClock.now - began))")
        began = ContinuousClock.now
        let since: UInt64
        // No device UUID (a volume without persistent event IDs) means its
        // history can't be trusted, so it's walked.
        if let saved = state?.eventID, saved > 0, let device, state?.deviceUUID == device, state?.configHash == context.walkKey {
            since = UInt64(saved)
            // From the folders already recorded, so a change in what counts
            // as a project (vaults, 0.49.0) applies without a walk.
            try refreshProjects(id, gitChanged: [])
            trace?("  \(url.lastPathComponent): saved history kept, projects refreshed in \(Self.seconds(ContinuousClock.now - began))")
        } else {
            // First grant, another volume, or a config or nested roots that
            // changed while closed: walk, and replay from before the walk began.
            since = RootWatcher.currentEventID
            try fullWalk(id, reparse: state != nil)
            try saveState(id, eventID: since)
            let why = state == nil ? "no saved state" : device == nil ? "no persistent event IDs"
                : state?.deviceUUID != device ? "another volume"
                : state?.configHash != context.walkKey ? "config or nested roots changed" : "no saved event"
            trace?("  \(url.lastPathComponent): walked (\(why)) in \(Self.seconds(ContinuousClock.now - began))")
        }
        guard watching else { return }
        let watcher = RootWatcher(path: context.path, since: since, latency: latency)
        live[id]?.watcher = watcher
        live[id]?.task = Task { [weak self] in
            for await batch in watcher.batches {
                await self?.handle(batch, root: id)
            }
        }
        watcher.start()
    }

    private func close(_ id: RootID, saving: Bool, eventID: UInt64? = nil) {
        // Saved while the root is still live, so saveState finds its context;
        // it skips a root that needs a walk, whose event ID can't be trusted.
        if saving, let eventID { try? saveState(id, eventID: eventID) }
        needsWalk.remove(id)
        guard let root = live.removeValue(forKey: id) else { return }
        root.watcher?.stop()
        root.task?.cancel()
        root.access.release()
    }

    // MARK: Scanning

    /// The items the last snapshot decoded, by row id, with the bytes they
    /// came from and their keys: the next decodes only rows that changed
    /// (CR-27). Rows that are gone drop out at each snapshot.
    struct DecodedItem {
        var payload: Data
        var path: String
        var item: Item?
        var anchorKey: String?
        var ideaKey: String
    }
    private var itemCache: [Int64: DecodedItem] = [:]

    /// How many times the projects were worked out again, for tests (CR-26).
    private(set) var projectRefreshes = 0

    private func handle(_ batch: RootWatcher.Batch, root id: RootID) {
        guard let root = live[id] else { return }
        do {
            var changedFiles = 0
            var paths = batch.paths
            // An earlier batch failed: what it held is unknown, so the
            // whole root is walked first.
            if needsWalk.contains(id) {
                try fullWalk(id, reparse: false)
                needsWalk.remove(id)
                changedFiles = 1
            }
            let built = Self.builtFolders(paths.compactMap { root.context.relative($0) })
            if !built.isEmpty { builtChanged.yield(Set(built.map { RootPath(root: id, path: $0) })) }
            // The root's own config first, so the rest of the batch reads
            // with its new ignores.
            let config = paths.remove(root.context.absolute(RootScanner.configName)) != nil
            if batch.needsFullScan {
                try fullWalk(id, reparse: false)
                changedFiles = 1
            } else {
                let change = config ? try rootConfigChanged(id) : .unchanged
                if change != .unchanged { changedFiles = 1 }
                if change != .walked, !paths.isEmpty, let context = live[id]?.context {
                    let report = try scanner.apply(paths, root: context)
                    if let walk = report.needsFullWalk {
                        try fullWalk(id, reparse: walk.reparse)
                        changedFiles = 1
                    } else {
                        if report.projectsMayChange || !report.gitChanged.isEmpty {
                            try refreshProjects(id, gitChanged: report.gitChanged)
                        }
                        changedFiles += report.changedFiles + report.gitChanged.count
                    }
                }
            }
            if batch.lastEventID > 0 { try saveState(id, eventID: batch.lastEventID) }
            if changedFiles > 0 { changed.yield(id) }
        } catch {
            // A failed batch is made good by a full walk at the next batch,
            // or at launch: until then no event ID is saved past it.
            needsWalk.insert(id)
            try? store.save(RootStateRecord(rootID: id, eventID: nil, deviceUUID: nil, configHash: nil,
                                            configProblems: root.context.config.problems, scannedAt: nil))
            // The root itself moved or went (renamed, a volume ejected): it's
            // closed and unavailable, so a retry can find it, and one is tried
            // now, since a moved folder's bookmark already knows where (CR-12).
            if error is RootScanner.Unlistable || !FileManager.default.fileExists(atPath: root.context.path) {
                close(id, saving: false)
                unavailable[id] = "\(error)"
                _ = try? retryUnavailable()
                changed.yield(id)
            }
        }
    }

    /// The folders holding a `public/` that `paths` (root-relative) are in
    /// or are: "site" for "site/public/posts/a/index.html", "" for "public".
    static func builtFolders(_ paths: some Sequence<String>) -> Set<String> {
        var folders: Set<String> = []
        for path in paths {
            // Hugo's and Hexo's `public/`, Jekyll's `_site/`.
            for output in ["public", "_site"] {
                if path == output || path.hasPrefix(output + "/") {
                    folders.insert("")
                } else if let range = path.range(of: "/\(output)/")
                            ?? (path.hasSuffix("/" + output) ? path.range(of: "/" + output, options: .backwards) : nil) {
                    folders.insert(String(path[..<range.lowerBound]))
                }
            }
        }
        return folders
    }

    /// The test and tool entry point for a batch of paths, as the watcher
    /// would deliver them.
    func apply(paths: Set<String>, root id: RootID) {
        var batch = RootWatcher.Batch()
        batch.paths = paths
        handle(batch, root: id)
    }

    private enum ConfigChange { case unchanged, updated, walked }

    /// The root's `.spacecommand.toml` changed. Our own write is re-reported
    /// by FSEvents, so the same bytes again are nothing. Changed task formats
    /// read every file differently, so they walk and re-read the root; changed
    /// ignores only drop or add what they cover; the rest (promotions,
    /// not_sites, follow, the editor) only re-derives projects.
    private func rootConfigChanged(_ id: RootID) throws -> ConfigChange {
        guard let old = live[id]?.context else { return .unchanged }
        let new = RootContext.load(id: id, url: old.url, others: otherRoots(than: id), configDirectory: configDirectory)
        guard new.configHash != old.configHash || new.nested != old.nested else { return .unchanged }
        guard Self.formats(old.config) == Self.formats(new.config), new.nested == old.nested else {
            try fullWalk(id, reparse: true)
            return .walked
        }
        live[id]?.context = new
        try scanner.updateIgnores(from: old, to: new)
        try refreshProjects(id, gitChanged: [])
        return .updated
    }

    /// The `[[tasks]]` tables as written, to tell whether files read differently.
    private static func formats(_ config: RootConfig) -> [[String?]] {
        config.taskEntries.map { [$0.glob, $0.shape, $0.kind, $0.pattern] }
    }

    private func fullWalk(_ id: RootID, reparse: Bool) throws {
        guard let root = live[id] else { return }
        let context = RootContext.load(id: id, url: root.context.url, others: otherRoots(than: id), configDirectory: configDirectory)
        live[id]?.context = context
        try scanner.walk(context, reparse: reparse)
        try refreshProjects(id, gitChanged: nil)
        changed.yield(id)
    }

    private func saveState(_ id: RootID, eventID: UInt64) throws {
        guard let context = live[id]?.context, !needsWalk.contains(id) else { return }
        try store.save(RootStateRecord(rootID: id, eventID: Int64(bitPattern: eventID),
                                       deviceUUID: RootWatcher.deviceUUID(forPath: context.path),
                                       configHash: context.walkKey, configProblems: context.config.problems,
                                       scannedAt: Date()))
    }

    /// Settings' Not sites, plus the root's own (`not_sites`).
    private func notSites(_ context: RootContext) -> [String] {
        settings.notSites + context.config.notSites
    }

    /// The root's sites other than Hugo's, by folder, for "Treat sites
    /// inside a project as projects": Jekyll and Hexo, Eleventy and Astro by
    /// their config, and the blogs you made one or its config names.
    private func otherSites(_ id: RootID, folders: [FolderRecord]) -> Set<String> {
        guard settings.micrositesAreProjects, let context = live[id]?.context else { return [] }
        let markers = ProjectDetector.markersByFolder(folders)
        var found = Set(StaticSiteIndex.find(markers: markers) { path in
            (try? Data(contentsOf: context.url.appending(path: path))).flatMap(FileText.decode)
        }.map(\.path))
        for (path, own) in markers where own.contains(where: { Eleventy.configs.contains($0) || Astro.configs.contains($0) }) {
            found.insert(path)
        }
        found.formUnion(((try? store.blogs()) ?? []).filter { $0.root == id }.map(\.path))
        found.formUnion(context.config.blogs.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "/")) })
        return found
    }

    /// Re-derives the root's projects from its folders. Git facts are read
    /// again only for repos whose `.git` changed (nil: all of them).
    private func refreshProjects(_ id: RootID, gitChanged: Set<String>?) throws {
        guard let context = live[id]?.context else { return }
        projectRefreshes += 1
        let promoted = Set(context.config.promote).union(try store.promotions().filter { $0.rootID == id }.map(\.path))
        let folders = try store.folders(in: id)
        let detected = ProjectDetector.detect(folders: folders, promoted: promoted,
                                              rootName: context.url.lastPathComponent,
                                              microsites: settings.micrositesAreProjects,
                                              notSites: notSites(context), sites: otherSites(id, folders: folders)).projects
        let existing = Dictionary(uniqueKeysWithValues: try store.projectRecords().filter { $0.rootID == id }.map { ($0.path, $0) })
        let records = detected.map { project -> ProjectRecord in
            var record = ProjectRecord(rootID: id, path: project.path, name: project.name,
                                       signals: project.signals.map(\.rawValue).sorted())
            // A record from before commits were kept reads its reflog again.
            let reuse = existing[project.path].flatMap { old in
                gitChanged.map { !$0.contains(project.path) } ?? false ? old : nil
            }.flatMap { ($0.commits.isEmpty && $0.lastCommit != nil) || $0.localCommits == nil
                || (project.signals.contains(.git) && $0.started == nil) ? nil : $0 }
            if let reuse {
                (record.lastCommit, record.commits, record.branch, record.remote) = (reuse.lastCommit, reuse.commits, reuse.branch, reuse.remote)
                record.localCommits = reuse.localCommits
                record.started = reuse.started
            } else if project.signals.contains(.git) {
                let facts = GitReader.facts(project: context.url.appending(path: project.path))
                (record.lastCommit, record.branch, record.remote) = (facts.lastCommit, facts.branch, facts.remote)
                record.commits = facts.commits.map(\.timeIntervalSince1970)
                record.localCommits = facts.localCommits
                record.started = facts.started?.timeIntervalSince1970
            } else {
                record.localCommits = 0
            }
            return record
        }
        try store.replaceProjects(records, in: id)
    }

    // MARK: The user's say (app-side)

    /// Treat as Project, or take it back.
    public func setPromoted(_ folder: RootPath, _ promoted: Bool) throws {
        try store.setPromoted(folder, promoted)
        try refreshProjects(folder.root, gitChanged: [folder.path])
        changed.yield(folder.root)
    }

    /// The name a project shows under, kept app-side; no file is rewritten.
    /// Nil, empty or the folder's own name goes back to the folder's. A name
    /// can wait for its folder to be a project (`Library.add`).
    public func setProjectName(_ project: RootPath, to name: String?) throws {
        let name = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let folder = try store.projectRecords().first { $0.rootID == project.root && $0.path == project.path }?.name
        let new = name.isEmpty || name == folder ? nil : name
        let state = try projectNameState(of: project)
        guard new != state.name else { return }
        // The name it's leaving stays an alias; the one it's taking back isn't one now.
        var earlier = state.earlierNames
        if let current = state.name, !earlier.contains(where: { $0.caseInsensitiveCompare(current) == .orderedSame }) {
            earlier.append(current)
        }
        if let new { earlier.removeAll { $0.caseInsensitiveCompare(new) == .orderedSame } }
        try store.setProjectName(project, new)
        try store.setProjectEarlierNames(project, earlier)
        changed.yield(project.root)
    }

    /// A project's name of the user's and its earlier names, as they stand.
    public func projectNameState(of project: RootPath) throws -> ProjectNameState {
        ProjectNameState(name: try store.projectNames()[project], earlierNames: try store.projectEarlierNames()[project] ?? [])
    }

    /// Forget in Project info: that name stops finding the project. Its
    /// folder's name always does, so that's never on the list.
    public func forgetProjectName(_ project: RootPath, _ name: String) throws {
        let earlier = try projectNameState(of: project).earlierNames.filter { $0 != name }
        try store.setProjectEarlierNames(project, earlier)
        changed.yield(project.root)
    }

    /// Puts both back: ⌘Z on a rename, so a name undone was never a name.
    public func restoreProjectName(_ project: RootPath, to state: ProjectNameState) throws {
        try store.setProjectName(project, state.name)
        try store.setProjectEarlierNames(project, state.earlierNames)
        changed.yield(project.root)
    }

    /// Treat as Blog, or Stop Treating as Blog (question 150). App-side; a
    /// root's `.spacecommand.toml` can name blogs too, which this leaves alone.
    public func setBlog(_ folder: RootPath, _ on: Bool) throws {
        try store.setBlog(folder, on)
        // A blog inside a project is a project of its own with the switch on.
        if settings.micrositesAreProjects { try refreshProjects(folder.root, gitChanged: []) }
        changed.yield(folder.root)
    }

    /// Not Now on "notes looks like a blog".
    public func setBlogSuggestionDismissed(_ folder: RootPath, _ dismissed: Bool) throws {
        try store.dismiss(folder, kind: BlogSuggestion.dismissalKind, dismissed: dismissed)
        changed.yield(folder.root)
    }

    /// Not Now on a "Treat as project?" suggestion (or undo it from Hidden).
    public func setSuggestionDismissed(_ folder: RootPath, _ dismissed: Bool) throws {
        try store.dismiss(folder, kind: ProjectSuggestion.dismissalKind, dismissed: dismissed)
        changed.yield(folder.root)
    }

    /// Not Now on "Ignore test folders?".
    public func setTestFoldersDismissed(_ project: RootPath, _ dismissed: Bool) throws {
        try store.dismiss(project, kind: TestFolderSuggestion.dismissalKind, dismissed: dismissed)
        changed.yield(project.root)
    }

    /// Squash Done: finished items roll off now rather than after the
    /// delay, or (false, for ⌘Z) come back. App-side; the files aren't touched.
    public func setSquashed(_ items: [IndexedItem], _ squashed: Bool) throws {
        try store.setSquashed(items.filter(\.item.isDone).map { try Store.anchorKey($0.item.anchor) }, squashed)
        for root in Set(items.map(\.root)) { changed.yield(root) }
    }

    /// Squash Stale: open lines leave Today and Stale until they change.
    /// Open lines as added at those times today, for a Debug snapshot of
    /// Today's New (`--new-lines`).
    public func markSeen(_ lines: [(item: IndexedItem, at: Date)]) throws {
        try store.markSeen(lines.filter { !$0.item.item.isDone }.map { ($0.item.file, Store.ideaKey($0.item.item.anchor), $0.at) })
        for root in Set(lines.map(\.item.root)) { changed.yield(root) }
    }

    /// Done lines as finished at `at`, for a Debug snapshot (`--keep-done`).
    public func markDone(_ items: [IndexedItem], at: Date) throws {
        try store.markDone(items.filter(\.item.isDone).map { try Store.anchorKey($0.item.anchor) }, at: at)
        for root in Set(items.map(\.root)) { changed.yield(root) }
    }

    public func setStaleSquashed(_ items: [IndexedItem], _ squashed: Bool) throws {
        try store.setStaleSquashed(items.filter { !$0.item.isDone }.map { ($0.file, Store.ideaKey($0.item.anchor)) }, squashed)
        for root in Set(items.map(\.root)) { changed.yield(root) }
    }

    /// Points a tag at a project, or (nil) unlinks it.
    public func setTagLink(_ tag: String, to project: RootPath?) throws {
        try store.save(TagLinkRecord(tag: tag.lowercased(), rootID: project?.root, path: project?.path))
        changed.yield(project?.root ?? "")
    }

    /// Back to linking by slug.
    public func clearTagLink(_ tag: String) throws {
        try store.clearTagLink(tag.lowercased())
        changed.yield("")
    }

    public func setTagChoiceDismissed(_ tag: String, _ dismissed: Bool) throws {
        try store.dismiss(RootPath(root: "", path: tag.lowercased()), kind: TagLink.dismissalKind, dismissed: dismissed)
        changed.yield("")
    }

    /// The doc a project's drift is checked on, or nil for its root-level docs.
    public func setDriftDoc(_ project: RootPath, doc: String?) throws {
        try store.setDriftDoc(project, doc: doc)
        changed.yield(project.root)
    }

    public func setHealthCheckHidden(_ check: ProjectHealth.Check, for project: RootPath, _ hidden: Bool) throws {
        try store.setHidden(HiddenHealthKey(project: project, check: check.rawValue), hidden)
        changed.yield(project.root)
    }

    /// Shows a hidden check (or one setup file, "missingSetup:LICENSE") again,
    /// from Settings › Advanced › Hidden, by the key `HiddenItems` lists.
    public func showHealthCheck(_ check: String, for project: RootPath) throws {
        try store.setHidden(HiddenHealthKey(project: project, check: check), false)
        changed.yield(project.root)
    }

    /// Ignore on one missing setup file's row ("No LICENSE"), or undo it.
    public func setSetupFileHidden(_ file: String, for project: RootPath, _ hidden: Bool) throws {
        try store.setHidden(HiddenHealthKey(project: project, check: ProjectHealth.hiddenKey(setupFile: file)), hidden)
        changed.yield(project.root)
    }

    // MARK: Writing

    private var writer: Writer {
        Writer(store: store, roots: live.mapValues(\.context), hooks: writerHooks)
    }

    /// Writes one undoable change (one or more files) through the Writer,
    /// then re-indexes what it wrote. `label` names it for the Undo menu.
    @discardableResult
    public func perform(_ label: String, _ changes: [FileChange]) throws(WriteRefusal) -> WriteReceipt {
        let receipt = try writer.perform(label, changes)
        reindex(receipt.files.map(\.file))
        return receipt
    }

    @discardableResult
    public func perform(_ label: String, _ change: FileChange) throws(WriteRefusal) -> WriteReceipt {
        try perform(label, [change])
    }

    /// A root's symlinked folders and whether each is watched, followed or
    /// neither. A target inside a granted folder is watched already; the
    /// root's `follow` entries mark the ones the user followed, whose
    /// targets were granted for it.
    static func links(in url: URL, folders: [FolderRecord], follow: [String],
                      granted: [(id: RootID, url: URL)]) -> [FolderLink] {
        let followed = Set(follow.map { $0.hasSuffix("/") ? String($0.dropLast()) : $0 })
        return folders.sorted { $0.path < $1.path }.flatMap { folder in
            folder.symlinks.map { name -> FolderLink in
                let path = folder.path.isEmpty ? name : folder.path + "/" + name
                let target = url.appending(path: path).realPath
                let inside = granted.first { target.path == $0.url.path || target.path.hasPrefix($0.url.path + "/") }
                let state: FolderLink.State = switch (followed.contains(path), inside) {
                case (true, let root?): .followed(root.id)
                case (true, nil): .followedNotGranted
                case (false, _?): .watched
                case (false, nil): .notFollowed
                }
                return FolderLink(path: path, target: target, state: state)
            }
        }
    }

    /// The submodules each `.gitmodules` under a root names, root-relative,
    /// leaving out those its `ignore` entries already name.
    static func submodules(in url: URL, folders: [FolderRecord], ignoring ignores: [String]) -> [String] {
        let ignored = Set(ignores.map(IgnoreRules.folder(ofEntry:)))
        return folders.filter { $0.markers.contains(".gitmodules") }.sorted { $0.path < $1.path }.flatMap { folder in
            let file = url.appending(path: folder.path.isEmpty ? ".gitmodules" : folder.path + "/.gitmodules")
            let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
            return GitModules.paths(in: text).map { folder.path.isEmpty ? $0 : folder.path + "/" + $0 }
        }.filter { !ignored.contains($0) }
    }

    /// What ⌘Z would take back, if anything.
    public func lastUndoable() throws(WriteRefusal) -> UndoableChange? {
        try writer.lastUndoable()
    }

    @discardableResult
    public func undo(_ change: Int64) throws(WriteRefusal) -> WriteReceipt {
        let receipt = try writer.undo(change)
        reindex(receipt.files.map(\.file))
        return receipt
    }

    @discardableResult
    public func undoLast() throws(WriteRefusal) -> WriteReceipt {
        guard let last = try writer.lastUndoable() else { throw .nothingToUndo }
        return try undo(last.change)
    }

    /// Writes a crash left half done, for the card under the focus card.
    public func interruptedWrites() throws(WriteRefusal) -> [InterruptedWrite] {
        try writer.interrupted()
    }

    /// Keep File (`restore: false`) or Restore Original.
    public func resolveInterrupted(_ id: Int64, restore: Bool) throws(WriteRefusal) {
        let receipt = try writer.resolve(id, restore: restore)
        reindex(receipt?.files.map(\.file) ?? [])
    }

    /// Reads what was just written, so the index has its hash and the
    /// FSEvents echo of our own write finds nothing new.
    private func reindex(_ files: [RootPath]) {
        for (root, paths) in Dictionary(grouping: files, by: \.root) {
            guard let context = live[root]?.context else { continue }
            apply(paths: Set(paths.map { context.absolute($0.path) }), root: root)
        }
    }

    // MARK: Reading

    /// The paths of a root's files the index holds now, for Settings'
    /// match counts.
    public func paths(in root: RootID) throws -> [String] {
        try store.files(in: root).filter { !$0.value.evicted }.keys.sorted()
    }

    public func snapshot(now: Date = Date()) throws -> IndexSnapshot {
        let grants = try store.grants()
        // An unavailable root inside a live one: the outer root covers its
        // files meanwhile, so its cached rows would show them twice.
        let covered = Set(grants.filter { grant in
            unavailable[grant.rootID] != nil && live.values.contains { $0.context.contains(URL(filePath: grant.path).realPath.path) }
        }.map(\.rootID))
        let files = try store.allFiles().filter { !covered.contains($0.rootID) }
        let folders = try store.allFolders().filter { !covered.contains($0.rootID) }
        let projectRecords = try store.projectRecords().filter { !covered.contains($0.rootID) }
        let projectNames = try store.projectNames()
        let earlierNames = try store.projectEarlierNames()
        var projects = projectRecords.map { record in
            ProjectInfo(ref: RootPath(root: record.rootID, path: record.path),
                        project: Project(name: projectNames[RootPath(root: record.rootID, path: record.path)] ?? record.name, path: record.path,
                                         signals: Set(record.signals.compactMap(Project.Signal.init(rawValue:))), folderName: record.name,
                                         earlierNames: earlierNames[RootPath(root: record.rootID, path: record.path)] ?? []),
                        lastCommit: record.lastCommit, commits: record.commits.map(Date.init(timeIntervalSince1970:)),
                        branch: record.branch, remote: record.remote, localCommits: record.localCommits ?? 0,
                        started: record.started.map(Date.init(timeIntervalSince1970:)))
        }
        let appPromotions = Set(try store.promotions().map { RootPath(root: $0.rootID, path: $0.path) })
        for index in projects.indices where projects[index].project.isPromoted {
            let ref = projects[index].ref
            guard let config = live[ref.root]?.context.config else { continue }
            projects[index].promotedInConfig = config.promote.contains(ref.path)
            projects[index].canStopPromotion = !projects[index].promotedInConfig && appPromotions.contains(ref)
        }
        let refs = projects.map(\.ref)
        // Nested repos: their parent, and whose they are.
        for index in projects.indices {
            let ref = projects[index].ref
            guard let parent = IndexSnapshot.deepest(refs.filter { $0 != ref }, containing: ref) else { continue }
            projects[index].parent = parent
            let parentRemote = projects.first { $0.ref == parent }?.remote
            var ownership = Ownership.infer(remote: projects[index].remote, parentRemote: parentRemote,
                                            localCommits: projects[index].localCommits)
            if let said = settings.ownership[ref], said != ownership.isYours {
                ownership.isYours = said
                ownership.overridden = true
            }
            projects[index].ownership = ownership
        }

        let granted = grants.map { (id: $0.rootID, url: (live[$0.rootID]?.context.url ?? URL(filePath: $0.path)).realPath) }
        var roots = grants.map { grant -> RootInfo in
            let context = live[grant.rootID]?.context
            let ignores = context?.config.ignore ?? []
            let mine = folders.filter { $0.rootID == grant.rootID }
            let links = context.map { Self.links(in: $0.url, folders: mine, follow: $0.config.follow, granted: granted) } ?? []
            return RootInfo(id: grant.rootID, url: context?.url ?? URL(filePath: grant.path),
                            configProblems: context?.config.problems ?? [],
                            hasConfig: context?.configHash != nil,
                            evictedFiles: files.count { $0.rootID == grant.rootID && $0.evicted },
                            skippedSymlinks: links.count { $0.state == .notFollowed || $0.state == .followedNotGranted },
                            unavailable: unavailable[grant.rootID],
                            ignores: ignores,
                            submodules: context.map { Self.submodules(in: $0.url, folders: mine, ignoring: ignores) } ?? [],
                            links: links, givenName: settings.folderNames[grant.rootID])
        }
        for index in roots.indices {
            for link in roots[index].links {
                guard case .followed(let target) = link.state, let at = roots.firstIndex(where: { $0.id == target }) else { continue }
                roots[at].followedFrom = roots[index].url.appending(path: link.path)
            }
        }

        let doneSeen = try store.doneSeen()
        let ideasSeen = try store.ideasSeen()
        // Each file's project once, not each item's (CR-27).
        let finder = IndexSnapshot.ProjectFinder(refs)
        var projectOf: [RootPath: RootPath?] = [:]
        var decoded: [Int64: DecodedItem] = [:]
        let decoder = ItemRecord.databaseJSONDecoder(for: "payload")
        let items = try store.rawItems().compactMap { raw -> IndexedItem? in
            guard !covered.contains(raw.rootID) else { return nil }
            // Decoded again only when its stored bytes changed.
            let entry: DecodedItem
            if let kept = itemCache[raw.id], kept.payload == raw.payload, kept.path == raw.path {
                entry = kept
            } else {
                let item = (try? decoder.decode(StoredItem.self, from: raw.payload))?.item(path: raw.path)
                entry = DecodedItem(payload: raw.payload, path: raw.path, item: item,
                                    anchorKey: try item.flatMap { $0.isDone ? try Store.anchorKey($0.anchor) : nil },
                                    ideaKey: item.map { Store.ideaKey($0.anchor) } ?? "")
            }
            decoded[raw.id] = entry
            guard let item = entry.item else { return nil }
            let seen = entry.anchorKey.flatMap { doneSeen[$0] }
            let file = RootPath(root: raw.rootID, path: raw.path)
            let project: RootPath?
            if let known = projectOf[file] { project = known } else {
                project = finder.deepest(containing: file)
                projectOf[file] = project
            }
            let open = item.isDone ? nil : ideasSeen[file]?[entry.ideaKey]
            let openSince = open.flatMap { $0.onFirstRead ? nil : $0.firstSeen }
            return IndexedItem(root: raw.rootID, item: item,
                               project: project,
                               doneSince: seen?.firstSeen, doneBeforeFirstRead: seen?.onFirstRead ?? false,
                               squashed: seen?.squashed ?? false,
                               ideaSince: item.kind == .idea ? openSince : nil, openSince: openSince,
                               seenSince: open?.firstSeen, staleSquashed: open?.staleSquashed ?? false)
        }
        itemCache = decoded

        var plans: [RootPath: Plan] = [:]
        for file in files {
            guard let phases = file.plan else { continue }
            plans[file.rootPath] = Plan(phases: phases.map { Plan.Phase(name: $0.name, line: $0.line, done: $0.done, total: $0.total) })
        }

        let overrides = try store.tagLinks()
        var tagLinks: [String: TagLink] = [:]
        for tag in Set(items.flatMap(\.item.categoryTags)) {
            tagLinks[tag] = TagLink.resolve(tag: tag, projects: projects, override: overrides[tag])
        }

        let dismissed = try store.dismissedSuggestions()
        let dismissedFolders = Set(dismissed.filter { $0.kind == ProjectSuggestion.dismissalKind }
            .map { RootPath(root: $0.rootID, path: $0.path) })
        var suggestions: [ProjectSuggestion] = []
        var nestedByRoot: [RootID: [String: String]] = [:]
        var fixtureSites: [RootPath] = []
        for grant in grants {
            let rootFolders = folders.filter { $0.rootID == grant.rootID }
            let promoted = Set(live[grant.rootID]?.context.config.promote ?? [])
                .union(try store.promotions().filter { $0.rootID == grant.rootID }.map(\.path))
            let detected = ProjectDetector.detect(folders: rootFolders, promoted: promoted,
                                                  rootName: URL(filePath: grant.path).lastPathComponent,
                                                  microsites: settings.micrositesAreProjects,
                                                  notSites: live[grant.rootID].map { notSites($0.context) } ?? settings.notSites,
                                                  sites: otherSites(grant.rootID, folders: rootFolders))
            let nested = detected.nested
            // Fixture sites stay sites inside their project, for Posts.
            nestedByRoot[grant.rootID] = nested.merging(detected.fixtures) { first, _ in first }
            fixtureSites += detected.fixtures.keys.map { RootPath(root: grant.rootID, path: $0) }
            suggestions += ProjectDetector.suggestions(
                root: grant.rootID, folders: rootFolders,
                files: files.filter { $0.rootID == grant.rootID }, projects: refs, nested: nested)
        }
        let notNow = suggestions.filter { dismissedFolders.contains($0.folder) }
        suggestions.removeAll { dismissedFolders.contains($0.folder) }

        let driftDocs = try store.driftDocs()
        let hidden = try store.hiddenHealth()
        let folderByRef = Dictionary(uniqueKeysWithValues: folders.map { (RootPath(root: $0.rootID, path: $0.path), $0) })
        var filesByProject: [RootPath: [FileRecord]] = [:]
        for file in files {
            if let project = finder.deepest(containing: file.rootPath) {
                filesByProject[project, default: []].append(file)
            }
        }
        var health: [RootPath: ProjectHealth] = [:]
        for project in projects {
            // Someone else's repo gets no health checks: nothing to maintain.
            let hiddenChecks = project.isYours ? Set(hidden.filter { $0.project == project.ref }.map(\.check))
                                               : Set(ProjectHealth.Check.allCases.map(\.rawValue))
            health[project.ref] = HealthCheck.evaluate(
                project: project, folder: folderByRef[project.ref], files: filesByProject[project.ref] ?? [],
                driftDoc: driftDocs[project.ref], hidden: hiddenChecks, settings: settings, now: now)
        }

        var snapshot = IndexSnapshot(
            roots: roots, projects: projects,
            vaults: folders.filter { $0.markers.contains(".obsidian") }.map { RootPath(root: $0.rootID, path: $0.path) },
            items: items, plans: plans, tagLinks: tagLinks, suggestions: suggestions, health: health)
        let itemFiles = Set(items.map(\.file))
        for file in files where itemFiles.contains(file.rootPath) {
            snapshot.changed[file.rootPath] = Date(timeIntervalSince1970: file.mtime)
        }
        snapshot.mentions = Mention.gather(items)
        for file in files {
            if let line = file.focusLine { snapshot.focusFiles[file.rootPath] = line }
            if let headings = file.headings { snapshot.headings[file.rootPath] = headings }
        }
        for file in files where Writing.isMarkdown(file.path) {
            snapshot.notes[file.rootID, default: []].append(file.path)
            snapshot.markdown.append(MarkdownFile(file: file.rootPath, modified: Date(timeIntervalSince1970: file.mtime), facts: file.note))
        }
        snapshot.dismissedTagChoices = Set(dismissed.filter { $0.kind == TagLink.dismissalKind }.map(\.path))
        let dismissedTests = Set(dismissed.filter { $0.kind == TestFolderSuggestion.dismissalKind }
            .map { RootPath(root: $0.rootID, path: $0.path) })
        for project in projects where !dismissedTests.contains(project.ref) {
            if let found = TestFolderSuggestion.find(project: project.ref, items: snapshot.items(in: project.ref).located) {
                snapshot.testFolders.append(found)
            }
        }
        // What the user put away, for Settings › Advanced › Hidden.
        let known = Set(projects.map(\.ref))
        snapshot.hidden = HiddenItems(
            suggestions: notNow,
            healthChecks: hidden.filter { known.contains($0.project) }.map { ($0.project, $0.check) }
                .sorted { ($0.0, $0.1) < ($1.0, $1.1) },
            unlinkedTags: tagLinks.filter { $0.value == .unlinked }.map(\.key).sorted(),
            tagChoices: snapshot.dismissedTagChoices.filter { if case .ambiguous? = tagLinks[$0] { true } else { false } }.sorted(),
            testFolders: projects.map(\.ref).filter { dismissedTests.contains($0) }.sorted(),
            fixtureSites: fixtureSites.sorted())
        // Sites that are projects, then Hugo sites nested inside one.
        // A site that's a nested repo is named as its scope in Tasks is,
        // and a site inside one by that name, so it sorts under it.
        let byRef = Dictionary(projects.map { ($0.ref, $0) }, uniquingKeysWith: { first, _ in first })
        func name(_ ref: RootPath) -> String? {
            guard let project = byRef[ref] else { return nil }
            guard let parent = project.parent, let outer = byRef[parent] else { return project.project.name }
            return ProjectInfo.nestedName(project.project.name, at: ref.path, in: outer.project.name, at: parent.path)
        }
        var sites = projects.filter(\.project.isHugoSite).map { project in
            (project.ref, name(project.ref) ?? project.project.name, RootPath?.none)
        }
        for grant in grants {
            let markers = ProjectDetector.markersByFolder(folders.filter { $0.rootID == grant.rootID })
            for (path, outer) in nestedByRoot[grant.rootID] ?? [:]
            where ProjectDetector.signals(of: path, in: markers).contains(.hugo) {
                let outerRef = RootPath(root: grant.rootID, path: outer)
                let outerName = name(outerRef) ?? (grant.path as NSString).lastPathComponent
                sites.append((RootPath(root: grant.rootID, path: path),
                              ProjectInfo.nestedName((path as NSString).lastPathComponent, at: path,
                                                     in: outerName, at: outer), outerRef))
            }
        }
        for (ref, name, outer) in sites.sorted(by: { $0.0 < $1.0 }) {
            guard let context = live[ref.root]?.context else { continue }
            let (config, file) = PostIndex.config(site: context.url.appending(path: ref.path))
            snapshot.sites.append(PostIndex.site(ref, name: name, nestedIn: outer, config: config, configFile: file,
                                                 noteField: settings.draftNoteFields[ref] ?? PostFacts.defaultNoteField,
                                                 files: files, absolute: context.absolute))
        }
        // Jekyll and Hexo sites, by their own files (0.158.0); one inside a
        // Hugo site is that site's business.
        let projectRefsForSites = projects.map(\.ref)
        for grant in grants {
            guard let context = live[grant.rootID]?.context else { continue }
            let markers = ProjectDetector.markersByFolder(folders.filter { $0.rootID == grant.rootID })
            let found = StaticSiteIndex.find(markers: markers) { path in
                SiteFiles.read(context.url.appending(path: path)).flatMap(FileText.decode)
            }
            for (path, system) in found {
                let ref = RootPath(root: grant.rootID, path: path)
                guard !snapshot.sites.contains(where: { $0.ref.contains(ref) }) else { continue }
                let outer = IndexSnapshot.deepest(projectRefsForSites.filter { $0 != ref }, containing: ref)
                let folderName = path.isEmpty ? (grant.path as NSString).lastPathComponent : (path as NSString).lastPathComponent
                let own = name(ref)
                let title = own ?? outer.map { ProjectInfo.nestedName(folderName, at: path, in: name($0) ?? folderName, at: $0.path) } ?? folderName
                let (config, file) = StaticSiteIndex.config(at: context.url.appending(path: path), system: system)
                snapshot.sites.append(StaticSiteIndex.site(ref, name: title, nestedIn: own == nil ? outer : nil, system: system,
                                                           config: config, configFile: file,
                                                           noteField: settings.draftNoteFields[ref] ?? PostFacts.defaultNoteField,
                                                           files: files))
            }
        }
        // Eleventy sites (0.160.0): each blog folder in the input folder that
        // its data file tags `posts`, else its one folder of dated posts; with
        // several, each is offered as a blog is (question 10).
        var eleventyRoots: [EleventyIndex.Root] = []
        for grant in grants {
            guard let context = live[grant.rootID]?.context else { continue }
            let read = { (path: String) in SiteFiles.read(context.url.appending(path: path)) }
            let markers = ProjectDetector.markersByFolder(folders.filter { $0.rootID == grant.rootID })
            for root in EleventyIndex.roots(markers: markers, root: grant.rootID, read: read)
            where !snapshot.sites.contains(where: { $0.ref.contains(root.ref) || root.ref.contains($0.ref) }) {
                eleventyRoots.append(root)
                let blogs = EleventyIndex.blogs(root, files: files, read: read)
                let own = name(root.ref)
                let outer = IndexSnapshot.deepest(projectRefsForSites.filter { $0 != root.ref }, containing: root.ref)
                let folderName = root.ref.path.isEmpty ? (grant.path as NSString).lastPathComponent : (root.ref.path as NSString).lastPathComponent
                let siteName = own ?? outer.map { ProjectInfo.nestedName(folderName, at: root.ref.path, in: name($0) ?? folderName, at: $0.path) } ?? folderName
                for blog in blogs {
                    let ref = RootPath(root: grant.rootID, path: blog)
                    // One blog takes the site's name; several, each its folder's too.
                    let title = blogs.count == 1 ? siteName
                        : ProjectInfo.nestedName((blog as NSString).lastPathComponent, at: blog, in: siteName, at: root.ref.path)
                    snapshot.sites.append(EleventyIndex.site(ref, in: root, name: title, nestedIn: own == nil ? outer : nil,
                                                             chosen: false, files: files))
                }
            }
        }
        // Astro sites (0.161.0): one content collection of Markdown or MDX is
        // the blog; with several, each is offered, as a blog is (question 10).
        var astroRoots: [AstroIndex.Root] = []
        var astroOffers: [BlogSuggestion] = []
        for grant in grants {
            guard let context = live[grant.rootID]?.context else { continue }
            let read = { (path: String) in SiteFiles.read(context.url.appending(path: path)) }
            let markers = ProjectDetector.markersByFolder(folders.filter { $0.rootID == grant.rootID })
            for root in AstroIndex.roots(markers: markers, root: grant.rootID, files: files, read: read)
            where !snapshot.sites.contains(where: { $0.ref.contains(root.ref) || root.ref.contains($0.ref) }) {
                astroRoots.append(root)
                let own = name(root.ref)
                let outer = IndexSnapshot.deepest(projectRefsForSites.filter { $0 != root.ref }, containing: root.ref)
                let folderName = root.ref.path.isEmpty ? (grant.path as NSString).lastPathComponent : (root.ref.path as NSString).lastPathComponent
                let siteName = own ?? outer.map { ProjectInfo.nestedName(folderName, at: root.ref.path, in: name($0) ?? folderName, at: $0.path) } ?? folderName
                guard root.collections.count == 1, let only = root.collections.first else {
                    astroOffers += root.collections.map { BlogSuggestion(folder: RootPath(root: grant.rootID, path: $0.folder), posts: $0.posts, dated: $0.dated, astro: true) }
                    continue
                }
                snapshot.sites.append(AstroIndex.site(RootPath(root: grant.rootID, path: only.folder), in: root, name: siteName,
                                                      nestedIn: own == nil ? outer : nil, chosen: false, files: files, read: read))
            }
        }
        // Plain Markdown blogs (question 150): those you made one, or a root's
        // `.spacecommand.toml` names, each a site of its own; the rest of the
        // folders that look like one are offered.
        snapshot.configBlogs = Set(grants.flatMap { grant in
            (live[grant.rootID]?.context.config.blogs ?? []).map {
                RootPath(root: grant.rootID, path: $0.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
            }
        })
        let chosenBlogs = Set((try? store.blogs()) ?? []).union(snapshot.configBlogs)
        let hugoSites = snapshot.sites.map(\.ref)
        let projectRefs = projects.map(\.ref)
        for blog in chosenBlogs.sorted() where live[blog.root] != nil && !hugoSites.contains(where: { $0.contains(blog) }) {
            let outer = IndexSnapshot.deepest(projectRefs.filter { $0 != blog }, containing: blog)
            let own = name(blog)
            let folderName = blog.path.isEmpty ? (grants.first { $0.rootID == blog.root }.map { ($0.path as NSString).lastPathComponent } ?? "")
                : (blog.path as NSString).lastPathComponent
            let title = own ?? outer.map { ProjectInfo.nestedName(folderName, at: blog.path, in: name($0) ?? folderName, at: $0.path) } ?? folderName
            // A collection of an Astro site you made a blog is that site's.
            if let root = astroRoots.first(where: { $0.ref.contains(blog) }), let context = live[blog.root]?.context {
                snapshot.sites.append(AstroIndex.site(blog, in: root, name: title, nestedIn: own == nil ? outer : nil, chosen: true,
                                                      files: files, read: { SiteFiles.read(context.url.appending(path: $0)) }))
                continue
            }
            // A folder of an Eleventy site you made a blog is that site's.
            if let root = eleventyRoots.first(where: { $0.ref.contains(blog) }) {
                snapshot.sites.append(EleventyIndex.site(blog, in: root, name: title, nestedIn: own == nil ? outer : nil,
                                                         chosen: true, files: files))
                continue
            }
            snapshot.sites.append(BlogIndex.site(blog, name: title, nestedIn: own == nil ? outer : nil, files: files))
        }
        let dismissedBlogs = Set(dismissed.filter { $0.kind == BlogSuggestion.dismissalKind }.map { RootPath(root: $0.rootID, path: $0.path) })
        for grant in grants {
            let astro = astroOffers.filter { $0.folder.root == grant.rootID }
            let general = BlogIndex.candidates(files, root: grant.rootID, sites: hugoSites)
                .filter { found in !astro.contains { $0.folder == found.folder } }
            for found in (astro + general).sorted(by: { $0.folder < $1.folder }) where !chosenBlogs.contains(found.folder) {
                if dismissedBlogs.contains(found.folder) { snapshot.hidden.blogSuggestions.append(found) } else { snapshot.blogSuggestions.append(found) }
            }
        }
        // Off the main thread, so the lists and a search's first keystroke find them ready.
        snapshot.warm()
        return snapshot
    }
}
