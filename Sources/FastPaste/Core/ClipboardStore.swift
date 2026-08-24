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
        ).appendingPathComponent("FastPaste", isDirectory: true)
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

    func fetchAll(searchText: String? = nil) throws -> [ClipboardItem] {
        try dbQueue.read { db in
            var request = ClipboardItem
                .order(Column("isPinned").desc, Column("lastUsedAt").desc)
            if let searchText, !searchText.isEmpty {
                request = request.filter(Column("previewText").like("%\(searchText)%"))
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

    /// Deletes the oldest unpinned items once the unpinned count exceeds
    /// `historyLimit`. Pinned items never count against the limit.
    private func enforceRetentionLimit(_ db: Database) throws {
        let unpinnedCount = try ClipboardItem.filter(Column("isPinned") == false).fetchCount(db)
        guard unpinnedCount > historyLimit else { return }

        let overflow = unpinnedCount - historyLimit
        let staleIDs = try ClipboardItem
            .filter(Column("isPinned") == false)
            .order(Column("lastUsedAt").asc)
            .limit(overflow)
            .fetchAll(db)
            .map(\.id)
        for id in staleIDs {
            try ClipboardItem.deleteOne(db, key: id)
        }
    }
}
