import Foundation

// MARK: - Configuration Constants

enum BackupConstants {
    enum Shard {
        static let minThreshold = 2
        static let maxThreshold = 5
        static let minTotalShards = 3
        static let maxTotalShards = 10
    }

    enum EventKind {
        static let shardDelivery = 3  // Stealth - looks like contact list
        static let metadata = 1115    // Self-encrypted backup metadata
        static let dTag = "key-backup"
    }

    enum Timing {
        static let maxPublishOffsetDays = 2
        static let offsetIncrementDays = 3
        static let maxRelays = 5
    }

    static let defaultRelays: [String] = [
        "wss://relay.damus.io",
        "wss://relay.nostr.band",
        "wss://nos.lol",
        "wss://relay.primal.net",
        "wss://nostr.wine"
    ]
}

// MARK: - Trustee

/// A trusted contact who will receive a shard of the backup
struct Trustee: Sendable, Identifiable, Equatable, Hashable {
    let pubkey: String
    var name: String?
    var nip05: String?
    var selected: Bool

    var id: String { pubkey }

    init(pubkey: String, name: String? = nil, nip05: String? = nil, selected: Bool = false) {
        self.pubkey = pubkey
        self.name = name
        self.nip05 = nip05
        self.selected = selected
    }
}

// MARK: - Backup Configuration

/// Configuration for creating a new backup
struct BackupConfig: Sendable {
    let threshold: Int
    let totalShards: Int
    let trustees: [Trustee]
    let passphrase: String

    var isValid: Bool {
        threshold >= BackupConstants.Shard.minThreshold &&
        threshold <= BackupConstants.Shard.maxThreshold &&
        totalShards >= BackupConstants.Shard.minTotalShards &&
        totalShards <= BackupConstants.Shard.maxTotalShards &&
        threshold <= totalShards &&
        trustees.count == totalShards &&
        !passphrase.isEmpty
    }
}

// MARK: - Encrypted Shard

/// A single encrypted shard of the secret
struct EncryptedShard: Sendable, Codable, Equatable {
    let index: Int
    let encryptedData: String
    let totalShards: Int
    let threshold: Int

    enum CodingKeys: String, CodingKey {
        case index
        case encryptedData
        case totalShards
        case threshold
    }
}

// MARK: - Published Shard

/// Record of a shard that has been published to Nostr
struct PublishedShard: Sendable, Equatable {
    let eventId: String
    let recipientPubkey: String
    let relays: [String]
    let shardIndex: Int
    let publishedAt: Int
    let disposableKey: String
}

// MARK: - Backup Metadata

/// Metadata about a backup, stored encrypted on Nostr
struct BackupMetadata: Sendable, Codable, Equatable {
    let version: Int
    let createdAt: Int
    let threshold: Int
    let totalShards: Int
    let trustees: [TrusteeInfo]
    let shardEvents: [ShardEventInfo]

    struct TrusteeInfo: Sendable, Codable, Equatable {
        let pubkey: String
        let shardIndex: Int
    }

    struct ShardEventInfo: Sendable, Codable, Equatable {
        let eventId: String
        let recipientPubkey: String
        let relays: [String]
        let shardIndex: Int
        let publishedAt: Int
    }

    init(
        threshold: Int,
        totalShards: Int,
        trustees: [TrusteeInfo],
        shardEvents: [ShardEventInfo]
    ) {
        self.version = 1
        self.createdAt = Int(Date().timeIntervalSince1970)
        self.threshold = threshold
        self.totalShards = totalShards
        self.trustees = trustees
        self.shardEvents = shardEvents
    }

    /// Create metadata from published shards
    static func from(publishedShards: [PublishedShard], threshold: Int) -> BackupMetadata {
        let trustees = publishedShards.map { shard in
            TrusteeInfo(pubkey: shard.recipientPubkey, shardIndex: shard.shardIndex)
        }

        let shardEvents = publishedShards.map { shard in
            ShardEventInfo(
                eventId: shard.eventId,
                recipientPubkey: shard.recipientPubkey,
                relays: shard.relays,
                shardIndex: shard.shardIndex,
                publishedAt: shard.publishedAt
            )
        }

        return BackupMetadata(
            threshold: threshold,
            totalShards: publishedShards.count,
            trustees: trustees,
            shardEvents: shardEvents
        )
    }
}

// MARK: - Shard Payload

/// Payload sent to trustees containing the encrypted shard
struct ShardPayload: Sendable, Codable {
    let encryptedShard: String
    let index: Int
    let threshold: Int
    let totalShards: Int

    init(from shard: EncryptedShard) {
        self.encryptedShard = shard.encryptedData
        self.index = shard.index
        self.threshold = shard.threshold
        self.totalShards = shard.totalShards
    }
}

// MARK: - Backup Progress

/// Progress state for backup operations
enum BackupProgress: Sendable, Equatable {
    case idle
    case creatingShards
    case publishing(current: Int, total: Int)
    case savingMetadata
    case complete
    case error(String)

    var description: String {
        switch self {
        case .idle:
            return "Ready"
        case .creatingShards:
            return "Creating encrypted shards..."
        case .publishing(let current, let total):
            return "Publishing shard \(current) of \(total)..."
        case .savingMetadata:
            return "Saving backup metadata..."
        case .complete:
            return "Backup complete!"
        case .error(let message):
            return "Error: \(message)"
        }
    }

    var isInProgress: Bool {
        switch self {
        case .creatingShards, .publishing, .savingMetadata:
            return true
        default:
            return false
        }
    }
}

// MARK: - Recovery Progress

/// Progress state for recovery operations
enum RecoveryProgress: Sendable, Equatable {
    case idle
    case fetchingMetadata
    case collectingShards(collected: Int, needed: Int)
    case decrypting
    case reconstructing
    case complete
    case error(String)

    var description: String {
        switch self {
        case .idle:
            return "Ready"
        case .fetchingMetadata:
            return "Fetching backup information..."
        case .collectingShards(let collected, let needed):
            return "Collected \(collected) of \(needed) shards..."
        case .decrypting:
            return "Decrypting shards..."
        case .reconstructing:
            return "Reconstructing your key..."
        case .complete:
            return "Recovery complete!"
        case .error(let message):
            return "Error: \(message)"
        }
    }

    var isInProgress: Bool {
        switch self {
        case .fetchingMetadata, .collectingShards, .decrypting, .reconstructing:
            return true
        default:
            return false
        }
    }
}
