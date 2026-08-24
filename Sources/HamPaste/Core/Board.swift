import Foundation
import GRDB
import SwiftUI

/// A user-created named collection ("pinboard") clipboard items can be
/// filed into, shown as a tab above the history ribbon alongside the
/// default, unfiltered "Clipboard" view. An item belongs to at most one
/// board at a time — simpler than many-to-many, and covers the common
/// "sort into a few buckets" use case without a join table.
struct Board: Identifiable, Codable, Equatable, FetchableRecord, PersistableRecord {
    var id: UUID
    var name: String
    /// Name of a `HamPastePalette` accent (`"gold"`, `"leather"`, `"blush"`,
    /// `"espresso"`) — stored as a string since GRDB can't persist `Color`.
    var colorTag: String
    var sortOrder: Int
    var createdAt: Date

    static let databaseTableName = "board"

    init(id: UUID = UUID(), name: String, colorTag: String, sortOrder: Int, createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.colorTag = colorTag
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }

    var color: Color {
        Self.color(forTag: colorTag)
    }

    /// The accents offered when creating a board, in the order shown in the
    /// color picker.
    static let colorTags = ["leather", "gold", "blush", "espresso"]

    static func color(forTag tag: String) -> Color {
        switch tag {
        case "gold": HamPastePalette.gold
        case "blush": HamPastePalette.blush
        case "espresso": HamPastePalette.espresso
        default: HamPastePalette.leather
        }
    }
}
