import Foundation
@preconcurrency import NDKSwiftCore

/// Publishes encrypted shards to trustees via Nostr
@MainActor
enum ShardPublisher {

    /// Publish a single shard to a trustee
    /// - Parameters:
    ///   - ndk: NDK instance for publishing
    ///   - shard: The encrypted shard to publish
    ///   - recipientPubkey: Trustee's public key
    ///   - relays: Relays to publish to
    ///   - createdAtOffset: Days to offset the timestamp (for clustering prevention)
    /// - Returns: Record of the published shard
    static func publishShard(
        ndk: NDK,
        shard: EncryptedShard,
        recipientPubkey: String,
        relays: [String],
        createdAtOffset: Int = 0
    ) async throws -> PublishedShard {
        // Generate disposable key pair for this shard
        let disposableSigner = try NDKPrivateKeySigner.generate()
        let disposablePubkey = try await disposableSigner.pubkey

        // Create shard payload
        let payload = ShardPayload(from: shard)
        let payloadData = try JSONEncoder().encode(payload)
        guard let payloadString = String(data: payloadData, encoding: .utf8) else {
            throw BackupError(code: .eventCreationFailed, message: "Failed to encode shard payload")
        }

        // Encrypt payload to recipient using NIP-44
        let encryptedContent = try await disposableSigner.encrypt(
            recipientPubkey: recipientPubkey,
            value: payloadString,
            scheme: .nip44
        )

        // Calculate timestamp with offset
        let timestamp = Int64(Date().timeIntervalSince1970) + Int64(createdAtOffset * 86400)

        // Build and sign event with disposable signer
        let event = try await NDKEventBuilder(ndk: ndk)
            .kind(BackupConstants.EventKind.shardDelivery)
            .content(encryptedContent, extractImeta: false)
            .createdAt(timestamp)
            .tag(["p", recipientPubkey])
            .build(signer: disposableSigner, generateContentTags: false)

        let eventId = event.id

        // Publish to relays
        _ = try await ndk.publish(event)

        return PublishedShard(
            eventId: eventId,
            recipientPubkey: recipientPubkey,
            relays: relays,
            shardIndex: shard.index,
            publishedAt: Int(timestamp),
            disposableKey: disposablePubkey
        )
    }

    /// Publish all shards to their respective trustees
    /// - Parameters:
    ///   - ndk: NDK instance for publishing
    ///   - shards: Encrypted shards to publish
    ///   - trustees: Trustees to receive the shards (order matches shard indices)
    ///   - relays: Relays to publish to
    ///   - onProgress: Callback for progress updates
    /// - Returns: Array of published shard records
    static func publishAllShards(
        ndk: NDK,
        shards: [EncryptedShard],
        trustees: [Trustee],
        relays: [String],
        onProgress: (@Sendable (Int, Int) -> Void)? = nil
    ) async throws -> [PublishedShard] {
        guard shards.count == trustees.count else {
            throw BackupError(
                code: .invalidShardCount,
                message: "Number of shards (\(shards.count)) must match number of trustees (\(trustees.count))"
            )
        }

        var publishedShards: [PublishedShard] = []

        for (index, shard) in shards.enumerated() {
            onProgress?(index + 1, shards.count)

            // Calculate timestamp offset to prevent clustering analysis
            let offset = calculateTimestampOffset(index: index, total: shards.count)

            let published = try await publishShard(
                ndk: ndk,
                shard: shard,
                recipientPubkey: trustees[index].pubkey,
                relays: relays,
                createdAtOffset: offset
            )

            publishedShards.append(published)

            // Small delay between publications to avoid rate limiting
            if index < shards.count - 1 {
                try await Task.sleep(nanoseconds: 500_000_000)  // 0.5 seconds
            }
        }

        return publishedShards
    }

    /// Calculate timestamp offset for a shard to prevent clustering
    private static func calculateTimestampOffset(index: Int, total: Int) -> Int {
        guard total > 1 else { return 0 }

        // Spread shards over the max offset period
        let increment = BackupConstants.Timing.maxPublishOffsetDays / max(total - 1, 1)
        return index * increment
    }
}
