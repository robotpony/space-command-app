import Foundation
import GRDB
import SpaceCommandCore

// MARK: - Cache: rebuilt from the files, safe to delete

/// A root's scan state: where its FSEvents history was left, and the
/// config it was last read with.
struct RootStateRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "rootState"
    var rootID: RootID
    var eventID: Int64?
    /// FSEvents IDs are per device, so a replay checks the volume first.
    var deviceUUID: String?
    var configHash: Data?
    var configProblems: [String]
    var scannedAt: Date?
}

/// What a folder holds that matters for projects and health: its marker
/// entries (`.git`, `hugo.toml`, `README.md`, ...) and how many of its
/// files look like numbered chapters.
struct FolderRecord: Codable, FetchableRecord, PersistableRecord, Equatable {
    static let databaseTableName = "folder"
    var rootID: RootID
    var path: String
    var markers: [String]
    var chapterFiles: Int
    /// Symlinks to folders, which the scanner doesn't follow.
    var symlinkedFolders: Int = 0
    /// Their names, for Settings › Folders' Follow.
    var symlinks: [String] = []
}

struct FileRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "file"
    var rootID: RootID
    var path: String
    var inode: Int64
    var mtime: Double
    var size: Int64
    /// SHA-256 of the bytes last read; nil for a file never read (evicted).
    var hash: Data?
    /// A cloud placeholder that isn't downloaded. Its items, if it was read
    /// before, are kept; writes to it are refused.
    var evicted: Bool
    var shape: String?
    /// The `reviewed:` or `updated:` front-matter key, and its day (YYYY-MM-DD).
    var reviewedKey: String?
    var reviewedDay: String?
    /// Front-matter with a `project:` key, a "Treat as project?" signal.
    var declaresProject: Bool
    var plan: [PlanPhaseRecord]?
    /// What front-matter says about a post, for files that could be one.
    var post: PostFacts? = nil
    /// A bare `#focus` line: the whole file is the focus.
    var focusLine: Int? = nil
    /// Its body headings, for a file with items: what a section's focus
    /// reads (`SectionFocus`).
    var headings: [SectionFocus.Heading]? = nil
    /// A Markdown file's title and draft state, for Posts' notes and docs.
    var note: NoteFacts? = nil

    var rootPath: RootPath { RootPath(root: rootID, path: path) }
}

struct PlanPhaseRecord: Codable, Equatable {
    var name: String
    var line: Int
    var done: Int
    var total: Int
}

struct ItemRecord: Codable, FetchableRecord, MutablePersistableRecord {
    static let databaseTableName = "item"
    var id: Int64?
    var rootID: RootID
    var path: String
    var line: Int
    var kind: String
    var status: String
    var priority: Int?
    var focus: Bool
    var snoozed: Bool
    var payload: StoredItem

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct ProjectRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "project"
    var rootID: RootID
    var path: String
    var name: String
    var signals: [String]
    var lastCommit: Date?
    /// Recent work from the reflog, as Unix times.
    var commits: [Double] = []
    var branch: String?
    var remote: String?
    /// Commits made in this clone; nil for a record from before they were counted.
    var localCommits: Int? = nil
    /// When its reflog starts, as a Unix time (a clone's is far in the
    /// past); nil for a record from before it was read, or with no reflog.
    var started: Double? = nil
}

// MARK: - App-side: can't be rebuilt from files, never cleared by a rebuild

struct GrantRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "rootGrant"
    var rootID: RootID
    var bookmark: Data
    /// Where the bookmark last resolved, for display while it can't.
    var path: String
    var position: Int
    var addedAt: Date
}

struct PromotionRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "promotion"
    var rootID: RootID
    var path: String
}

/// A project's name of the user's; its folder keeps its own.
struct ProjectNameRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "projectName"
    var rootID: RootID
    var path: String
    var name: String
}

/// A name a project had before its current one, which still finds it.
struct ProjectEarlierNameRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "projectEarlierName"
    var rootID: RootID
    var path: String
    var name: String
    var position: Int
}

struct DismissedSuggestionRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "dismissedSuggestion"
    var rootID: RootID
    var path: String
    var kind: String
}

/// A tag's link, set by the user: to a project, or to none (unlinked).
struct TagLinkRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "tagLink"
    var tag: String
    var rootID: RootID?
    var path: String?
}

struct DriftDocRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "driftDoc"
    var rootID: RootID
    var projectPath: String
    var doc: String
}

struct HiddenHealthRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "hiddenHealth"
    var rootID: RootID
    var projectPath: String
    var check: String
}

/// When the app first saw an item done, for roll-off. Per Mac, keyed by
/// anchor, never written to the file.
struct DoneSeenRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "doneSeen"
    var anchor: String
    var rootID: RootID
    var path: String
    var firstSeen: Date
    /// Already done the first time the app read its file, so `firstSeen`
    /// is when the app arrived, not when the item was finished.
    var onFirstRead: Bool
    /// Rolled off early, by Squash Done.
    var squashed = false
}

