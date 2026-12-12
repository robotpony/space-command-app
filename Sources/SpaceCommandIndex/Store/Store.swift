import Foundation
import GRDB
import SpaceCommandCore

/// The index database. Cache tables can be dropped at any time (Rebuild
/// Index) and cost one rescan; app-side tables hold what can't be rebuilt
/// from files (grants, overrides, dismissed suggestions, UI state, the
/// journal), and a rebuild never touches them.
public final class Store: Sendable {
    let db: DatabaseQueue

    static let cacheTables = ["rootState", "folder", "file", "item", "project"]

    /// Opens or creates the database at `url` (in the app's container), in
    /// WAL mode: a commit appends rather than rewriting pages.
    public convenience init(url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var config = Configuration()
        config.journalMode = .wal
        try self.init(DatabaseQueue(path: url.path, configuration: config))
    }

    /// An in-memory database, for tests and tools.
    public convenience init() throws {
        try self.init(DatabaseQueue())
    }

    init(_ db: DatabaseQueue) throws {
        self.db = db
        try Self.migrator.migrate(db)
    }

    // MARK: Access

    /// Every write is a savepoint: its own transaction on its own, or nested
    /// in a `batch`'s, so a failed one is rolled back alone and the batch's
    /// other writes still commit together.
    func write<T>(_ body: (Database) throws -> T) throws -> T {
        try db.unsafeReentrantWrite { db in
            var result: T?
            try db.inSavepoint {
                result = try body(db)
                return .commit
            }
            return result!
        }
    }

    func read<T>(_ body: (Database) throws -> T) throws -> T {
        try db.unsafeReentrantRead(body)
    }

