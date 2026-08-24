import CryptoKit
import Foundation

/// Encrypts clipboard content at rest with AES-GCM.
struct ContentEncryptor {
    private let key: SymmetricKey

    init(keyStore: some KeyStore = FileKeyStore()) throws {
        self.key = try keyStore.loadOrCreateKey()
    }

    func encrypt(_ plaintext: Data) throws -> Data {
        let sealed = try AES.GCM.seal(plaintext, using: key)
        guard let combined = sealed.combined else {
            throw ContentEncryptorError.sealingFailed
        }
        return combined
    }

    func decrypt(_ ciphertext: Data) throws -> Data {
        let box = try AES.GCM.SealedBox(combined: ciphertext)
        return try AES.GCM.open(box, using: key)
    }
}

enum ContentEncryptorError: Error {
    case sealingFailed
}

protocol KeyStore {
    func loadOrCreateKey() throws -> SymmetricKey
}

/// Stores HamPaste's symmetric encryption key in a permissions-locked file
/// under Application Support (owner read/write only, 0600) instead of the
/// Keychain.
///
/// The Keychain was the original design, but its "trust this app" ACL is
/// keyed to the app's exact code signature. Ad-hoc signing (`codesign -s -`,
/// what the app gets without a paid Developer ID) hashes the *binary
/// contents*, so every rebuild during development looked like a "new" app to
/// Keychain and re-prompted for the login password on every single launch —
/// unworkable while iterating. A real Developer ID certificate fixes this
/// permanently (the ACL trusts the certificate/team, not exact bytes), so
/// switch back to `KeychainKeyStore` once the app is signed for real
/// distribution — file-based storage is a fine local threat model in the
/// meantime (normal Unix permissions, readable only by this user account).
struct FileKeyStore: KeyStore {
    private let fileURL: URL

    init() {
        let dir = (try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent("HamPaste", isDirectory: true)) ?? URL(fileURLWithPath: NSTemporaryDirectory())
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("contentKey", isDirectory: false)
    }

    func loadOrCreateKey() throws -> SymmetricKey {
        if let data = try? Data(contentsOf: fileURL), data.count == 32 {
            return SymmetricKey(data: data)
        }
        let newKey = SymmetricKey(size: .bits256)
        let keyData = newKey.withUnsafeBytes { Data($0) }
        try keyData.write(to: fileURL, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
        return newKey
    }
}
