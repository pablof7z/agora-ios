import Foundation

public struct RelayInfo: Sendable {
    public let name: String?
    public let description: String?
    public let icon: URL?
    public let pubkey: String?
    public let contact: String?
    public let supportedNips: [Int]?

    public init(
        name: String? = nil,
        description: String? = nil,
        icon: URL? = nil,
        pubkey: String? = nil,
        contact: String? = nil,
        supportedNips: [Int]? = nil
    ) {
        self.name = name
        self.description = description
        self.icon = icon
        self.pubkey = pubkey
        self.contact = contact
        self.supportedNips = supportedNips
    }
}

public actor RelayInfoService {
    public static let shared = RelayInfoService()

    private struct CacheEntry {
        let info: RelayInfo?
        let fetchedAt: Date
    }

    private var cache: [String: CacheEntry] = [:]
    private let cacheTTL: TimeInterval = 3600 // 1 hour

    private init() {}

    public func getInfo(for relayURL: String) async -> RelayInfo? {
        // Check cache first
        if let entry = cache[relayURL],
           Date().timeIntervalSince(entry.fetchedAt) < cacheTTL {
            return entry.info
        }

        // Fetch from relay via NIP-11
        let info = await fetchNIP11(for: relayURL)
        cache[relayURL] = CacheEntry(info: info, fetchedAt: Date())
        return info
    }

    private func fetchNIP11(for relayURL: String) async -> RelayInfo? {
        // Convert wss:// to https:// for NIP-11 HTTP request
        let httpURL = relayURL
            .replacingOccurrences(of: "wss://", with: "https://")
            .replacingOccurrences(of: "ws://", with: "http://")

        guard let url = URL(string: httpURL) else { return nil }

        var request = URLRequest(url: url)
        request.setValue("application/nostr+json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 5

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse,
                  httpResponse.statusCode == 200 else {
                return nil
            }

            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

            var iconURL: URL?
            if let iconString = json?["icon"] as? String {
                iconURL = URL(string: iconString)
            }

            return RelayInfo(
                name: json?["name"] as? String,
                description: json?["description"] as? String,
                icon: iconURL,
                pubkey: json?["pubkey"] as? String,
                contact: json?["contact"] as? String,
                supportedNips: json?["supported_nips"] as? [Int]
            )
        } catch {
            return nil
        }
    }

    public func clearCache() {
        cache.removeAll()
    }
}
