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
        public static let textNote: Int = 1
        public static let contacts: Int = 3
        public static let repost: Int = 6
        public static let reaction: Int = 7
        public static let genericReply: Int = 1111
        public static let invite: Int = 513
        public static let inviteAcceptance: Int = 514
        public static let zap: Int = 9735
        public static let followPack: Int = 39089
    }
}

public struct CommunityInfo: Sendable {
    public let relay: String
    public let language: String
    public let name: String
}
