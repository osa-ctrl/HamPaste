import CryptoKit
import Foundation
import GRDB

enum ClipboardItemType: String, Codable, CaseIterable, DatabaseValueConvertible {
    case text
    case richText
    case image
    case file
    case url
}

struct ClipboardItem: Identifiable, Codable, Equatable, FetchableRecord, PersistableRecord {
    var id: UUID
    var type: ClipboardItemType
    var content: Data
    var previewText: String
    var sourceAppBundleID: String?
    var createdAt: Date
    var lastUsedAt: Date
    var isPinned: Bool
    var contentHash: String
    var sizeBytes: Int
    /// The board this item is filed into, if any. Treated the same as
    /// `isPinned` for retention purposes — a boarded item never ages out.
    var boardID: UUID?

    static let databaseTableName = "clipItem"

    init(
        id: UUID = UUID(),
        type: ClipboardItemType,
        content: Data,
        previewText: String,
        sourceAppBundleID: String?,
        createdAt: Date = Date(),
        lastUsedAt: Date = Date(),
        isPinned: Bool = false,
        boardID: UUID? = nil
    ) {
        self.id = id
        self.type = type
        self.content = content
        self.previewText = previewText
        self.sourceAppBundleID = sourceAppBundleID
        self.createdAt = createdAt
        self.lastUsedAt = lastUsedAt
        self.isPinned = isPinned
        self.contentHash = ContentHasher.hash(content)
        self.sizeBytes = content.count
        self.boardID = boardID
    }
}

enum ContentHasher {
    static func hash(_ data: Data) -> String {
        SHA256.hash(data: data)
            .map { String(format: "%02x", $0) }
            .joined()
    }
}
