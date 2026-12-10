import Foundation
import SpaceCommandCore

/// A root as the scanner sees it: where it is, and how it's configured.
struct RootContext: Sendable {
    var id: RootID
    /// The real path (symlinks resolved), which is what FSEvents reports.
    var url: URL
    var config: RootConfig
    var configHash: Data?
    /// Other granted roots inside this one, root-relative. Each is indexed
    /// once, as its own root, so this one skips them (docs/design/settings.md,
    /// Adding folders).
    var nested: [String] = []
    /// Where its `.spacecommand.toml` is read and written, when that isn't
    /// in the folder: a test run's own (`--config-dir`), so it never reads
    /// or changes the real one.
    var configFile: String?

    var path: String { url.path }

    /// The file that stands for `folder`'s `.spacecommand.toml` in a
    /// directory of them, named by the folder's real path.
    static func configFile(for folder: URL, in directory: URL) -> URL {
        let name = folder.realPath.path.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? folder.lastPathComponent
        return directory.appending(path: name + ".toml")
    }

    /// What a saved event ID was recorded against: the config, and which
    /// folders are left to nested roots. When it differs, the root is walked.
    /// Its path is part of it: a folder renamed or moved while the app was
    /// closed has its bookmark follow it, but FSEvents' history is for the
    /// old path, so it's walked.
    var walkKey: Data? {
        FileText.sha256((configHash ?? Data()) + Data(nested.joined(separator: "\n").utf8) + Data(RootScanner.markersRevision.utf8)
                        + Data(path.utf8))
    }

    /// Reads the root's `.spacecommand.toml`, if it has one. `others` are
    /// the real paths of the other granted roots.
    static func load(id: RootID, url: URL, others: [String] = [], configDirectory: URL? = nil) -> RootContext {
        let real = url.realPath
        var context = RootContext(id: id, url: real, config: RootConfig(), configHash: nil)
        context.nested = others.compactMap { context.relative($0) }.filter { !$0.isEmpty }.sorted()
        context.configFile = configDirectory.map { configFile(for: real, in: $0).path }
        let configURL = URL(filePath: context.absolute(RootScanner.configName))
        guard let data = try? Data(contentsOf: configURL), let text = FileText.decode(data) else { return context }
        context.config = RootConfig(toml: text)
        context.configHash = FileText.sha256(data)
        return context
    }

    /// True when `relative` is a nested root or inside one.
    func isNested(_ relative: String) -> Bool {
        nested.contains { relative == $0 || relative.hasPrefix($0 + "/") }
    }

    /// True when `absolute` is this root or somewhere inside it.
    func contains(_ absolute: String) -> Bool {
        relative(absolute) != nil
    }

    func absolute(_ relative: String) -> String {
        if relative == RootScanner.configName, let configFile { return configFile }
        return relative.isEmpty ? path : path + "/" + relative
    }

    /// The root-relative path for an absolute one, or nil if it's outside.
    func relative(_ absolute: String) -> String? {
        if absolute == configFile { return RootScanner.configName }
        if absolute == path { return "" }
        guard absolute.hasPrefix(path + "/") else { return nil }
        return String(absolute.dropFirst(path.count + 1))
    }
}

/// What a scan changed, for the steps after it.
struct ScanReport: Sendable {
    /// Files whose items were re-read (or dropped).
    var changedFiles = 0
    /// Folders whose `.git` internals changed (commits, branch switches).
    var gitChanged: Set<String> = []
    /// What projects are made from may have changed: a folder came, went or
    /// changed its markers, or a config a site is detected by was edited.
    /// Without it, nor `gitChanged`, the root's projects stay as they are
    /// (CR-26): an edit to a note or a `PLAN.md` changes none of them.
    var projectsMayChange = false
    /// The batch can't be applied path by path: walk the whole root.
    /// `reparse` when the config changed, since every file may read differently.
    var needsFullWalk: (reparse: Bool, reason: String)?
}

/// Reads the disk into the store: prune, stat check, hash, parse, upsert.
/// Scanning never writes to the user's files.
struct RootScanner {
    let store: Store
    let settings: IndexSettings
    var progress: ScanProgress?