/// When the app first saw an open idea, for Today's new ideas. Per Mac,
/// never written to the file.
struct IdeaSeenRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "ideaSeen"
    var rootID: RootID
    var path: String
    var key: String
    var firstSeen: Date
    /// There the first time the app read its file (or before ideas were
    /// tracked), so it isn't new.
    var onFirstRead: Bool
    /// Squash Stale took it out of Today and Stale, nothing written, until
    /// its line changes (docs/design/tasks.md, Today's filters, question 33).
    var staleSquashed = false
}

/// UI state keyed by an item's anchor (collapsed, ordering, dismissed).
struct UIStateRecord: Codable, FetchableRecord, PersistableRecord {
    static let databaseTableName = "uiState"
    var key: String
    var anchor: String
    var value: Data
}

/// The Writer's journal: one row per file a change writes, with the bytes
/// it held before. A change touching two files (moving focus) is two rows
/// with one `change`, undone together.
struct JournalRecord: Codable, FetchableRecord, MutablePersistableRecord {
    static let databaseTableName = "journal"

    enum State: String, Codable {
        /// Journalled, and the write may not have happened. Left like this
        /// only by a crash; launch sorts it out.
        case pending
        case written
        case undone
        /// Never happened, or rolled back when another file in the change failed.
        case abandoned
        /// Found at launch half done: the user chooses Keep File or Restore Original.
        case interrupted
        case kept
        case restored
    }

    var id: Int64?
    var change: Int64
    var label: String
    var rootID: RootID
    var path: String
    /// Nil when the change created the file.
    var original: Data?
    var originalHash: Data?
    /// The bytes written, so undo can find our lines in a file edited
    /// since. Nil when the change removed the file.
    var written: Data?
    /// The hash of the bytes written; empty when the change removed the file.
    var writtenHash: Data
    /// Undo of a created file removes it.
    var removesFile: Bool
    /// Folders the change made for a new file, removed by undo when empty.
    var createdFolders: [String]
    /// Set on the change that undid (or restored) another.
    var undoOf: Int64?
    var state: State
    var createdAt: Date
    /// A removed file's permissions, creation date and extended attributes
    /// (`FileIO.Attributes`, as JSON), so Undo brings it back the same.
    var originalAttributes: Data? = nil

    var file: RootPath { RootPath(root: rootID, path: path) }

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

// MARK: - Items, stored whole

/// An `Item` in a form that encodes. Core's model stays free of storage
/// concerns, so the conversion lives here.
struct StoredItem: Codable, Equatable {
    struct StoredTag: Codable, Equatable {
        var raw: String
        var lower: Int
        var upper: Int
    }

    var line: Int
    var text: String
    var kind: String
    var status: String
    /// `taggedHeading`, `sectionChild`, `taggedLine`, or `taskFile:<shape>`.
    var source: String
    var form: String
    var tags: [StoredTag]
    var inheritedTags: [StoredTag]
    var section: String?
    var childLines: [Int]
    var block: [Int]?
    var anchor: Anchor
    var patternText: String?
    /// A wrapped item's other lines, `[lower, upper]`.
    var continuation: [Int]?

    init(_ item: Item) {
        line = item.line
        text = item.text
        kind = item.kind.rawValue
        status = item.status.rawValue
        source = switch item.source {
        case .taggedHeading: "taggedHeading"
        case .sectionChild: "sectionChild"
        case .taggedLine: "taggedLine"
        case .taskFile(let shape): "taskFile:" + shape.rawValue
        }
        form = item.form.rawValue
        tags = item.tags.map { StoredTag(raw: $0.raw, lower: $0.range.lowerBound, upper: $0.range.upperBound) }
        inheritedTags = item.inheritedTags.map { StoredTag(raw: $0.raw, lower: $0.range.lowerBound, upper: $0.range.upperBound) }
        section = item.section
        childLines = item.childLines
        block = item.block.map { [$0.lowerBound, $0.upperBound] }
        anchor = item.anchor
        patternText = item.patternText
        continuation = item.continuation.map { [$0.lowerBound, $0.upperBound] }
    }

    func item(path: String) -> Item? {
        let itemSource: ItemSource
        switch source {
        case "taggedHeading": itemSource = .taggedHeading
        case "sectionChild": itemSource = .sectionChild
        case "taggedLine": itemSource = .taggedLine
        default:
            guard source.hasPrefix("taskFile:"),
                  let shape = TaskShape(rawValue: String(source.dropFirst("taskFile:".count))) else { return nil }
            itemSource = .taskFile(shape)
        }
        guard let kind = ItemKind(rawValue: kind), let status = ItemStatus(rawValue: status),
              let form = ItemForm(rawValue: form) else { return nil }
        func tag(_ stored: StoredTag) -> Tag { Tag(raw: stored.raw, range: stored.lower..<stored.upper) }
        return Item(path: path, line: line, text: text, kind: kind, status: status,
                    source: itemSource, form: form, tags: tags.map(tag), inheritedTags: inheritedTags.map(tag),
                    section: section, childLines: childLines,
                    block: block.flatMap { $0.count == 2 ? $0[0]..<$0[1] : nil },
                    anchor: anchor, patternText: patternText,
                    continuation: continuation.flatMap { $0.count == 2 ? $0[0]..<$0[1] : nil })
    }
}