    /// Runs `body`'s store calls in one transaction: a walk's folder of
    /// files is one commit rather than one per file. Other threads' calls
    /// wait for it; the same thread's run inside it.
    public func batch<T>(_ body: () throws -> T) throws -> T {
        try write { _ in try body() }
    }

    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            // Cache
            try db.create(table: "rootState") { t in
                t.primaryKey("rootID", .text)
                t.column("eventID", .integer)
                t.column("deviceUUID", .text)
                t.column("configHash", .blob)
                t.column("configProblems", .text).notNull()
                t.column("scannedAt", .datetime)
            }
            try db.create(table: "folder") { t in
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.column("markers", .text).notNull()
                t.column("chapterFiles", .integer).notNull()
                t.primaryKey(["rootID", "path"])
            }
            try db.create(table: "file") { t in
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.column("inode", .integer).notNull()
                t.column("mtime", .double).notNull()
                t.column("size", .integer).notNull()
                t.column("hash", .blob)
                t.column("evicted", .boolean).notNull()
                t.column("shape", .text)
                t.column("reviewedKey", .text)
                t.column("reviewedDay", .text)
                t.column("declaresProject", .boolean).notNull()
                t.column("plan", .text)
                t.primaryKey(["rootID", "path"])
            }
            try db.create(table: "item") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.column("line", .integer).notNull()
                t.column("kind", .text).notNull()
                t.column("status", .text).notNull()
                t.column("priority", .integer)
                t.column("focus", .boolean).notNull()
                t.column("snoozed", .boolean).notNull()
                t.column("payload", .text).notNull()
            }
            try db.create(index: "itemByFile", on: "item", columns: ["rootID", "path"])
            try db.create(table: "project") { t in
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.column("name", .text).notNull()
                t.column("signals", .text).notNull()
                t.column("lastCommit", .datetime)
                t.column("branch", .text)
                t.column("remote", .text)
                t.primaryKey(["rootID", "path"])
            }

            // App-side
            try db.create(table: "rootGrant") { t in
                t.primaryKey("rootID", .text)
                t.column("bookmark", .blob).notNull()
                t.column("path", .text).notNull()
                t.column("position", .integer).notNull()
                t.column("addedAt", .datetime).notNull()
            }
            try db.create(table: "promotion") { t in
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.primaryKey(["rootID", "path"])
            }
            try db.create(table: "dismissedSuggestion") { t in
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.column("kind", .text).notNull()
                t.primaryKey(["rootID", "path", "kind"])
            }
            try db.create(table: "tagLink") { t in
                t.primaryKey("tag", .text)
                t.column("rootID", .text)
                t.column("path", .text)
            }
            try db.create(table: "driftDoc") { t in
                t.column("rootID", .text).notNull()
                t.column("projectPath", .text).notNull()
                t.column("doc", .text).notNull()
                t.primaryKey(["rootID", "projectPath"])
            }
            try db.create(table: "hiddenHealth") { t in
                t.column("rootID", .text).notNull()
                t.column("projectPath", .text).notNull()
                t.column("check", .text).notNull()
                t.primaryKey(["rootID", "projectPath", "check"])
            }
            try db.create(table: "uiState") { t in
                t.column("key", .text).notNull()
                t.column("anchor", .text).notNull()
                t.column("value", .blob).notNull()
                t.primaryKey(["key", "anchor"])
            }
            try db.create(table: "journal") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.column("original", .blob).notNull()
                t.column("writtenHash", .blob)
                t.column("state", .text).notNull()
                t.column("createdAt", .datetime).notNull()
            }
        }
        migrator.registerMigration("v2: skipped symlinks") { db in
            try db.alter(table: "folder") { t in
                t.add(column: "symlinkedFolders", .integer).notNull().defaults(to: 0)
            }
        }
        migrator.registerMigration("v3: done seen") { db in
            // App-side: survives Rebuild Index.
            try db.create(table: "doneSeen") { t in
                t.primaryKey("anchor", .text)
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.column("firstSeen", .datetime).notNull()
                t.column("onFirstRead", .boolean).notNull()
            }
            try db.create(index: "doneSeenByFile", on: "doneSeen", columns: ["rootID", "path"])
        }
        migrator.registerMigration("v4: journal") { db in
            // The v1 journal was never written to (the Writer is Phase 5).
            try db.drop(table: "journal")
            try db.create(table: "journal") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("change", .integer).notNull()
                t.column("label", .text).notNull()
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.column("original", .blob)
                t.column("originalHash", .blob)
                t.column("written", .blob)
                t.column("writtenHash", .blob).notNull()
                t.column("removesFile", .boolean).notNull()
                t.column("createdFolders", .text).notNull()
                t.column("undoOf", .integer)
                t.column("state", .text).notNull()
                t.column("createdAt", .datetime).notNull()
            }
            try db.create(index: "journalByChange", on: "journal", columns: ["change"])
        }
        migrator.registerMigration("v5: ideas seen") { db in
            // App-side: survives Rebuild Index.
            try db.create(table: "ideaSeen") { t in
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.column("key", .text).notNull()
                t.column("firstSeen", .datetime).notNull()
                t.column("onFirstRead", .boolean).notNull()
                t.primaryKey(["rootID", "path", "key"])
            }
            // Ideas already indexed count as older.
            let now = Date()
            for record in try ItemRecord.filter(Column("kind") == ItemKind.idea.rawValue).fetchAll(db) {
                guard let item = record.payload.item(path: record.path), !item.isDone else { continue }
                try IdeaSeenRecord(rootID: record.rootID, path: record.path, key: Self.ideaKey(item.anchor),
                                   firstSeen: now, onFirstRead: true).insert(db, onConflict: .ignore)
            }
        }
        migrator.registerMigration("v6: commits") { db in
            try db.alter(table: "project") { t in
                t.add(column: "commits", .text).notNull().defaults(to: "[]")
            }
        }
        migrator.registerMigration("v7: open items seen") { db in
            // Open tasks join ideas in the table; those already indexed count as older.
            let now = Date()
            for record in try ItemRecord.filter(Column("kind") != ItemKind.idea.rawValue).fetchAll(db) {
                guard let item = record.payload.item(path: record.path), !item.isDone else { continue }
                try IdeaSeenRecord(rootID: record.rootID, path: record.path, key: Self.ideaKey(item.anchor),
                                   firstSeen: now, onFirstRead: true).insert(db, onConflict: .ignore)
            }
        }
        migrator.registerMigration("v8: posts") { db in
            try db.alter(table: "file") { t in
                t.add(column: "post", .text)
            }
            // Every root walks and reads its files again at launch, to fill it in.
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v9: local commits") { db in
            try db.alter(table: "project") { t in
                t.add(column: "localCommits", .integer)
            }
        }
        migrator.registerMigration("v10: squashed") { db in
            try db.alter(table: "doneSeen") { t in
                t.add(column: "squashed", .boolean).notNull().defaults(to: false)
            }
        }
        migrator.registerMigration("v11: symlink names") { db in
            try db.alter(table: "folder") { t in
                t.add(column: "symlinks", .text).notNull().defaults(to: "[]")
            }
            // Every root walks again at launch, to fill it in.
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v12: post fields") { db in
            // Every root reads its files again at launch, so posts keep
            // their other front-matter fields for a site's own note field.
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v13: link safety") { db in
            // Every root reads its files again at launch, so tags in alt
            // text and link targets stop being items.
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v14: testing files") { db in
            // Every root reads its files again at launch, so TESTING.md and
            // TESTS.md are read as task files.
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v15: test files") { db in
            // Every root reads its files again at launch, so TEST.md is read
            // as a task file.
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v16: file focus") { db in
            try db.alter(table: "file") { t in
                t.add(column: "focusLine", .integer)
            }
            // Every root reads its files again at launch, to find them.
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v17: title focus") { db in
            // Every root reads its files again at launch, so a `#focus` in a
            // post's title makes it the focus and leaves the shown title.
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v18: title focus for Publish") { db in
            // Every root reads its files again at launch, so a post records
            // that its title carries `#focus`, for Publish's warning.
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v19: section focus") { db in
            try db.alter(table: "file") { t in
                t.add(column: "headings", .text)
            }
            // Every root reads its files again at launch, to find a
            // heading's `#focus`.
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v20: project start") { db in
            try db.alter(table: "project") { t in
                t.add(column: "started", .double)
            }
        }
        migrator.registerMigration("v21: notes") { db in
            try db.alter(table: "file") { t in
                t.add(column: "note", .text)
            }
            // Every root reads its files again at launch, so Posts has each
            // note's title and whether it's a draft.
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v22: stale squashed") { db in
            try db.alter(table: "ideaSeen") { t in
                t.add(column: "staleSquashed", .boolean).notNull().defaults(to: false)
            }
        }
        migrator.registerMigration("v23: project names") { db in
            try db.create(table: "projectName") { t in
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.column("name", .text).notNull()
                t.primaryKey(["rootID", "path"])
            }
        }
        migrator.registerMigration("v24: earlier project names") { db in
            try db.create(table: "projectEarlierName") { t in
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.column("name", .text).notNull()
                t.column("position", .integer).notNull()
                t.primaryKey(["rootID", "path", "name"])
            }
        }
        migrator.registerMigration("v25: blogs") { db in
            // Treat as Blog: folders read as plain Markdown blogs (question 150).
            try db.create(table: "blog") { t in
                t.column("rootID", .text).notNull()
                t.column("path", .text).notNull()
                t.primaryKey(["rootID", "path"])
            }
            // Every root reads its files again, for `published:` and `#draft` on their own.
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v26: removed files' attributes") { db in
            // Undo of a removal brings back the file's mode, dates and tags (CR-13).
            try db.alter(table: "journal") { t in t.add(column: "originalAttributes", .blob) }
        }
        migrator.registerMigration("v27: wrapped lines") { db in
            // Every file reads again, so a wrapped item becomes one item
            // with its tags (docs/design/tasks.md › Wrapped lines).
            try db.execute(sql: "UPDATE file SET mtime = 0, hash = NULL")
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v28: strike-through done everywhere") { db in
            // Every file reads again, so a struck task with an empty box in
            // TODO.md or PLAN.md reads done (docs/design/tasks.md › A
            // strike-through means done everywhere).
            try db.execute(sql: "UPDATE file SET mtime = 0, hash = NULL")
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        migrator.registerMigration("v29: tagged lines in plans") { db in
            // Every file reads again, so a tagged line in PLAN.md counts
            // toward its phase.
            try db.execute(sql: "UPDATE file SET mtime = 0, hash = NULL")
            try db.execute(sql: "UPDATE rootState SET eventID = NULL")
        }
        return migrator
    }

    /// Empties every cache table. App-side state stays.
    public func clearCache() throws {
        try write { db in
            for table in Self.cacheTables {
                try db.execute(sql: "DELETE FROM \(table)")
            }
        }
    }
}

