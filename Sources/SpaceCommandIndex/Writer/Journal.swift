import Foundation
import GRDB

/// The journal's queries (app-side, never cleared by Rebuild Index).
extension Store {
    /// Changes kept for undo; older ones are dropped after each write.
    static let journalDepth: Int64 = 200

    /// Records a change's rows as pending, before any byte is written.
    func journal(_ records: [JournalRecord]) throws -> [JournalRecord] {
        try db.write { db in
            let change = (try Int64.fetchOne(db, sql: "SELECT MAX(change) FROM journal") ?? 0) + 1
            return try records.map { record in
                var record = record
                record.change = change
                try record.insert(db)
                return record
            }
        }
    }

    func setJournalState(_ ids: [Int64], _ state: JournalRecord.State) throws {
        guard !ids.isEmpty else { return }
        _ = try db.write { db in
            try JournalRecord.filter(ids.contains(Column("id")))
                .updateAll(db, Column("state").set(to: state.rawValue))
        }
    }

    func journalEntries(change: Int64) throws -> [JournalRecord] {
        try db.read { try JournalRecord.filter(Column("change") == change).order(Column("id")).fetchAll($0) }
    }

    func journalEntries() throws -> [JournalRecord] {
        try db.read { try JournalRecord.order(Column("id")).fetchAll($0) }
    }

    func journalEntry(_ id: Int64) throws -> JournalRecord? {
        try db.read { try JournalRecord.fetchOne($0, key: id) }
    }

    func journalEntries(in state: JournalRecord.State) throws -> [JournalRecord] {
        try db.read { try JournalRecord.filter(Column("state") == state.rawValue).order(Column("id")).fetchAll($0) }
    }

    /// The newest change ⌘Z can take back: written, not an undo itself, and
    /// with nothing of it still waiting on recovery.
    func lastUndoableChange() throws -> Int64? {
        try db.read { db in
            try Int64.fetchOne(db, sql: """
                SELECT change FROM journal WHERE undoOf IS NULL GROUP BY change
                HAVING SUM(state = 'written') > 0 AND SUM(state IN ('pending', 'interrupted')) = 0
                ORDER BY change DESC LIMIT 1
                """)
        }
    }

    /// Drops old changes. Anything still waiting on the user stays.
    func pruneJournal() throws {
        try db.write { db in
            try db.execute(sql: """
                DELETE FROM journal WHERE change <= (SELECT MAX(change) FROM journal) - ?
                AND state NOT IN ('pending', 'interrupted')
                """, arguments: [Self.journalDepth])
        }
    }
}
