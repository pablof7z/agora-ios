import Foundation
import Testing
@testable import AgoraFeature

@Suite("Backup Integration Tests")
struct BackupIntegrationTests {

    // MARK: - Full Backup Flow

    @Test("Full backup and recovery flow works")
    func testFullBackupRecoveryFlow() async throws {
        // Simulate a 32-byte private key (hex)
        let privateKeyHex = "deadbeef0123456789abcdef0123456789abcdef0123456789abcdef01234567"
        let passphrase = "MySecure123!Pass"

        // Convert to Data
        guard let secretData = Data(hexString: privateKeyHex) else {
            Issue.record("Failed to parse hex string")
            return
        }

        // Step 1: Split secret using Shamir
        let shares = try ShamirSecretSharing.split(
            secret: secretData,
            threshold: 2,
            totalShards: 3
        )

        #expect(shares.count == 3)

        // Step 2: Encrypt each shard with passphrase
        var encryptedShards: [EncryptedShard] = []
        for (index, shareData) in shares.enumerated() {
            let encrypted = try await PassphraseEncryption.encrypt(
                shareData.hexString,
                passphrase: passphrase
            )

            encryptedShards.append(EncryptedShard(
                index: index + 1,
                encryptedData: encrypted,
                totalShards: 3,
                threshold: 2
            ))
        }

        #expect(encryptedShards.count == 3)

        // Step 3: Decrypt threshold shards
        var decryptedShards: [Data] = []
        for shard in encryptedShards.prefix(2) {
            let decryptedHex = try await PassphraseEncryption.decrypt(
                shard.encryptedData,
                passphrase: passphrase
            )

            guard let data = Data(hexString: decryptedHex) else {
                Issue.record("Failed to parse decrypted hex")
                return
            }
            decryptedShards.append(data)
        }

        // Step 4: Combine shards to recover secret
        let recoveredData = try ShamirSecretSharing.combine(shares: decryptedShards)
        let recoveredHex = recoveredData.hexString

        #expect(recoveredHex == privateKeyHex)
    }