// MARK: - Paths

extension Store {
    /// SQL matching `path` itself and everything under it, as one range
    /// over the (rootID, path) keys, `a` up to `a0`, so SQLite searches
    /// rather than reading the whole root (CR-31); `0` is the byte after
    /// `/` in the binary order paths compare by. Inside it, siblings such as
    /// `a-b` and `a.md`, which sort before `a/`, are filtered out.
    static let underPrefix = "(path >= ? AND path < ? AND (path = ? OR path >= ?))"

    static func underArguments(_ path: String) -> StatementArguments {
        [path, path + "0", path, path + "/"]
    }
}

// MARK: - Grants (app-side)

extension Store {
    func grants() throws -> [GrantRecord] {
        try read { try GrantRecord.order(Column("position")).fetchAll($0) }
    }

    func save(_ grant: GrantRecord) throws {
        try write { try grant.save($0) }
    }

    func nextGrantPosition() throws -> Int {
        try read { try Int.fetchOne($0, sql: "SELECT MAX(position) FROM rootGrant") ?? -1 } + 1
    }

    /// Removes a root: its grant and everything cached for it. App-side
    /// state keyed by the root is dropped too, since the root is gone.
    func removeRoot(_ root: RootID) throws {
        try write { db in
            for table in Self.cacheTables + ["rootGrant", "promotion", "dismissedSuggestion", "driftDoc", "hiddenHealth", "doneSeen",
                                             "ideaSeen", "projectName", "projectEarlierName", "blog"] {
                try db.execute(sql: "DELETE FROM \(table) WHERE rootID = ?", arguments: [root])
            }
        }
    }
}

