import Foundation
import Testing
@testable import AgoraFeature

@Suite("Passphrase Encryption Tests")
struct PassphraseEncryptionTests {

    // MARK: - Passphrase Validation

    @Test("Valid passphrase passes validation")
    func testValidPassphrase() {
        let passphrase = "MySecure123!Pass"
        let result = PassphraseEncryption.validateStrength(passphrase)

        #expect(result.valid)
        #expect(result.errors.isEmpty)
    }

    @Test("Short passphrase fails validation")
    func testShortPassphrase() {
        let passphrase = "Short1!"
        let result = PassphraseEncryption.validateStrength(passphrase)

        #expect(!result.valid)
        #expect(result.errors.contains { $0.contains("12 characters") })
    }

    @Test("Missing uppercase fails validation")
    func testMissingUppercase() {
        let passphrase = "nouppercase123!"
        let result = PassphraseEncryption.validateStrength(passphrase)

        #expect(!result.valid)
        #expect(result.errors.contains { $0.contains("uppercase") })
    }

    @Test("Missing lowercase fails validation")
    func testMissingLowercase() {
        let passphrase = "NOLOWERCASE123!"
        let result = PassphraseEncryption.validateStrength(passphrase)

        #expect(!result.valid)
        #expect(result.errors.contains { $0.contains("lowercase") })
    }

    @Test("Missing number fails validation")
    func testMissingNumber() {
        let passphrase = "NoNumbersHere!!"
        let result = PassphraseEncryption.validateStrength(passphrase)

        #expect(!result.valid)
        #expect(result.errors.contains { $0.contains("number") })
    }

    @Test("Missing symbol fails validation")
    func testMissingSymbol() {
        let passphrase = "NoSymbolsHere123"
        let result = PassphraseEncryption.validateStrength(passphrase)

        #expect(!result.valid)
        #expect(result.errors.contains { $0.contains("symbol") })
    }

    @Test("Multiple missing requirements reported")
    func testMultipleMissingRequirements() {
        let passphrase = "short"
        let result = PassphraseEncryption.validateStrength(passphrase)

        #expect(!result.valid)
        #expect(result.errors.count > 1)
    }

    @Test("Exactly 12 character passphrase is valid")
    func testMinimumLength() {
        let passphrase = "Abcdefgh12!@"  // exactly 12 chars
        let result = PassphraseEncryption.validateStrength(passphrase)

        #expect(result.valid)
    }

    // MARK: - Encryption/Decryption Round Trip

    @Test("Encrypt and decrypt recovers original data")
    func testEncryptDecryptRoundTrip() async throws {
        let plaintext = "This is a secret message"
        let passphrase = "MySecure123!Pass"

        let encrypted = try await PassphraseEncryption.encrypt(plaintext, passphrase: passphrase)
        let decrypted = try await PassphraseEncryption.decrypt(encrypted, passphrase: passphrase)

        #expect(decrypted == plaintext)
    }

    @Test("Encrypt and decrypt works with hex string")
    func testHexStringRoundTrip() async throws {
        let hexString = "deadbeef0123456789abcdef"
        let passphrase = "TestPass123!@#"

        let encrypted = try await PassphraseEncryption.encrypt(hexString, passphrase: passphrase)
        let decrypted = try await PassphraseEncryption.decrypt(encrypted, passphrase: passphrase)

        #expect(decrypted == hexString)
    }

    @Test("Encrypted output is base64 encoded")
    func testOutputIsBase64() async throws {
        let plaintext = "test"
        let passphrase = "MySecure123!Pass"

        let encrypted = try await PassphraseEncryption.encrypt(plaintext, passphrase: passphrase)

        // Should be valid base64
        #expect(Data(base64Encoded: encrypted) != nil)
    }

    @Test("Encrypted output is different each time (random IV/salt)")
    func testRandomIVAndSalt() async throws {
        let plaintext = "same message"
        let passphrase = "MySecure123!Pass"

        let encrypted1 = try await PassphraseEncryption.encrypt(plaintext, passphrase: passphrase)
        let encrypted2 = try await PassphraseEncryption.encrypt(plaintext, passphrase: passphrase)

        #expect(encrypted1 != encrypted2)
    }

    @Test("Wrong passphrase fails decryption")
    func testWrongPassphrase() async throws {
        let plaintext = "secret data"
        let correctPassphrase = "CorrectPass123!"
        let wrongPassphrase = "WrongPass123!!"

        let encrypted = try await PassphraseEncryption.encrypt(plaintext, passphrase: correctPassphrase)

        await #expect(throws: BackupError.self) {
            _ = try await PassphraseEncryption.decrypt(encrypted, passphrase: wrongPassphrase)
        }
    }

    @Test("Invalid base64 fails decryption")
    func testInvalidBase64() async throws {
        let invalidBase64 = "not valid base64!!!"
        let passphrase = "MySecure123!Pass"

        await #expect(throws: BackupError.self) {
            _ = try await PassphraseEncryption.decrypt(invalidBase64, passphrase: passphrase)
        }
    }

    @Test("Truncated ciphertext fails decryption")
    func testTruncatedCiphertext() async throws {
        let plaintext = "test message"
        let passphrase = "MySecure123!Pass"

        let encrypted = try await PassphraseEncryption.encrypt(plaintext, passphrase: passphrase)

        // Truncate the encrypted data
        if let data = Data(base64Encoded: encrypted) {
            let truncated = data.prefix(10).base64EncodedString()

            await #expect(throws: BackupError.self) {
                _ = try await PassphraseEncryption.decrypt(truncated, passphrase: passphrase)
            }
        }
    }

    // MARK: - Special Characters

    @Test("Unicode content encrypts correctly")
    func testUnicodeContent() async throws {
        let plaintext = "Hello 🔐 World! 日本語 🎉"
        let passphrase = "Unicode123!Pass"

        let encrypted = try await PassphraseEncryption.encrypt(plaintext, passphrase: passphrase)
        let decrypted = try await PassphraseEncryption.decrypt(encrypted, passphrase: passphrase)

        #expect(decrypted == plaintext)
    }

    @Test("Unicode passphrase works")
    func testUnicodePassphrase() async throws {
        let plaintext = "secret"
        let passphrase = "Pässwörd123!日"

        let encrypted = try await PassphraseEncryption.encrypt(plaintext, passphrase: passphrase)
        let decrypted = try await PassphraseEncryption.decrypt(encrypted, passphrase: passphrase)

        #expect(decrypted == plaintext)
    }

    @Test("Empty string encrypts correctly")
    func testEmptyString() async throws {
        let plaintext = ""
        let passphrase = "MySecure123!Pass"

        let encrypted = try await PassphraseEncryption.encrypt(plaintext, passphrase: passphrase)
        let decrypted = try await PassphraseEncryption.decrypt(encrypted, passphrase: passphrase)

        #expect(decrypted == plaintext)
    }

    @Test("Long content encrypts correctly")
    func testLongContent() async throws {
        let plaintext = String(repeating: "a", count: 10000)
        let passphrase = "MySecure123!Pass"

        let encrypted = try await PassphraseEncryption.encrypt(plaintext, passphrase: passphrase)
        let decrypted = try await PassphraseEncryption.decrypt(encrypted, passphrase: passphrase)

        #expect(decrypted == plaintext)
    }
}