    /// Text types the scanner reads, beyond any a custom format names.
    /// `mdx` since 0.161.0, for Astro's posts.
    static let textExtensions: Set<String> = ["md", "markdown", "mdx", "txt"]

    func indexable(_ path: String, _ root: RootContext) -> Bool {
        let ext = (path as NSString).pathExtension.lowercased()
        return Self.textExtensions.contains(ext) || root.config.tasks.contains { $0.glob.matches(path) }
    }

    func baseRules(_ root: RootContext) -> IgnoreRules {
        IgnoreRules(global: settings.globalIgnores, root: root.config.ignore)
    }

    // MARK: Full walk

    /// A folder that's there but can't be listed: the root renamed,
    /// ejected or unreadable. A walk stops rather than reading it as empty,
    /// which would forget every file under it, and their history with them.
    struct Unlistable: Error, Equatable {
        var path: String
    }

    /// Walks `folder` (the whole root by default) and everything under it,
    /// then forgets what it didn't see there. Throws `Unlistable` when the
    /// root can't be listed, or `folder` is there but can't be; a folder
    /// further in that can't be listed keeps what was known under it.
    @discardableResult
    func walk(_ root: RootContext, under folder: String = "", reparse: Bool = false) throws -> ScanReport {
        let manager = FileManager.default
        guard (try? manager.contentsOfDirectory(atPath: root.absolute(""))) != nil else {
            throw Unlistable(path: root.absolute(""))
        }
        if !folder.isEmpty, FileStat(path: root.absolute(folder)) != nil,
           (try? manager.contentsOfDirectory(atPath: root.absolute(folder))) == nil {
            throw Unlistable(path: root.absolute(folder))
        }
        var report = ScanReport()
        var rules = folder.isEmpty ? baseRules(root) : rulesAbove(folder, root)
        let known = try store.files(in: root.id, under: folder)
        var seenFiles: Set<String> = []
        var seenFolders: Set<String> = []
        var pending = [folder]

        while let current = pending.popLast() {
            guard let names = try? manager.contentsOfDirectory(atPath: root.absolute(current)) else {
                // Unreadable now (permissions, an evicted folder): what was
                // known under it stays until it can be read.
                if current != folder, FileStat(path: root.absolute(current)) != nil {
                    let scope = RootPath(root: root.id, path: current)
                    seenFolders.insert(current)
                    seenFiles.formUnion(known.keys.filter { scope.contains(RootPath(root: root.id, path: $0)) })
                    seenFolders.formUnion(try store.folders(in: root.id).map(\.path)
                        .filter { scope.contains(RootPath(root: root.id, path: $0)) })
                }
                continue
            }
            // One commit per folder, not one per file.
            try store.batch {
                seenFolders.insert(current)
                if settings.honourGitignore, names.contains(".gitignore"),
                   let text = read(root.absolute(join(current, ".gitignore"))) {
                    rules.addGitignore(text, base: current)
                }
                if !current.isEmpty, names.contains(Self.configName) { addProjectIgnores(in: current, to: &rules, root) }
                try store.save(folderRecord(current, names: names, root: root, rules: rules))
                progress?.read(folder: names, files: names.count)

                for name in names.sorted().reversed() {
                    let child = join(current, name)
                    guard let stat = FileStat(path: root.absolute(child)) else { continue }
                    switch stat.kind {
                    case .directory:
                        if !rules.ignores(child, isDirectory: true), !root.isNested(child) { pending.append(child) }
                    case .file:
                        guard !rules.ignores(child, isDirectory: false), indexable(child, root) else { continue }
                        seenFiles.insert(child)
                        if try process(child, stat: stat, existing: known[child], root: root, reparse: reparse) {
                            report.changedFiles += 1
                        }
                    case .symlink, .other:
                        continue
                    }
                }
            }
        }
        report.changedFiles += try store.forgetUnseen(root.id, under: folder, files: seenFiles, folders: seenFolders)
        return report
    }

    // MARK: Changed ignores