// MARK: - Cache rows

extension Store {
    func rootState(_ root: RootID) throws -> RootStateRecord? {
        try read { try RootStateRecord.fetchOne($0, key: root) }
    }

    func save(_ state: RootStateRecord) throws {
        try write { try state.save($0) }
    }

    func files(in root: RootID) throws -> [String: FileRecord] {
        let rows = try read { try FileRecord.filter(Column("rootID") == root).fetchAll($0) }
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.path, $0) })
    }

    /// The files at and under `path` only: a folder's walk needn't load the root.
    func files(in root: RootID, under path: String) throws -> [String: FileRecord] {
        guard !path.isEmpty else { return try files(in: root) }
        let rows = try read {
            try FileRecord.fetchAll($0, sql: "SELECT * FROM file WHERE rootID = ? AND \(Self.underPrefix)",
                                    arguments: [root] + Self.underArguments(path))
        }
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.path, $0) })
    }

    func fileCount(in root: RootID) throws -> Int {
        try read { try FileRecord.filter(Column("rootID") == root).fetchCount($0) }
    }

    func file(_ root: RootID, _ path: String) throws -> FileRecord? {
        try read { try FileRecord.fetchOne($0, key: ["rootID": root, "path": path]) }
    }

    func allFiles() throws -> [FileRecord] {
        try read { try FileRecord.fetchAll($0) }
    }

    func folders(in root: RootID) throws -> [FolderRecord] {
        try read { try FolderRecord.filter(Column("rootID") == root).order(Column("path")).fetchAll($0) }
    }

    func allFolders() throws -> [FolderRecord] {
        try read { try FolderRecord.order(Column("rootID"), Column("path")).fetchAll($0) }
    }

    /// Stores a file read from disk, with the items parsed from it, and
    /// notes when each done item was first seen done, and each open item
    /// first seen. A reopened or vanished item loses its note, so finishing
    /// it again restarts the clock; an item that goes and comes back is new.
    func save(_ file: FileRecord, items: [Item]?, now: Date = Date()) throws {
        // Each done item by its anchor key, encoded once: the first item
        // wins a shared key, as a search through them would find it (CR-6).
        let doneByKey = try items.map { items in
            var byKey: [String: Item] = [:]
            for item in items where item.isDone {
                let key = try Self.anchorKey(item.anchor)
                if byKey[key] == nil { byKey[key] = item }
            }
            return byKey
        }
        let doneKeys = doneByKey.map { Set($0.keys) }
        let ideaKeys = items.map { items in
            Set(items.filter { !$0.isDone }.map { Self.ideaKey($0.anchor) })
        }
        try write { db in
            let firstRead = try FileRecord.fetchOne(db, key: ["rootID": file.rootID, "path": file.path]) == nil
            try file.save(db)
            guard let items, let doneKeys else { return }
            let known = try DoneSeenRecord.filter(Column("rootID") == file.rootID && Column("path") == file.path).fetchAll(db)
            // An edit nearby changes a done item's anchor but not the item:
            // one with the same text and heading keeps when it was first seen done.
            var moved: [String: DoneSeenRecord] = [:]
            for record in known where !doneKeys.contains(record.anchor) {
                if let anchor = try? JSONDecoder().decode(Anchor.self, from: Data(record.anchor.utf8)) {
                    moved[Self.ideaKey(anchor)] = record
                }
                try record.delete(db)
            }
            let knownKeys = Set(known.map(\.anchor))
            for key in doneKeys.subtracting(knownKeys) {
                let item = doneByKey?[key]
                let earlier = item.flatMap { moved[Self.ideaKey($0.anchor)] }
                try DoneSeenRecord(anchor: key, rootID: file.rootID, path: file.path, firstSeen: earlier?.firstSeen ?? now,
                                   onFirstRead: earlier?.onFirstRead ?? firstRead,
                                   squashed: earlier?.squashed ?? false).insert(db, onConflict: .ignore)
            }
            if let ideaKeys {
                let ideas = try IdeaSeenRecord.filter(Column("rootID") == file.rootID && Column("path") == file.path).fetchAll(db)
                for record in ideas where !ideaKeys.contains(record.key) {
                    try record.delete(db)
                }
                for key in ideaKeys.subtracting(ideas.map(\.key)) {
                    try IdeaSeenRecord(rootID: file.rootID, path: file.path, key: key, firstSeen: now,
                                       onFirstRead: firstRead).insert(db, onConflict: .ignore)
                }
            }
            try db.execute(sql: "DELETE FROM item WHERE rootID = ? AND path = ?", arguments: [file.rootID, file.path])
            for item in items {
                var record = ItemRecord(id: nil, rootID: file.rootID, path: file.path, line: item.line,
                                        kind: item.kind.rawValue, status: item.status.rawValue,
                                        priority: item.priority?.rawValue, focus: item.isFocus,
                                        snoozed: item.isSnoozed, payload: StoredItem(item))
                try record.insert(db)
            }
        }
    }

    func folder(_ root: RootID, _ path: String) throws -> FolderRecord? {
        try read { try FolderRecord.fetchOne($0, key: ["rootID": root, "path": path]) }
    }

    func save(_ folder: FolderRecord) throws {
        try write { try folder.save($0) }
    }

    /// Forgets a file, or a folder and everything under it.
    func forget(_ root: RootID, under path: String) throws {
        try write { db in
            for table in ["file", "item", "folder", "doneSeen", "ideaSeen"] {
                if path.isEmpty {
                    try db.execute(sql: "DELETE FROM \(table) WHERE rootID = ?", arguments: [root])
                } else {
                    try db.execute(sql: "DELETE FROM \(table) WHERE rootID = ? AND \(Self.underPrefix)",
                                   arguments: [root] + Self.underArguments(path))
                }
            }
        }
    }

    /// Drops files and folders a full walk didn't see, under `path`.
    /// Returns how many files went.
    @discardableResult
    func forgetUnseen(_ root: RootID, under path: String, files seenFiles: Set<String>, folders seenFolders: Set<String>) throws -> Int {
        let (filePaths, folderPaths) = try read { db -> ([String], [String]) in
            let filter = path.isEmpty ? "rootID = ?" : "rootID = ? AND \(Self.underPrefix)"
            let arguments: StatementArguments = path.isEmpty ? [root] : [root] + Self.underArguments(path)
            return (try String.fetchAll(db, sql: "SELECT path FROM file WHERE \(filter)", arguments: arguments),
                    try String.fetchAll(db, sql: "SELECT path FROM folder WHERE \(filter)", arguments: arguments))
        }
        let staleFiles = filePaths.filter { !seenFiles.contains($0) }
        let staleFolders = folderPaths.filter { !seenFolders.contains($0) }
        try write { db in
            for file in staleFiles {
                for table in ["file", "item", "doneSeen", "ideaSeen"] {
                    try db.execute(sql: "DELETE FROM \(table) WHERE rootID = ? AND path = ?", arguments: [root, file])
                }
            }
            for folder in staleFolders {
                try db.execute(sql: "DELETE FROM folder WHERE rootID = ? AND path = ?", arguments: [root, folder])
            }
        }
        return staleFiles.count
    }

    func replaceProjects(_ projects: [ProjectRecord], in root: RootID) throws {
        try write { db in
            try db.execute(sql: "DELETE FROM project WHERE rootID = ?", arguments: [root])
            for project in projects { try project.insert(db) }
        }
    }

    func projectRecords() throws -> [ProjectRecord] {
        try read { try ProjectRecord.order(Column("rootID"), Column("path")).fetchAll($0) }
    }

    /// Every item row with its payload as stored, undecoded, for the
    /// snapshot's cache (CR-27).
    struct RawItem {
        var id: Int64
        var rootID: RootID
        var path: String
        var payload: Data
    }

    func rawItems() throws -> [RawItem] {
        try read { db in
            try Row.fetchAll(db, sql: "SELECT id, rootID, path, payload FROM item ORDER BY rootID, path, line").map { row in
                let value: DatabaseValue = row["payload"]
                let payload: Data
                switch value.storage {
                case .blob(let data): payload = data
                case .string(let text): payload = Data(text.utf8)
                default: payload = Data()
                }
                return RawItem(id: row["id"], rootID: row["rootID"], path: row["path"], payload: payload)
            }
        }
    }

    func itemRecords(in root: RootID? = nil) throws -> [ItemRecord] {
        try read { db in
            var request = ItemRecord.order(Column("rootID"), Column("path"), Column("line"))
            if let root { request = request.filter(Column("rootID") == root) }
            return try request.fetchAll(db)
        }
    }
}

