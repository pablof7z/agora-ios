import Foundation
import NDKSwiftCore

/// Service for recovering nsec from Shamir shards
enum RecoveryService {

    /// Recover nsec from collected shards
    /// - Parameters:
    ///   - shards: Array of encrypted shards (need at least threshold)
    ///   - passphrase: User's passphrase for decrypting shards
    /// - Returns: The reconstructed private key in hex format
    static func reconstructSecret(
        shards: [EncryptedShard],
        passphrase: String
    ) async throws -> String {
        guard !shards.isEmpty else {
            throw BackupError(code: .insufficientShards, message: "No shards provided")
        }

        let threshold = shards.first!.threshold
        guard shards.count >= threshold else {
            throw BackupError(
                code: .insufficientShards,
                message: "Need at least \(threshold) shards, only have \(shards.count)"
            )
        }

        // Decrypt each shard
        var decryptedShards: [Data] = []
        for shard in shards.prefix(threshold) {
            let decryptedHex = try await PassphraseEncryption.decrypt(
                shard.encryptedData,
                passphrase: passphrase
            )

            guard let data = Data(hexString: decryptedHex) else {
                throw BackupError(code: .decryptionFailed, message: "Invalid shard data format")
            }

            decryptedShards.append(data)
        }

        // Combine shards using Shamir
        let secretData = try ShamirSecretSharing.combine(shares: decryptedShards)

        return secretData.hexString
    }

    /// Decrypt a shard payload received from a trustee
    /// - Parameters:
    ///   - encryptedContent: NIP-44 encrypted content from the shard event
    ///   - senderPubkey: Public key of the disposable signer that sent the shard
    ///   - signer: User's signer for decryption
    /// - Returns: The shard payload
    static func decryptShardPayload(
        encryptedContent: String,
        senderPubkey: String,
        signer: any NDKSigner
    ) async throws -> ShardPayload {
        // Decrypt NIP-44 content
        let decryptedContent = try await signer.decrypt(
            senderPubkey: senderPubkey,
            value: encryptedContent,
            scheme: .nip44
        )

        // Parse payload
        guard let data = decryptedContent.data(using: .utf8) else {
            throw BackupError(code: .shardFetchFailed, message: "Invalid shard payload encoding")
        }

        return try JSONDecoder().decode(ShardPayload.self, from: data)
    }

    /// Convert shard payload to encrypted shard
    static func payloadToShard(_ payload: ShardPayload) -> EncryptedShard {
        EncryptedShard(
            index: payload.index,
            encryptedData: payload.encryptedShard,
            totalShards: payload.totalShards,
            threshold: payload.threshold
        )
    }
}

// MARK: - Data Extensions

extension Data {
    /// Initialize Data from hex string
    init?(hexString: String) {
        let hex = hexString.dropFirst(hexString.hasPrefix("0x") ? 2 : 0)
        guard hex.count % 2 == 0 else { return nil }

        var data = Data(capacity: hex.count / 2)

        var index = hex.startIndex
        while index < hex.endIndex {
            let nextIndex = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<nextIndex], radix: 16) else { return nil }
            data.append(byte)
            index = nextIndex
        }

        self = data
    }

    /// Convert Data to hex string
    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}