    /// After the root's own `ignore` entries change (and nothing that reads
    /// files differently): forgets what's newly ignored without touching the
    /// disk, and walks only what's newly let back in, rather than the whole
    /// root. Returns how many files came or went.
    @discardableResult
    func updateIgnores(from old: RootContext, to new: RootContext) throws -> Int {
        let (before, after) = (baseRules(old), baseRules(new))
        let filesBefore = try store.fileCount(in: new.id)
        let folders = try store.folders(in: new.id).map(\.path)

        // Newly ignored: the topmost folders and files under no such folder.
        // The root's own rules win over every .gitignore, so they decide alone.
        var dropped: [String] = []
        func under(_ path: String) -> Bool { dropped.contains { path == $0 || path.hasPrefix($0 + "/") } }
        for folder in folders.sorted() where !folder.isEmpty && !under(folder)
            && after.ignoresAnywhere(folder, isDirectory: true) {
            dropped.append(folder)
        }
        for file in try store.files(in: new.id).keys.sorted() where !under(file)
            && after.ignoresAnywhere(file, isDirectory: false) {
            dropped.append(file)
        }
        for path in dropped { try store.forget(new.id, under: path) }
        var touched = Set(dropped.map { parentFolder($0) })

        // Newly let in: entries of the folders still indexed that the old
        // rules ignored and the new ones don't. Only when an entry went.
        if !Set(old.config.ignore).subtracting(new.config.ignore).isEmpty {
            for folder in try store.folders(in: new.id).map(\.path) {
                guard let names = try? FileManager.default.contentsOfDirectory(atPath: new.absolute(folder)) else { continue }
                var rules: IgnoreRules?
                for name in names {
                    let child = join(folder, name)
                    guard !new.isNested(child),
                          before.ignores(child, isDirectory: true) || before.ignores(child, isDirectory: false),
                          let stat = FileStat(path: new.absolute(child)) else { continue }
                    let isDirectory = stat.kind == .directory
                    guard before.ignores(child, isDirectory: isDirectory), !after.ignores(child, isDirectory: isDirectory) else { continue }
                    if rules == nil { rules = rulesAbove(folder, new, including: true) }
                    guard rules?.ignores(child, isDirectory: isDirectory) == false else { continue }
                    switch stat.kind {
                    case .directory:
                        try walk(new, under: child)
                    case .file where indexable(child, new):
                        _ = try process(child, stat: stat, existing: nil, root: new, reparse: false)
                    default:
                        continue
                    }
                    touched.insert(folder)
                }
            }
        }

        // Their folders' symlinks leave out ignored ones.
        for folder in touched {
            guard let names = try? FileManager.default.contentsOfDirectory(atPath: new.absolute(folder)) else { continue }
            try store.save(folderRecord(folder, names: names, root: new, rules: rulesAbove(folder, new, including: true)))
        }
        return abs(try store.fileCount(in: new.id) - filesBefore) + dropped.count
    }

    private func parentFolder(_ path: String) -> String {
        path.split(separator: "/").dropLast().joined(separator: "/")
    }

    // MARK: Event paths

