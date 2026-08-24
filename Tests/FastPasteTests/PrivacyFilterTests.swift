import AppKit
import XCTest
@testable import FastPaste

final class PrivacyFilterTests: XCTestCase {
    private func makeTestPasteboard() -> NSPasteboard {
        NSPasteboard(name: NSPasteboard.Name("fastpaste.tests.\(UUID().uuidString)"))
    }

    func test_blacklistedApp_isNotRecorded() {
        let filter = PrivacyFilter(blacklistedBundleIDs: ["com.example.banking"])
        let pasteboard = makeTestPasteboard()
        pasteboard.setString("hello", forType: .string)

        XCTAssertFalse(filter.shouldRecord(pasteboard: pasteboard, sourceAppBundleID: "com.example.banking"))
    }

    func test_concealedType_isNotRecorded() {
        let filter = PrivacyFilter(blacklistedBundleIDs: [])
        let pasteboard = makeTestPasteboard()
        pasteboard.declareTypes([.string, NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")], owner: nil)
        pasteboard.setString("secret", forType: .string)

        XCTAssertFalse(filter.shouldRecord(pasteboard: pasteboard, sourceAppBundleID: "com.example.passwordmanager"))
    }

    func test_regularCopy_isRecorded() {
        let filter = PrivacyFilter(blacklistedBundleIDs: [])
        let pasteboard = makeTestPasteboard()
        pasteboard.setString("hello world", forType: .string)

        XCTAssertTrue(filter.shouldRecord(pasteboard: pasteboard, sourceAppBundleID: "com.apple.TextEdit"))
    }
}