// MARK: - Overrides and dismissals (app-side)

extension Store {
    func promotions() throws -> [PromotionRecord] {
        try read { try PromotionRecord.fetchAll($0) }
    }

    func setPromoted(_ folder: RootPath, _ promoted: Bool) throws {
        try write { db in
            if promoted {
                try PromotionRecord(rootID: folder.root, path: folder.path).save(db)
            } else {
                _ = try PromotionRecord.deleteOne(db, key: ["rootID": folder.root, "path": folder.path])
            }
        }
    }

    /// Folders Treat as Blog made blogs.
    func blogs() throws -> [RootPath] {
        try read { db in
            try Row.fetchAll(db, sql: "SELECT rootID, path FROM blog").map { RootPath(root: $0["rootID"], path: $0["path"]) }
        }
    }

    func setBlog(_ folder: RootPath, _ on: Bool) throws {
        try write { db in
            if on {
                try db.execute(sql: "INSERT OR IGNORE INTO blog (rootID, path) VALUES (?, ?)", arguments: [folder.root, folder.path])
            } else {
                try db.execute(sql: "DELETE FROM blog WHERE rootID = ? AND path = ?", arguments: [folder.root, folder.path])
            }
        }
    }

    func dismissedSuggestions() throws -> [DismissedSuggestionRecord] {
        try read { try DismissedSuggestionRecord.fetchAll($0) }
    }

