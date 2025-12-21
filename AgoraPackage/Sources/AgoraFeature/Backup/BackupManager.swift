import Foundation
import NDKSwiftCore
import Observation

/// Manages the backup and recovery workflow
@Observable
@MainActor
final class BackupManager {
    nonisolated(unsafe) private let ndk: NDK

    // MARK: - State

    var backupProgress: BackupProgress = .idle
    var recoveryProgress: RecoveryProgress = .idle
    var hasExistingBackup: Bool = false
    var existingMetadata: BackupMetadata?

    // MARK: - Initialization

    init(ndk: NDK) {
        self.ndk = ndk
    }

    // MARK: - Backup Flow

    /// Create encrypted shards from the private key
    func createShards(
        privateKeyHex: String,
        passphrase: String,
        config: BackupConfig
    ) async throws -> [EncryptedShard] {
        backupProgress = .creatingShards

        // Validate passphrase strength
        let validation = PassphraseEncryption.validateStrength(passphrase)
        guard validation.valid else {
            throw BackupError(code: .invalidPassphrase, message: validation.errors.joined(separator: ". "))
        }

        // Convert hex to data
        guard let secretData = Data(hexString: privateKeyHex) else {
            throw BackupError(code: .noPrivateKey, message: "Invalid private key format")
        }

        // Split using Shamir
        let shards = try ShamirSecretSharing.split(
            secret: secretData,
            threshold: config.threshold,
            totalShards: config.totalShards
        )

        // Encrypt each shard with passphrase
        var encryptedShards: [EncryptedShard] = []
        for (index, shardData) in shards.enumerated() {
            let encrypted = try await PassphraseEncryption.encrypt(
                shardData.hexString,
                passphrase: passphrase
            )

            encryptedShards.append(EncryptedShard(
                index: index + 1,  // 1-based indexing
                encryptedData: encrypted,
                totalShards: config.totalShards,
                threshold: config.threshold
            ))
        }

        return encryptedShards
    }

    /// Perform full backup: create shards, publish to trustees, save metadata
    func performBackup(
        privateKeyHex: String,
        config: BackupConfig
    ) async throws {
        do {
            // Create encrypted shards
            let shards = try await createShards(
                privateKeyHex: privateKeyHex,
                passphrase: config.passphrase,
                config: config
            )

            // Use default backup relays
            let relayURLs = BackupConstants.defaultRelays

            // Publish shards to trustees
            let publishedShards = try await ShardPublisher.publishAllShards(
                ndk: ndk,
                shards: shards,
                trustees: config.trustees,
                relays: relayURLs
            ) { [weak self] current, total in
                Task { @MainActor in
                    self?.backupProgress = .publishing(current: current, total: total)
                }
            }

            // Save metadata
            backupProgress = .savingMetadata
            _ = try await MetadataPublisher.publishBackupMetadata(
                ndk: ndk,
                publishedShards: publishedShards,
                threshold: config.threshold
            )

            backupProgress = .complete
            hasExistingBackup = true

        } catch {
            backupProgress = .error(error.localizedDescription)
            throw error
        }
    }

    // MARK: - Recovery Flow

    /// Fetch backup metadata for current user
    func fetchMetadata() async throws -> BackupMetadata? {
        recoveryProgress = .fetchingMetadata

        guard let signer = ndk.signer else {
            throw BackupError(code: .noUser, message: "No active signer")
        }

        let userPubkey = try await signer.pubkey

        let metadata = try await MetadataPublisher.fetchBackupMetadata(
            ndk: ndk,
            userPubkey: userPubkey
        )

        existingMetadata = metadata
        return metadata
    }

    /// Recover private key from shards
    func recoverKey(
        shards: [EncryptedShard],
        passphrase: String
    ) async throws -> String {
        do {
            recoveryProgress = .decrypting

            // Validate we have enough shards
            guard let firstShard = shards.first else {
                throw BackupError(code: .insufficientShards, message: "No shards provided")
            }

            let needed = firstShard.threshold
            recoveryProgress = .collectingShards(collected: shards.count, needed: needed)

            guard shards.count >= needed else {
                throw BackupError(
                    code: .insufficientShards,
                    message: "Need \(needed) shards, only have \(shards.count)"
                )
            }

            recoveryProgress = .reconstructing

            let privateKeyHex = try await RecoveryService.reconstructSecret(
                shards: shards,
                passphrase: passphrase
            )

            recoveryProgress = .complete
            return privateKeyHex

        } catch {
            recoveryProgress = .error(error.localizedDescription)
            throw error
        }
    }

    // MARK: - Status Check

    /// Check if user has an existing backup
    func checkForExistingBackup() async {
        do {
            hasExistingBackup = try await MetadataPublisher.hasExistingBackup(ndk: ndk)
            if hasExistingBackup {
                existingMetadata = try await fetchMetadata()
            }
        } catch {
            hasExistingBackup = false
        }
    }

    /// Reset progress state
    func reset() {
        backupProgress = .idle
        recoveryProgress = .idle
    }
}
