import Foundation
import XCTest
@testable import FastPaste

final class ContentEncryptorTests: XCTestCase {
    func test_encryptThenDecrypt_returnsOriginalPlaintext() throws {
        let encryptor = try ContentEncryptor(keyStore: EphemeralKeyStore())
        let plaintext = Data("clip content".utf8)

        let ciphertext = try encryptor.encrypt(plaintext)
        XCTAssertNotEqual(ciphertext, plaintext)

        let decrypted = try encryptor.decrypt(ciphertext)
        XCTAssertEqual(decrypted, plaintext)
    }
}