    func dismiss(_ folder: RootPath, kind: String, dismissed: Bool) throws {
        try write { db in
            let record = DismissedSuggestionRecord(rootID: folder.root, path: folder.path, kind: kind)
            if dismissed { try record.save(db) } else { _ = try record.delete(db) }
        }
    }

    /// Squash Done, or its undo: done items rolled off now, by anchor key.
    func setSquashed(_ anchors: [String], _ squashed: Bool) throws {
        _ = try write { db in
            try DoneSeenRecord.filter(anchors.contains(Column("anchor")))
                .updateAll(db, Column("squashed").set(to: squashed))
        }
    }

    /// Done lines as finished at `at`, after the first read, so they keep
    /// their roll-off delay: a Debug snapshot's (`--keep-done`).
    func markDone(_ anchors: [String], at: Date) throws {
        _ = try write { db in
            try DoneSeenRecord.filter(anchors.contains(Column("anchor")))
                .updateAll(db, Column("firstSeen").set(to: at), Column("onFirstRead").set(to: false), Column("squashed").set(to: false))
        }
    }

    /// Open lines as first seen at those times, after the first read: New's
    /// lines for a Debug snapshot (`--new-lines`).
    func markSeen(_ lines: [(file: RootPath, key: String, at: Date)]) throws {
        _ = try write { db in
            for line in lines {
                try IdeaSeenRecord.filter(Column("rootID") == line.file.root && Column("path") == line.file.path
                                          && Column("key") == line.key)
                    .updateAll(db, Column("firstSeen").set(to: line.at), Column("onFirstRead").set(to: false))
            }
        }
    }

