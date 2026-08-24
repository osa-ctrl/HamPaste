import Foundation
import GRDB

/// Owns the SQLite-backed clipboard history: recording new items (with
/// dedup-by-hash bump-to-top), reading/searching, pinning, and enforcing the
/// configurable retention limit.
final class ClipboardStore {
    private let dbQueue: DatabaseQueue
    private let encryptor: ContentEncryptor
    var historyLimit: Int

    init(dbQueue: DatabaseQueue, encryptor: ContentEncryptor, historyLimit: Int = 50) throws {
        self.dbQueue = dbQueue
        self.encryptor = encryptor
        self.historyLimit = historyLimit
        try Self.migrator.migrate(dbQueue)
    }

    static func openDefault(historyLimit: Int = 50) throws -> ClipboardStore {
        let dir = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent("HamPaste", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let dbQueue = try DatabaseQueue(path: dir.appendingPathComponent("history.sqlite").path)
        return try ClipboardStore(dbQueue: dbQueue, encryptor: try ContentEncryptor(), historyLimit: historyLimit)
    }

    private static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1_createClipItem") { db in
            try db.create(table: ClipboardItem.databaseTableName) { t in
                t.column("id", .blob).primaryKey()
                t.column("type", .text).notNull()
                t.column("content", .blob).notNull()
                t.column("previewText", .text).notNull()
                t.column("sourceAppBundleID", .text)
                t.column("createdAt", .datetime).notNull()
                t.column("lastUsedAt", .datetime).notNull()
                t.column("isPinned", .boolean).notNull().defaults(to: false)
                t.column("contentHash", .text).notNull().indexed()
                t.column("sizeBytes", .integer).notNull()
            }
        }
        migrator.registerMigration("v2_addBoards") { db in
            try db.create(table: Board.databaseTableName) { t in
                t.column("id", .blob).primaryKey()
                t.column("name", .text).notNull()
                t.column("colorTag", .text).notNull()
                t.column("sortOrder", .integer).notNull()
                t.column("createdAt", .datetime).notNull()
            }
            try db.alter(table: ClipboardItem.databaseTableName) { t in
                t.add(column: "boardID", .blob).indexed()
            }
        }
        return migrator
    }

    /// Records a freshly copied item. If an item with the same content
    /// already exists, it's bumped to the top (`lastUsedAt` refreshed)
    /// instead of creating a duplicate row.
    @discardableResult
    func record(_ item: ClipboardItem) throws -> ClipboardItem {
        let storedContent = try encryptor.encrypt(item.content)

        return try dbQueue.write { db in
            if var existing = try ClipboardItem
                .filter(Column("contentHash") == item.contentHash)
                .fetchOne(db)
            {
                existing.lastUsedAt = Date()
                try existing.update(db)
                try self.enforceRetentionLimit(db)
                var result = existing
                result.content = item.content
                return result
            }

            var toInsert = item
            toInsert.content = storedContent
            try toInsert.insert(db)
            try self.enforceRetentionLimit(db)
            return item
        }
    }

    /// - Parameter boardID: `nil` (the default "Clipboard" tab) returns every
    ///   item, unfiltered — same as before boards existed. Passing a real
    ///   board's id restricts to items filed into that board.
    func fetchAll(searchText: String? = nil, boardID: UUID? = nil) throws -> [ClipboardItem] {
        try dbQueue.read { db in
            var request = ClipboardItem
                .order(Column("isPinned").desc, Column("lastUsedAt").desc)
            if let searchText, !searchText.isEmpty {
                request = request.filter(Column("previewText").like("%\(searchText)%"))
            }
            if let boardID {
                request = request.filter(Column("boardID") == boardID)
            }
            return try request.fetchAll(db).map { row in
                var decoded = row
                decoded.content = try encryptor.decrypt(row.content)
                return decoded
            }
        }
    }

    func delete(id: UUID) throws {
        _ = try dbQueue.write { db in
            try ClipboardItem.deleteOne(db, key: id)
        }
    }

    func setPinned(id: UUID, isPinned: Bool) throws {
        try dbQueue.write { db in
            if var item = try ClipboardItem.fetchOne(db, key: id) {
                item.isPinned = isPinned
                try item.update(db)
            }
        }
    }

    func fetchBoards() throws -> [Board] {
        try dbQueue.read { db in
            try Board.order(Column("sortOrder").asc).fetchAll(db)
        }
    }

    @discardableResult
    func createBoard(name: String, colorTag: String) throws -> Board {
        try dbQueue.write { db in
            let count = try Board.fetchCount(db)
            let board = Board(name: name, colorTag: colorTag, sortOrder: count)
            try board.insert(db)
            return board
        }
    }

    /// Un-files any items that were in this board (they fall back to the
    /// default "Clipboard" view, they're not deleted) before removing it.
    func deleteBoard(id: UUID) throws {
        try dbQueue.write { db in
            let boarded = try ClipboardItem.filter(Column("boardID") == id).fetchAll(db)
            for var item in boarded {
                item.boardID = nil
                try item.update(db)
            }
            try Board.deleteOne(db, key: id)
        }
    }

    /// Files an item into `boardID`, or clears it back to the default
    /// "Clipboard" view when `boardID` is `nil`.
    func setBoard(itemID: UUID, boardID: UUID?) throws {
        try dbQueue.write { db in
            if var item = try ClipboardItem.fetchOne(db, key: itemID) {
                item.boardID = boardID
                try item.update(db)
            }
        }
    }

    /// Deletes the oldest unpinned, unboarded items once that count exceeds
    /// `historyLimit`. Pinned items and items filed into a board never count
    /// against the limit.
    private func enforceRetentionLimit(_ db: Database) throws {
        let purgeable = Column("isPinned") == false && Column("boardID") == nil
        let unpinnedCount = try ClipboardItem.filter(purgeable).fetchCount(db)
        guard unpinnedCount > historyLimit else { return }

        let overflow = unpinnedCount - historyLimit
        let staleIDs = try ClipboardItem
            .filter(purgeable)
            .order(Column("lastUsedAt").asc)
            .limit(overflow)
            .fetchAll(db)
            .map(\.id)
        for id in staleIDs {
            try ClipboardItem.deleteOne(db, key: id)
        }
    }
}
