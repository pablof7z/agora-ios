import Foundation

public enum AgoraConstants {
    // Community relays
    public static let venezuelaRelay = "wss://ve.agorawlc.com/"
    public static let nicaraguaRelay = "wss://ni.agorawlc.com/"
    public static let zimbabweRelay = "wss://zw.agorawlc.com/"

    public static let communityRelays: [String: CommunityInfo] = [
        "venezuela": CommunityInfo(
            relay: venezuelaRelay,
            language: "es",
            name: "Venezuela"
        ),
        "nicaragua": CommunityInfo(
            relay: nicaraguaRelay,
            language: "es",
            name: "Nicaragua"
        ),
        "zimbabwe": CommunityInfo(
            relay: zimbabweRelay,
            language: "en",
            name: "Zimbabwe"
        ),
    ]

    // Default relays for wallet events
    public static let walletRelays = [
        "wss://relay.primal.net",
        "wss://relay.nostr.band",
    ]

    // Event kinds
    public enum EventKind {
        public static let textNote: UInt32 = 1
        public static let contacts: UInt32 = 3
        public static let repost: UInt32 = 6
        public static let reaction: UInt32 = 7
        public static let genericReply: UInt32 = 1111
        public static let invite: UInt32 = 513
        public static let inviteAcceptance: UInt32 = 514
        public static let zap: UInt32 = 9735
        public static let followPack: UInt32 = 39089
    }
}

public struct CommunityInfo: Sendable {
    public let relay: String
    public let language: String
    public let name: String
}
