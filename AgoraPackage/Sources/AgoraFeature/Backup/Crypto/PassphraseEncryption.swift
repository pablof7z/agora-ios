import CryptoKit
import Foundation

/// Passphrase-based encryption using AES-256-GCM with PBKDF2 key derivation
/// Compatible with Voces backup format
enum PassphraseEncryption {

    // MARK: - Constants

    enum Constants {
        static let minLength = 12
        static let pbkdf2Iterations = 600_000
        static let saltLength = 16
        static let ivLength = 12  // AES-GCM standard nonce size
        static let aesKeyLength = 32  // 256 bits
    }

    // MARK: - Validation

    struct ValidationResult: Sendable {
        let valid: Bool
        let errors: [String]
    }

    /// Validate passphrase meets security requirements
    static func validateStrength(_ passphrase: String) -> ValidationResult {
        var errors: [String] = []

        if passphrase.count < Constants.minLength {
            errors.append("Passphrase must be at least \(Constants.minLength) characters long")
        }

        if !passphrase.contains(where: { $0.isUppercase }) {
            errors.append("Passphrase must contain at least one uppercase letter")
        }

        if !passphrase.contains(where: { $0.isLowercase }) {
            errors.append("Passphrase must contain at least one lowercase letter")
        }

        if !passphrase.contains(where: { $0.isNumber }) {
            errors.append("Passphrase must contain at least one number")
        }

        let symbols = CharacterSet.alphanumerics.inverted
        if passphrase.unicodeScalars.first(where: { symbols.contains($0) }) == nil {
            errors.append("Passphrase must contain at least one symbol")
        }

        return ValidationResult(valid: errors.isEmpty, errors: errors)
    }

    // MARK: - Key Derivation

    /// Derive AES-256 key from passphrase using PBKDF2-SHA256
    private static func deriveKey(from passphrase: String, salt: Data) throws -> SymmetricKey {
        guard let passphraseData = passphrase.data(using: .utf8) else {
            throw BackupError(code: .keyDerivationFailed, message: "Invalid passphrase encoding")
        }

        // Use CommonCrypto for PBKDF2 since CryptoKit doesn't have it directly
        var derivedKey = [UInt8](repeating: 0, count: Constants.aesKeyLength)

        let status = passphraseData.withUnsafeBytes { passphraseBytes in
            salt.withUnsafeBytes { saltBytes in
                CCKeyDerivationPBKDF(
                    CCPBKDFAlgorithm(kCCPBKDF2),
                    passphraseBytes.baseAddress?.assumingMemoryBound(to: Int8.self),
                    passphraseData.count,
                    saltBytes.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    salt.count,
                    CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                    UInt32(Constants.pbkdf2Iterations),
                    &derivedKey,
                    Constants.aesKeyLength
                )
            }
        }

        guard status == kCCSuccess else {
            throw BackupError(code: .keyDerivationFailed, message: "PBKDF2 key derivation failed")
        }

        return SymmetricKey(data: Data(derivedKey))
    }

    // MARK: - Encryption

    /// Encrypt data with passphrase using AES-256-GCM
    /// Returns base64-encoded string: salt || iv || ciphertext || tag
    static func encrypt(_ data: String, passphrase: String) async throws -> String {
        guard let dataBytes = data.data(using: .utf8) else {
            throw BackupError(code: .encryptionFailed, message: "Invalid data encoding")
        }

        // Generate random salt and IV
        var salt = [UInt8](repeating: 0, count: Constants.saltLength)
        var iv = [UInt8](repeating: 0, count: Constants.ivLength)

        let saltStatus = SecRandomCopyBytes(kSecRandomDefault, Constants.saltLength, &salt)
        let ivStatus = SecRandomCopyBytes(kSecRandomDefault, Constants.ivLength, &iv)

        guard saltStatus == errSecSuccess, ivStatus == errSecSuccess else {
            throw BackupError(code: .encryptionFailed, message: "Failed to generate random bytes")
        }

        let saltData = Data(salt)
        let nonce = try AES.GCM.Nonce(data: Data(iv))

        // Derive key from passphrase
        let key = try deriveKey(from: passphrase, salt: saltData)

        // Encrypt with AES-GCM
        let sealedBox = try AES.GCM.seal(dataBytes, using: key, nonce: nonce)

        // Combine: salt || iv || ciphertext || tag
        var combined = Data()
        combined.append(saltData)
        combined.append(contentsOf: iv)
        combined.append(sealedBox.ciphertext)
        combined.append(sealedBox.tag)

        return combined.base64EncodedString()
    }

    /// Decrypt base64-encoded data with passphrase
    static func decrypt(_ encryptedData: String, passphrase: String) async throws -> String {
        guard let combined = Data(base64Encoded: encryptedData) else {
            throw BackupError(code: .decryptionFailed, message: "Invalid base64 encoding")
        }

        let minLength = Constants.saltLength + Constants.ivLength + 16  // At least tag size
        guard combined.count >= minLength else {
            throw BackupError(code: .decryptionFailed, message: "Encrypted data too short")
        }

        // Extract components
        let salt = combined.prefix(Constants.saltLength)
        let ivStart = Constants.saltLength
        let ivEnd = ivStart + Constants.ivLength
        let iv = combined[ivStart..<ivEnd]
        let ciphertextAndTag = combined.suffix(from: ivEnd)

        // Tag is last 16 bytes
        let tagSize = 16
        guard ciphertextAndTag.count >= tagSize else {
            throw BackupError(code: .decryptionFailed, message: "Invalid ciphertext format")
        }

        let ciphertext = ciphertextAndTag.dropLast(tagSize)
        let tag = ciphertextAndTag.suffix(tagSize)

        // Derive key from passphrase
        let key = try deriveKey(from: passphrase, salt: salt)

        // Decrypt with AES-GCM
        let nonce = try AES.GCM.Nonce(data: iv)
        let sealedBox = try AES.GCM.SealedBox(nonce: nonce, ciphertext: ciphertext, tag: tag)
        let decryptedData = try AES.GCM.open(sealedBox, using: key)

        guard let decryptedString = String(data: decryptedData, encoding: .utf8) else {
            throw BackupError(code: .decryptionFailed, message: "Decrypted data is not valid UTF-8")
        }

        return decryptedString
    }
}

// MARK: - CommonCrypto Import

import CommonCrypto