    /// Squash Stale on open lines, by file and key, or its undo.
    func setStaleSquashed(_ lines: [(file: RootPath, key: String)], _ squashed: Bool) throws {
        _ = try write { db in
            for line in lines {
                try IdeaSeenRecord.filter(Column("rootID") == line.file.root && Column("path") == line.file.path
                                          && Column("key") == line.key)
                    .updateAll(db, Column("staleSquashed").set(to: squashed))
            }
        }
    }

    func projectNames() throws -> [RootPath: String] {
        let rows = try read { try ProjectNameRecord.fetchAll($0) }
        return Dictionary(rows.map { (RootPath(root: $0.rootID, path: $0.path), $0.name) }, uniquingKeysWith: { first, _ in first })
    }

    func setProjectName(_ project: RootPath, _ name: String?) throws {
        try write { db in
            if let name {
                try ProjectNameRecord(rootID: project.root, path: project.path, name: name).save(db)
            } else {
                _ = try ProjectNameRecord.deleteOne(db, key: ["rootID": project.root, "path": project.path])
            }
        }
    }

    /// Each project's earlier names, oldest first.
    func projectEarlierNames() throws -> [RootPath: [String]] {
        let rows = try read { try ProjectEarlierNameRecord.order(Column("position")).fetchAll($0) }
        return Dictionary(grouping: rows) { RootPath(root: $0.rootID, path: $0.path) }.mapValues { $0.map(\.name) }
    }

