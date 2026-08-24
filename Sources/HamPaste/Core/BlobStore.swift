import Foundation

/// On-disk storage for large clipboard content (images, files) — a dedicated
/// blob directory instead of inlining raw bytes into the SQLite `content`
/// column.
///
/// `ClipboardStore` already dedups by `contentHash` (a re-copy of identical
/// content bumps the existing row instead of inserting a new one), which
/// means there's always at most one `ClipboardItem` row per hash — so blobs
/// are keyed and named by that same hash, and there's never more than one
/// row referencing a given blob file. That's what makes cleanup trivial: no
/// reference counting, a blob is deleted exactly when the row that names it
/// is deleted.
struct BlobStore {
    private let directory: URL

    init() {
        let dir = (try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent("HamPaste/Blobs", isDirectory: true))
            ?? URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("HamPasteBlobs", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        directory = dir
    }

    private func url(for hash: String) -> URL {
        directory.appendingPathComponent(hash, isDirectory: false)
    }

    /// `data` is expected to already be encrypted — `BlobStore` only owns
    /// *where* bytes live on disk, not their at-rest encryption, which stays
    /// `ContentEncryptor`'s job so blob files get the same protection as
    /// everything still stored inline in SQLite.
    func write(_ data: Data, hash: String) throws {
        let fileURL = url(for: hash)
        try data.write(to: fileURL, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
    }

    func read(hash: String) throws -> Data {
        try Data(contentsOf: url(for: hash))
    }

    func delete(hash: String) {
        try? FileManager.default.removeItem(at: url(for: hash))
    }
}