    @Test("Recovery fails with wrong passphrase")
    func testRecoveryFailsWithWrongPassphrase() async throws {
        let privateKeyHex = "abcd1234abcd1234abcd1234abcd1234abcd1234abcd1234abcd1234abcd1234"
        let correctPassphrase = "CorrectPass123!"
        let wrongPassphrase = "WrongPass123!!"

        guard let secretData = Data(hexString: privateKeyHex) else {
            Issue.record("Failed to parse hex string")
            return
        }

        // Create encrypted shards with correct passphrase
        let shares = try ShamirSecretSharing.split(
            secret: secretData,
            threshold: 2,
            totalShards: 3
        )

        var encryptedShards: [EncryptedShard] = []
        for (index, shareData) in shares.enumerated() {
            let encrypted = try await PassphraseEncryption.encrypt(
                shareData.hexString,
                passphrase: correctPassphrase
            )
            encryptedShards.append(EncryptedShard(
                index: index + 1,
                encryptedData: encrypted,
                totalShards: 3,
                threshold: 2
            ))
        }

        // Try to decrypt with wrong passphrase
        await #expect(throws: BackupError.self) {
            _ = try await PassphraseEncryption.decrypt(
                encryptedShards[0].encryptedData,
                passphrase: wrongPassphrase
            )
        }
    }

    @Test("Recovery works with any valid subset of shards")
    func testRecoveryWithDifferentShardSubsets() async throws {
        let privateKeyHex = "1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef"
        let passphrase = "TestPass123!@#"

        guard let secretData = Data(hexString: privateKeyHex) else {
            Issue.record("Failed to parse hex string")
            return
        }

        // Create 5 shards with threshold 3
        let shares = try ShamirSecretSharing.split(
            secret: secretData,
            threshold: 3,
            totalShards: 5
        )

        // Encrypt all shards
        var encryptedShards: [EncryptedShard] = []
        for (index, shareData) in shares.enumerated() {
            let encrypted = try await PassphraseEncryption.encrypt(
                shareData.hexString,
                passphrase: passphrase
            )
            encryptedShards.append(EncryptedShard(
                index: index + 1,
                encryptedData: encrypted,
                totalShards: 5,
                threshold: 3
            ))
        }

        // Test different combinations of 3 shards
        let combinations: [[Int]] = [
            [0, 1, 2],
            [0, 1, 4],
            [1, 2, 3],
            [2, 3, 4],
            [0, 2, 4],
        ]

        for combo in combinations {
            var decryptedShards: [Data] = []
            for idx in combo {
                let decryptedHex = try await PassphraseEncryption.decrypt(
                    encryptedShards[idx].encryptedData,
                    passphrase: passphrase
                )
                guard let data = Data(hexString: decryptedHex) else {
                    Issue.record("Failed to parse decrypted hex for combo \(combo)")
                    return
                }
                decryptedShards.append(data)
            }

            let recovered = try ShamirSecretSharing.combine(shares: decryptedShards)
            #expect(recovered.hexString == privateKeyHex, "Failed for combination \(combo)")
        }
    }

    // MARK: - BackupConfig Validation

    @Test("BackupConfig validates correctly")
    func testBackupConfigValidation() {
        let validConfig = BackupConfig(
            threshold: 2,
            totalShards: 3,
            trustees: [
                Trustee(pubkey: "pub1", selected: true),
                Trustee(pubkey: "pub2", selected: true),
                Trustee(pubkey: "pub3", selected: true),
            ],
            passphrase: "ValidPass123!"
        )

        #expect(validConfig.isValid)

        let invalidThreshold = BackupConfig(
            threshold: 4,
            totalShards: 3,
            trustees: [
                Trustee(pubkey: "pub1", selected: true),
                Trustee(pubkey: "pub2", selected: true),
                Trustee(pubkey: "pub3", selected: true),
            ],
            passphrase: "ValidPass123!"
        )

        #expect(!invalidThreshold.isValid)

        let wrongTrusteeCount = BackupConfig(
            threshold: 2,
            totalShards: 3,
            trustees: [
                Trustee(pubkey: "pub1", selected: true),
                Trustee(pubkey: "pub2", selected: true),
            ],
            passphrase: "ValidPass123!"
        )

        #expect(!wrongTrusteeCount.isValid)

        let emptyPassphrase = BackupConfig(
            threshold: 2,
            totalShards: 3,
            trustees: [
                Trustee(pubkey: "pub1", selected: true),
                Trustee(pubkey: "pub2", selected: true),
                Trustee(pubkey: "pub3", selected: true),
            ],
            passphrase: ""
        )

        #expect(!emptyPassphrase.isValid)
    }

    // MARK: - EncryptedShard Codable

    @Test("EncryptedShard encodes and decodes correctly")
    func testEncryptedShardCodable() throws {
        let shard = EncryptedShard(
            index: 1,
            encryptedData: "base64encodeddata==",
            totalShards: 5,
            threshold: 3
        )

        let encoder = JSONEncoder()
        let data = try encoder.encode(shard)

        let decoder = JSONDecoder()
        let decoded = try decoder.decode(EncryptedShard.self, from: data)

        #expect(decoded == shard)
    }

    // MARK: - BackupMetadata

    @Test("BackupMetadata creates from published shards")
    func testBackupMetadataCreation() {
        let publishedShards = [
            PublishedShard(
                eventId: "event1",
                recipientPubkey: "pub1",
                relays: ["wss://relay1"],
                shardIndex: 1,
                publishedAt: 1234567890,
                disposableKey: "key1"
            ),
            PublishedShard(
                eventId: "event2",
                recipientPubkey: "pub2",
                relays: ["wss://relay2"],
                shardIndex: 2,
                publishedAt: 1234567891,
                disposableKey: "key2"
            ),
            PublishedShard(
                eventId: "event3",
                recipientPubkey: "pub3",
                relays: ["wss://relay3"],
                shardIndex: 3,
                publishedAt: 1234567892,
                disposableKey: "key3"
            ),
        ]

        let metadata = BackupMetadata.from(publishedShards: publishedShards, threshold: 2)

        #expect(metadata.version == 1)
        #expect(metadata.threshold == 2)
        #expect(metadata.totalShards == 3)
        #expect(metadata.trustees.count == 3)
        #expect(metadata.shardEvents.count == 3)
    }

    @Test("BackupMetadata encodes and decodes correctly")
    func testBackupMetadataCodable() throws {
        let metadata = BackupMetadata(
            threshold: 2,
            totalShards: 3,
            trustees: [
                BackupMetadata.TrusteeInfo(pubkey: "pub1", shardIndex: 1),
                BackupMetadata.TrusteeInfo(pubkey: "pub2", shardIndex: 2),
            ],
            shardEvents: []
        )

        let encoder = JSONEncoder()
        let data = try encoder.encode(metadata)

        let decoder = JSONDecoder()
        let decoded = try decoder.decode(BackupMetadata.self, from: data)

        #expect(decoded.threshold == metadata.threshold)
        #expect(decoded.totalShards == metadata.totalShards)
        #expect(decoded.trustees.count == metadata.trustees.count)
    }

    // MARK: - Data Hex Extensions

    @Test("Data hex conversion works correctly")
    func testDataHexConversion() {
        let original = "deadbeef0123456789abcdef"

        guard let data = Data(hexString: original) else {
            Issue.record("Failed to parse hex string")
            return
        }

        let converted = data.hexString

        #expect(converted == original)
    }

    @Test("Invalid hex string returns nil")
    func testInvalidHexString() {
        #expect(Data(hexString: "not hex") == nil)
        #expect(Data(hexString: "xyz") == nil)
        #expect(Data(hexString: "123") == nil)  // odd length
    }

    @Test("Empty hex string returns empty data")
    func testEmptyHexString() {
        let data = Data(hexString: "")
        #expect(data != nil)
        #expect(data?.count == 0)
    }
}