    /// A linked worktree commits into its main repo's
    /// `.git/worktrees/<name>/`, whose `gitdir` file names the worktree's
    /// own `.git`: the change is that worktree's, when it's in this root.
    static func worktree(changedBy inside: ArraySlice<String>, gitDir: String, root: RootContext) -> String? {
        guard inside.first == "worktrees", inside.count >= 2 else { return nil }
        let name = inside[inside.index(after: inside.startIndex)]
        guard let text = try? String(contentsOfFile: gitDir + "/worktrees/" + name + "/gitdir", encoding: .utf8) else { return nil }
        let dotGit = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard dotGit.hasSuffix("/.git") else { return nil }
        let folder = URL(filePath: String(dotGit.dropLast(5))).realPath.path
        return root.relative(folder).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// A submodule commits into its parent's `.git/modules/<name>/`, not
    /// its own folder, so a change there is the submodule's at `<name>`
    /// (the name is the path unless `.gitmodules` says otherwise). The name
    /// may have slashes, so every leading run of it is a candidate; one
    /// that isn't a project is never looked up. A nested submodule's
    /// `modules/` levels are dropped: `a/modules/b` is `a/b`.
    static func submodules(changedBy inside: ArraySlice<String>, in project: String) -> Set<String> {
        guard inside.first == "modules" else { return [] }
        var candidates: Set<String> = []
        var path: [String] = project.isEmpty ? [] : [project]
        for part in inside.dropFirst() where part != "modules" {
            path.append(part)
            candidates.insert(path.joined(separator: "/"))
        }
        return candidates
    }

    /// Applies a batch of changed paths (absolute) from the watcher. Each
    /// one is stat-checked against the index, since event flags are hints.
    func apply(_ paths: Set<String>, root: RootContext) throws -> ScanReport {
        // One commit for the batch of events.
        try store.batch { try applying(paths, root: root) }
    }

    private func applying(_ paths: Set<String>, root: RootContext) throws -> ScanReport {
        var report = ScanReport()
        var touchedFolders: Set<String> = []
        var rulesCache: [String: IgnoreRules] = [:]
        func rules(for folder: String) -> IgnoreRules {
            if let cached = rulesCache[folder] { return cached }
            let built = rulesAbove(folder, root, including: true)
            rulesCache[folder] = built
            return built
        }

        for absolute in paths.sorted() {
            guard let relative = root.relative(absolute), !relative.isEmpty, !root.isNested(relative) else { continue }
            let parts = relative.split(separator: "/").map(String.init)
            if let git = parts.firstIndex(of: ".git") {
                let project = parts[..<git].joined(separator: "/")
                report.gitChanged.insert(project)
                report.gitChanged.formUnion(Self.submodules(changedBy: parts[(git + 1)...], in: project))
                if let linked = Self.worktree(changedBy: parts[(git + 1)...], gitDir: root.absolute(join(project, ".git")), root: root) {
                    report.gitChanged.insert(linked)
                }
                if git == parts.count - 1 { touchedFolders.insert(project) }
                continue
            }
            let parent = parts.dropLast().joined(separator: "/")
            let name = parts.last ?? relative
            if relative == ".spacecommand.toml" {
                // A test run's config is kept elsewhere: the folder's own is just a file.
                if root.configFile != nil, absolute != root.configFile { continue }
                report.needsFullWalk = (true, "the root's .spacecommand.toml changed")
                return report
            }
            if name == Self.configName {
                // A nested project's own ignores: everything under it may change.
                report.needsFullWalk = (false, "\(relative) changed")
                return report
            }
            if name == ".gitignore", settings.honourGitignore {
                report.needsFullWalk = (false, "\(relative) changed")
                return report
            }
            touchedFolders.insert(parent)

            guard let stat = FileStat(path: absolute) else {
                if try store.file(root.id, relative) != nil {
                    report.changedFiles += 1
                    if Self.isMarker(name) { report.projectsMayChange = true }
                } else {
                    // Not a file we had: a folder, maybe.
                    report.projectsMayChange = true
                }
                try store.forget(root.id, under: relative)
                continue
            }
            let ignored = rules(for: parent).ignoresAnywhere(relative, isDirectory: stat.kind == .directory)
            switch stat.kind {
            case .directory:
                report.projectsMayChange = true
                if ignored {
                    try store.forget(root.id, under: relative)
                } else {
                    let walked = try walk(root, under: relative)
                    report.changedFiles += walked.changedFiles
                }
            case .file:
                // A site's config is read for what it says, not only that it's there.
                if Self.exactMarkers.contains(name) { report.projectsMayChange = true }
                let existing = try store.file(root.id, relative)
                if ignored || !indexable(relative, root) {
                    if existing != nil {
                        try store.forget(root.id, under: relative)
                        report.changedFiles += 1
                    }
                } else if try process(relative, stat: stat, existing: existing, root: root, reparse: false) {
                    report.changedFiles += 1
                }
            case .symlink, .other:
                report.projectsMayChange = true
                try store.forget(root.id, under: relative)
            }
        }

        for folder in touchedFolders {
            let absolute = root.absolute(folder)
            guard let names = try? FileManager.default.contentsOfDirectory(atPath: absolute) else { continue }
            if !folder.isEmpty, rules(for: folder).ignoresAnywhere(folder, isDirectory: true) { continue }
            let record = folderRecord(folder, names: names, root: root, rules: rules(for: folder))
            if try store.folder(root.id, folder) != record {
                report.projectsMayChange = true
                try store.save(record)
            }
        }
        return report
    }

    // MARK: One file

    /// Brings one file's row up to date. Returns true when its items changed.
    /// Text files larger than this aren't read: a log or a data dump, not
    /// notes, and reading and parsing one would stall the scan.
    static let largestFile: Int64 = 10 * 1024 * 1024

    func process(_ path: String, stat: FileStat, existing: FileRecord?, root: RootContext, reparse: Bool) throws -> Bool {
        if stat.size > Self.largestFile {
            if existing != nil { try store.forget(root.id, under: path) }
            return existing != nil
        }
        if stat.isDataless {
            // Evicted: never read (that would download it). Items read before
            // eviction stay, since the text didn't change by being evicted.
            if let existing, existing.evicted { return false }
            var record = existing ?? FileRecord(rootID: root.id, path: path, inode: 0, mtime: 0, size: 0, hash: nil,
                                                evicted: true, shape: nil, reviewedKey: nil, reviewedDay: nil,
                                                declaresProject: false, plan: nil)
            record.evicted = true
            record.inode = Int64(bitPattern: stat.inode)
            record.mtime = stat.mtime
            record.size = stat.size
            try store.save(record, items: existing == nil ? [] : nil)
            return existing == nil
        }
        if let existing, !reparse, !existing.evicted, existing.inode == Int64(bitPattern: stat.inode),
           existing.mtime == stat.mtime, existing.size == stat.size {
            return false
        }
        guard let data = try? Data(contentsOf: root.url.appending(path: path)) else { return false }
        let hash = FileText.sha256(data)
        if var existing, !reparse, !existing.evicted, existing.hash == hash {
            existing.inode = Int64(bitPattern: stat.inode)
            existing.mtime = stat.mtime
            existing.size = stat.size
            try store.save(existing, items: nil)
            return false
        }
        guard let text = FileText.decode(data) else {
            if existing != nil { try store.forget(root.id, under: path) }
            return existing != nil
        }
        var parsed = DocumentParser.parse(text, path: path, formats: root.config.tasks, off: settings.wellKnownOff)
        if TaskFormat.isChangelog(path, custom: root.config.tasks), !settings.readsChangelog(RootPath(root: root.id, path: path)) {
            parsed.items = []
        }
        // Saved references are notes to look up, not tasks.
        if settings.isReferenceFile(path) { parsed.items = [] }
        let reviewedKey = ["reviewed", "updated"].first { parsed.frontMatter?.day($0) != nil }
        let reviewedDay = reviewedKey.flatMap { parsed.frontMatter?.day($0) }.map { day in
            String(format: "%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0)
        }
        var post = parsed.frontMatter.flatMap(PostFacts.init)
        if parsed.titleFocus { post?.titleFocus = true }
        let record = FileRecord(
            rootID: root.id, path: path, inode: Int64(bitPattern: stat.inode), mtime: stat.mtime, size: stat.size,
            hash: hash, evicted: false, shape: parsed.shape.rawValue,
            reviewedKey: reviewedKey, reviewedDay: reviewedDay,
            declaresProject: parsed.frontMatter?["project"] != nil,
            plan: parsed.plan.map { $0.phases.map { PlanPhaseRecord(name: $0.name, line: $0.line, done: $0.done, total: $0.total) } },
            post: post, focusLine: parsed.focusLine,
            headings: parsed.items.isEmpty || parsed.headings.isEmpty ? nil : parsed.headings,
            note: Writing.isMarkdown(path) ? parsed.note : nil)
        try store.save(record, items: parsed.items)
        return true
    }

    // MARK: Folders

    /// Entries that matter for projects, health and opening files.
    static let exactMarkers: Set<String> = [
        ".git", ".obsidian", ".gitmodules", ".vscode", ".idea", "Package.swift",
        "content", "archetypes", "themes",
        "hugo.toml", "hugo.yaml", "hugo.yml", "hugo.json",
        "config.toml", "config.yaml", "config.yml", "config.json",
        // Jekyll and Hexo (0.158.0): their config, posts and drafts folders, and Hexo's package.
        "_config.yml", "_config.yaml", "_config.toml", "_posts", "_drafts", "package.json", "scaffolds",
        // Eleventy's config (0.160.0).
        "eleventy.config.js", "eleventy.config.mjs", "eleventy.config.cjs", ".eleventy.js",
        // Astro's (0.161.0).
        "astro.config.mjs", "astro.config.ts", "astro.config.js", "astro.config.mts",
    ]

    /// Bumped when what's recorded about folders changes, so each root
    /// walks once to record it (0.158.0: Jekyll's and Hexo's markers; 0.160.0: Eleventy's; 0.161.0: Astro's, and .mdx files).
    static let markersRevision = "markers-4"

    static func isMarker(_ name: String) -> Bool {
        if exactMarkers.contains(name) { return true }
        if name.hasSuffix(".xcodeproj") || name.hasSuffix(".xcworkspace") { return true }
        if name.caseInsensitiveCompare("PLAN.md") == .orderedSame { return true }
        let base = (name.split(separator: ".").first.map(String.init) ?? name).uppercased()
        return Health.conventionalFiles.contains(base)
    }

    /// `01 Opening.md`, `Chapter 3.md`, `ch2-draft.txt`.
    static func isChapterFile(_ name: String) -> Bool {
        let ext = (name as NSString).pathExtension.lowercased()
        guard ext == "md" || ext == "txt" else { return false }
        return name.lowercased().prefixMatch(of: /(?:chapter|ch\.?|part)?\s*\d{1,3}\b/) != nil
    }

    func folderRecord(_ folder: String, names: [String], root: RootContext, rules: IgnoreRules) -> FolderRecord {
        let links = names.filter { name in
            let child = join(folder, name)
            let absolute = root.absolute(child)
            return FileStat(path: absolute)?.kind == .symlink && !rules.ignores(child, isDirectory: true)
                && FileStat.linksToFolder(absolute)
        }.sorted()
        return FolderRecord(rootID: root.id, path: folder,
                            markers: names.filter(Self.isMarker).sorted(),
                            chapterFiles: names.count(where: Self.isChapterFile),
                            symlinkedFolders: links.count, symlinks: links)
    }

    // MARK: Helpers

    /// The rules in force inside `folder`, from the `.gitignore` files above
    /// it (and its own, with `including`).
    func rulesAbove(_ folder: String, _ root: RootContext, including: Bool = false) -> IgnoreRules {
        var rules = baseRules(root)
        let parts = folder.split(separator: "/").map(String.init)
        let depth = including ? parts.count : parts.count - 1
        for end in stride(from: 0, through: max(depth, -1), by: 1) where end >= 0 {
            let base = parts.prefix(end).joined(separator: "/")
            if settings.honourGitignore, let text = read(root.absolute(join(base, ".gitignore"))) {
                rules.addGitignore(text, base: base)
            }
            if !base.isEmpty { addProjectIgnores(in: base, to: &rules, root) }
        }
        return rules
    }

    /// The root's own config is read once, as the root's; a folder inside it
    /// (a nested project) can have one too, whose `ignore` entries apply
    /// under that folder, like a `.gitignore` there.
    static let configName = ".spacecommand.toml"

    func addProjectIgnores(in folder: String, to rules: inout IgnoreRules, _ root: RootContext) {
        guard let text = read(root.absolute(join(folder, Self.configName))) else { return }
        let ignore = RootConfig(toml: text).ignore
        if !ignore.isEmpty { rules.addGitignore(ignore.joined(separator: "\n"), base: folder) }
    }

    func read(_ absolute: String) -> String? {
        guard let data = FileManager.default.contents(atPath: absolute) else { return nil }
        return FileText.decode(data)
    }

    func join(_ folder: String, _ name: String) -> String {
        folder.isEmpty ? name : folder + "/" + name
    }
}
