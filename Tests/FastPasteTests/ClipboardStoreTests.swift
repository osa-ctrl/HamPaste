import Foundation
import GRDB
import XCTest
@testable import FastPaste

final class ClipboardStoreTests: XCTestCase {
    private func makeStore(historyLimit: Int = 50) throws -> ClipboardStore {
        let dbQueue = try DatabaseQueue()
        let encryptor = try ContentEncryptor(keyStore: EphemeralKeyStore())
        return try ClipboardStore(dbQueue: dbQueue, encryptor: encryptor, historyLimit: historyLimit)
    }

    private func makeItem(text: String, pinned: Bool = false) -> ClipboardItem {
        ClipboardItem(
            type: .text,
            content: Data(text.utf8),
            previewText: text,
            sourceAppBundleID: nil,
            isPinned: pinned
        )
    }

    func test_recordAndFetch_roundTripsPlaintextContent() throws {
        let store = try makeStore()
        let item = makeItem(text: "hello world")

        try store.record(item)
        let fetched = try store.fetchAll()

        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.content, item.content)
        XCTAssertEqual(fetched.first?.previewText, "hello world")
    }

    func test_recordingSameContentTwice_bumpsExistingRowInsteadOfDuplicating() throws {
        let store = try makeStore()
        let item = makeItem(text: "same text")

        try store.record(item)
        try store.record(item)

        XCTAssertEqual(try store.fetchAll().count, 1)
    }

    func test_retentionLimit_dropsOldestUnpinnedItemsOnly() throws {
        let store = try makeStore(historyLimit: 2)
        try store.record(makeItem(text: "pinned", pinned: true))

        for i in 0..<5 {
            try store.record(makeItem(text: "item \(i)"))
        }

        let fetched = try store.fetchAll()
        // 1 pinned (never counted) + the 2 most recently used unpinned items survive.
        XCTAssertEqual(fetched.count, 3)
        XCTAssertTrue(fetched.contains { $0.previewText == "pinned" })
        XCTAssertTrue(fetched.contains { $0.previewText == "item 4" })
        XCTAssertTrue(fetched.contains { $0.previewText == "item 3" })
        XCTAssertFalse(fetched.contains { $0.previewText == "item 0" })
    }

    func test_search_filtersByPreviewText() throws {
        let store = try makeStore()
        try store.record(makeItem(text: "apple pie recipe"))
        try store.record(makeItem(text: "banana bread"))

        let results = try store.fetchAll(searchText: "apple")

        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.previewText, "apple pie recipe")
    }
}
