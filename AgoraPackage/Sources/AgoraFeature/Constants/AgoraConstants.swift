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

    // Breez API key for Spark wallet
    public static let breezApiKey: String = "MIIBbzCCASGgAwIBAgIHPrdM6+5v5zAFBgMrZXAwEDEOMAwGA1UEAxMFQnJlZXowHhcNMjUxMjA5MTY0OTE1WhcNMzUxMjA3MTY0OTE1WjAyMRYwFAYDVQQKEw1TYW5pdHkgSXNsYW5kMRgwFgYDVQQDEw9QYWJsbyBGZXJuYW5kZXowKjAFBgMrZXADIQDQg/XL3yA8HKIgyimHU/Qbpxy0tvzris1fDUtEs6ldd6N4MHYwDgYDVR0PAQH/BAQDAgWgMAwGA1UdEwEB/wQCMAAwHQYDVR0OBBYEFNo5o+5ea0sNMlW/75VgGJCv2AcJMB8GA1UdIwQYMBaAFN6q1pJW843ndJIW/Ey2ILJrKJhrMBYGA1UdEQQPMA2BC3BmZXJAbWUuY29tMAUGAytlcANBAIXuxPsRXhdsnJGuzTHBu/5+gKlspwkCmUa0LUNvasjMRf6kpHkEUEL+4LptlVcVhz5kB+TRpDbHJhaYQu0dEAI="

    // Blossom servers for media uploads
    public static let blossomServers: [String] = [
        "https://blossom.primal.net",
        "https://nostr.build",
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
        public static let classified: Int = 30402
    }
}

public struct CommunityInfo: Sendable {
    public let relay: String
    public let language: String
    public let name: String
}
