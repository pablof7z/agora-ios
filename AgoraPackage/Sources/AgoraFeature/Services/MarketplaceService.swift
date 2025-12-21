import Foundation
@preconcurrency import NDKSwiftCore

@MainActor
@Observable
public final class MarketplaceService {
    private let ndk: NDK
    private var subscriptionTask: Task<Void, Never>?

    public private(set) var listings: [Listing] = []
    private var seenListingIds = Set<String>()

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    public func loadListings(
        relay: String? = nil,
        category: String? = nil,
        searchQuery: String? = nil,
        limit: Int = 50
    ) async {
        seenListingIds.removeAll()
        listings.removeAll()

        subscriptionTask?.cancel()

        let filter: NDKFilter
        if let category {
            filter = NDKFilter(
                kinds: [AgoraConstants.EventKind.classified],
                limit: limit,
                tags: ["t": [category]]
            )
        } else {
            filter = NDKFilter(
                kinds: [AgoraConstants.EventKind.classified],
                limit: limit
            )
        }

        let relaySet: Set<String>? = relay.map { Set([$0]) }

        let subscription = ndk.subscribe(
            filter: filter,
            cachePolicy: .cacheWithNetwork,
            relays: relaySet,
            exclusiveRelays: relaySet != nil
        )

        subscriptionTask = Task { @MainActor in
            for await event in subscription.eventsUntilEOSE {
                guard !Task.isCancelled else { break }

                if seenListingIds.insert(event.id).inserted {
                    let listing = Listing(event: event)

                    // Skip sold listings unless explicitly searching for them
                    guard listing.isActive else { continue }

                    // Apply search filter client-side
                    if let query = searchQuery?.lowercased(), !query.isEmpty {
                        let searchable = "\(listing.title) \(listing.summary) \(listing.content) \(listing.location ?? "")".lowercased()
                        guard searchable.contains(query) else { continue }
                    }

                    // Insert sorted by date (newest first)
                    if let index = listings.firstIndex(where: { $0.createdAt < listing.createdAt }) {
                        listings.insert(listing, at: index)
                    } else {
                        listings.append(listing)
                    }
                }
            }
        }
    }

    public func loadListing(id: String) async -> Listing? {
        let filter = NDKFilter(
            ids: [id],
            kinds: [AgoraConstants.EventKind.classified]
        )

        let subscription = ndk.subscribe(filter: filter, cachePolicy: .cacheWithNetwork)

        for await event in subscription.eventsUntilEOSE {
            return Listing(event: event)
        }

        return nil
    }

    public func createListing(
        title: String,
        summary: String,
        content: String,
        location: String?,
        price: ListingPrice?,
        images: [String],
        categories: [String]
    ) async throws -> NDKEvent {
        let dTag = UUID().uuidString

        let (event, _) = try await ndk.publish { builder in
            var b = builder
                .kind(AgoraConstants.EventKind.classified)
                .content(content)
                .tag(["d", dTag])
                .tag(["title", title])
                .tag(["summary", summary])
                .tag(["published_at", String(Int(Date().timeIntervalSince1970))])
                .tag(["status", "active"])

            if let location, !location.isEmpty {
                b = b.tag(["location", location])
            }

            if let price {
                if let frequency = price.frequency {
                    b = b.tag(["price", price.amount, price.currency, frequency])
                } else {
                    b = b.tag(["price", price.amount, price.currency])
                }
            }

            for imageUrl in images {
                b = b.tag(["image", imageUrl])
            }

            for category in categories {
                b = b.tag(["t", category])
            }

            return b
        }

        return event
    }

    public func deleteListing(_ listing: Listing) async throws {
        _ = try await ndk.publish { builder in
            builder
                .kind(5)
                .content("Listing deleted")
                .tag(["e", listing.id])
                .tag(["a", "30402:\(listing.authorPubkey):\(listing.event.tags.first(where: { $0.first == "d" })?[safe: 1] ?? "")"])
        }
    }

    public func stopListening() {
        subscriptionTask?.cancel()
        subscriptionTask = nil
    }
}