    func setProjectEarlierNames(_ project: RootPath, _ names: [String]) throws {
        try write { db in
            try db.execute(sql: "DELETE FROM projectEarlierName WHERE rootID = ? AND path = ?", arguments: [project.root, project.path])
            for (position, name) in names.enumerated() {
                try ProjectEarlierNameRecord(rootID: project.root, path: project.path, name: name, position: position).save(db)
            }
        }
    }

    func tagLinks() throws -> [String: TagLinkRecord] {
        let rows = try read { try TagLinkRecord.fetchAll($0) }
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.tag, $0) })
    }

    func save(_ link: TagLinkRecord) throws {
        try write { try link.save($0) }
    }

    func clearTagLink(_ tag: String) throws {
        _ = try write { try TagLinkRecord.deleteOne($0, key: tag) }
    }

    func driftDocs() throws -> [RootPath: String] {
        let rows = try read { try DriftDocRecord.fetchAll($0) }
        return Dictionary(uniqueKeysWithValues: rows.map { (RootPath(root: $0.rootID, path: $0.projectPath), $0.doc) })
    }

    func setDriftDoc(_ project: RootPath, doc: String?) throws {
        try write { db in
            if let doc {
                try DriftDocRecord(rootID: project.root, projectPath: project.path, doc: doc).save(db)
            } else {
                _ = try DriftDocRecord.deleteOne(db, key: ["rootID": project.root, "projectPath": project.path])
            }
        }
    }

    func hiddenHealth() throws -> Set<HiddenHealthKey> {
        let rows = try read { try HiddenHealthRecord.fetchAll($0) }
        return Set(rows.map { HiddenHealthKey(project: RootPath(root: $0.rootID, path: $0.projectPath), check: $0.check) })
    }

    func setHidden(_ key: HiddenHealthKey, _ hidden: Bool) throws {
        try write { db in
            let record = HiddenHealthRecord(rootID: key.project.root, projectPath: key.project.path, check: key.check)
            if hidden { try record.save(db) } else { _ = try record.delete(db) }
        }
    }
}

struct HiddenHealthKey: Hashable {
    var project: RootPath
    var check: String
}

// MARK: - UI state keyed by anchor (app-side)

extension Store {
    func doneSeen() throws -> [String: DoneSeenRecord] {
        let rows = try read { try DoneSeenRecord.fetchAll($0) }
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.anchor, $0) })
    }

    /// When each open item was first seen, by file, then by `ideaKey`.
    func ideasSeen() throws -> [RootPath: [String: IdeaSeenRecord]] {
        let rows = try read { try IdeaSeenRecord.fetchAll($0) }
        return Dictionary(grouping: rows) { RootPath(root: $0.rootID, path: $0.path) }
            .mapValues { Dictionary($0.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a }) }
    }

    /// An open item by its text and heading, without its neighbours: a line
    /// added beside an old one doesn't make it new.
    static func ideaKey(_ anchor: Anchor) -> String {
        "\(anchor.heading ?? "")\u{1F}\(anchor.text)"
    }

    static func anchorKey(_ anchor: Anchor) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return String(decoding: try encoder.encode(anchor), as: UTF8.self)
    }

    /// Stores a value for an item, found again later by its anchor.
    public func setUIState(_ key: String, for anchor: Anchor, value: Data?) throws {
        let anchorKey = try Self.anchorKey(anchor)
        try write { db in
            if let value {
                try UIStateRecord(key: key, anchor: anchorKey, value: value).save(db)
            } else {
                _ = try UIStateRecord.deleteOne(db, key: ["key": key, "anchor": anchorKey])
            }
        }
    }

    public func uiState(_ key: String, for anchor: Anchor) throws -> Data? {
        let anchorKey = try Self.anchorKey(anchor)
        return try read { try UIStateRecord.fetchOne($0, key: ["key": key, "anchor": anchorKey])?.value }
    }
}
