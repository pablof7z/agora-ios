import Foundation
@preconcurrency import NDKSwiftCore

/// Publishes and fetches backup metadata via Nostr
@MainActor
enum MetadataPublisher {

    /// Publish backup metadata as a self-encrypted kind 1115 event
    /// - Parameters:
    ///   - ndk: NDK instance for publishing
    ///   - publishedShards: Array of published shard records
    ///   - threshold: Minimum shards needed for recovery
    /// - Returns: Event ID of the published metadata
    static func publishBackupMetadata(
        ndk: NDK,
        publishedShards: [PublishedShard],
        threshold: Int
    ) async throws -> String {
        guard let signer = ndk.signer else {
            throw BackupError(code: .noUser, message: "No active signer")
        }

        let userPubkey = try await signer.pubkey

        // Create metadata
        let metadata = BackupMetadata.from(publishedShards: publishedShards, threshold: threshold)

        // Encode metadata to JSON
        let metadataData = try JSONEncoder().encode(metadata)
        guard let metadataString = String(data: metadataData, encoding: .utf8) else {
            throw BackupError(code: .metadataPublishingFailed, message: "Failed to encode metadata")
        }

        // Self-encrypt metadata using NIP-44
        let encryptedMetadata = try await signer.encrypt(
            recipientPubkey: userPubkey,
            value: metadataString,
            scheme: .nip44
        )

        // Publish as kind 1115 event with d-tag
        let (event, _) = try await ndk.publish { builder in
            builder
                .kind(BackupConstants.EventKind.metadata)
                .content(encryptedMetadata, extractImeta: false)
                .tag(["d", BackupConstants.EventKind.dTag])
        }

        return event.id
    }

    /// Fetch backup metadata for a user
    /// - Parameters:
    ///   - ndk: NDK instance for fetching
    ///   - userPubkey: Public key of the user whose metadata to fetch
    /// - Returns: Decrypted backup metadata, or nil if not found
    static func fetchBackupMetadata(
        ndk: NDK,
        userPubkey: String
    ) async throws -> BackupMetadata? {
        guard let signer = ndk.signer else {
            throw BackupError(code: .noUser, message: "No active signer")
        }

        // Create filter for kind 1115 events with d-tag "key-backup"
        var filter = NDKFilter(
            authors: [userPubkey],
            kinds: [BackupConstants.EventKind.metadata]
        )
        filter.addTagFilter("d", values: [BackupConstants.EventKind.dTag])

        let subscription = ndk.subscribe(filter: filter, cachePolicy: .cacheWithNetwork)

        // Find the most recent metadata event
        var latestEvent: NDKEvent?
        for await event in subscription.eventsUntilEOSE {
            if latestEvent == nil || event.createdAt > latestEvent!.createdAt {
                latestEvent = event
            }
        }

        guard let event = latestEvent else {
            return nil
        }

        // Decrypt the content (self-encrypted)
        let decryptedContent = try await signer.decrypt(
            senderPubkey: userPubkey,
            value: event.content,
            scheme: .nip44
        )

        // Parse metadata
        guard let data = decryptedContent.data(using: .utf8) else {
            throw BackupError(code: .metadataFetchFailed, message: "Invalid metadata encoding")
        }

        return try JSONDecoder().decode(BackupMetadata.self, from: data)
    }

    /// Check if a backup exists for the current user
    /// - Parameter ndk: NDK instance
    /// - Returns: True if a backup metadata event exists
    static func hasExistingBackup(ndk: NDK) async throws -> Bool {
        guard let signer = ndk.signer else {
            return false
        }

        let userPubkey = try await signer.pubkey

        var filter = NDKFilter(
            authors: [userPubkey],
            kinds: [BackupConstants.EventKind.metadata],
            limit: 1
        )
        filter.addTagFilter("d", values: [BackupConstants.EventKind.dTag])

        let subscription = ndk.subscribe(filter: filter, cachePolicy: .cacheWithNetwork)

        for await _ in subscription.eventsUntilEOSE {
            return true
        }

        return false
    }
}
