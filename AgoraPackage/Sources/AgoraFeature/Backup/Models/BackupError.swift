import Foundation

/// Error codes for backup operations
enum BackupErrorCode: String, Sendable {
    case noUser
    case noPrivateKey
    case invalidPassphrase
    case invalidPubkey
    case duplicateTrustee
    case maxTrusteesExceeded
    case encryptionFailed
    case decryptionFailed
    case keyDerivationFailed
    case shamirSplitFailed
    case shamirJoinFailed
    case eventCreationFailed
    case eventSigningFailed
    case eventPublishingFailed
    case metadataPublishingFailed
    case metadataFetchFailed
    case shardFetchFailed
    case invalidThreshold
    case invalidShardCount
    case insufficientShards
    case invalidShardFormat
    case unknownError
}

/// Error type for backup operations
struct BackupError: Error, LocalizedError, Sendable {
    let code: BackupErrorCode
    let message: String
    let cause: Error?

    init(code: BackupErrorCode, message: String, cause: Error? = nil) {
        self.code = code
        self.message = message
        self.cause = cause
    }

    var errorDescription: String? { message }

    var userMessage: String {
        switch code {
        case .noUser:
            return "You must be logged in to perform this operation"
        case .noPrivateKey:
            return "No private key available for backup"
        case .invalidPassphrase:
            return "Passphrase does not meet security requirements"
        case .invalidPubkey:
            return "Invalid public key format"
        case .duplicateTrustee:
            return "This person is already selected as a trustee"
        case .maxTrusteesExceeded:
            return "Maximum number of trustees exceeded"
        case .encryptionFailed:
            return "Failed to encrypt data"
        case .decryptionFailed:
            return "Failed to decrypt data. Check your passphrase"
        case .keyDerivationFailed:
            return "Failed to derive encryption key"
        case .shamirSplitFailed:
            return "Failed to split secret into shards"
        case .shamirJoinFailed:
            return "Failed to reconstruct secret from shards"
        case .eventCreationFailed:
            return "Failed to create backup event"
        case .eventSigningFailed:
            return "Failed to sign backup event"
        case .eventPublishingFailed:
            return "Failed to publish backup to relays"
        case .metadataPublishingFailed:
            return "Failed to save backup metadata"
        case .metadataFetchFailed:
            return "Failed to retrieve backup metadata"
        case .shardFetchFailed:
            return "Failed to retrieve backup shards"
        case .invalidThreshold:
            return "Invalid threshold configuration"
        case .invalidShardCount:
            return "Invalid number of shards"
        case .insufficientShards:
            return "Not enough shards to recover your key"
        case .invalidShardFormat:
            return "Invalid shard data format"
        case .unknownError:
            return "An unexpected error occurred"
        }
    }

    static func from(_ error: Error, code: BackupErrorCode, message: String) -> BackupError {
        BackupError(code: code, message: message, cause: error)
    }
}
