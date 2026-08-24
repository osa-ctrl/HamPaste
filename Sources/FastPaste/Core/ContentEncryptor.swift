import CryptoKit
import Foundation
import Security

/// Encrypts clipboard content at rest with AES-GCM. The key lives in the
/// Keychain, never on disk next to the database — otherwise the encryption
/// would be decorative.
struct ContentEncryptor {
    private let key: SymmetricKey

    init(keyStore: some KeyStore = KeychainKeyStore()) throws {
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

/// Stores FastPaste's symmetric encryption key in the login Keychain,
/// generating one on first use.
struct KeychainKeyStore: KeyStore {
    private let service = "com.fastpaste.app.contentKey"
    private let account = "clipboardHistory"

    func loadOrCreateKey() throws -> SymmetricKey {
        if let existing = try readKey() {
            return existing
        }
        let newKey = SymmetricKey(size: .bits256)
        try store(newKey)
        return newKey
    }

    private func readKey() throws -> SymmetricKey? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        switch status {
        case errSecSuccess:
            guard let data = item as? Data else { return nil }
            return SymmetricKey(data: data)
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainError.unhandled(status)
        }
    }

    private func store(_ key: SymmetricKey) throws {
        let keyData = key.withUnsafeBytes { Data($0) }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: keyData,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError.unhandled(status)
        }
    }
}

enum KeychainError: Error {
    case unhandled(OSStatus)
}
