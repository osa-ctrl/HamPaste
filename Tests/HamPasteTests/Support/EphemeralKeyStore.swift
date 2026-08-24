import CryptoKit
@testable import HamPaste

/// In-memory key store for tests — avoids touching the real login Keychain.
struct EphemeralKeyStore: KeyStore {
    private let key = SymmetricKey(size: .bits256)

    func loadOrCreateKey() throws -> SymmetricKey {
        key
    }
}
