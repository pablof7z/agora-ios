import Foundation
import NDKSwiftCore

public struct ListingPrice: Sendable, Hashable {
    public let amount: String
    public let currency: String
    public let frequency: String?

    public init(amount: String, currency: String, frequency: String? = nil) {
        self.amount = amount
        self.currency = currency
        self.frequency = frequency
    }

    public var displayText: String {
        if let frequency {
            return "\(amount) \(currency)/\(frequency)"
        }
        return "\(amount) \(currency)"
    }
}

public struct Listing: Identifiable, Sendable, Hashable {
    public static func == (lhs: Listing, rhs: Listing) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    public let id: String
    public let event: NDKEvent
    public let authorPubkey: String
    public let title: String
    public let summary: String
    public let content: String
    public let location: String?
    public let price: ListingPrice?
    public let images: [String]
    public let categories: [String]
    public let status: String
    public let createdAt: Date

    public init(event: NDKEvent) {
        self.id = event.id
        self.event = event
        self.authorPubkey = event.pubkey
        self.createdAt = Date(timeIntervalSince1970: TimeInterval(event.createdAt))

        // Parse title from "title" tag or "subject" tag
        self.title = event.tags.first(where: { $0.first == "title" })?[safe: 1]
            ?? event.tags.first(where: { $0.first == "subject" })?[safe: 1]
            ?? "Untitled"

        // Parse summary
        self.summary = event.tags.first(where: { $0.first == "summary" })?[safe: 1] ?? ""

        // Content is the event content
        self.content = event.content

        // Parse location
        self.location = event.tags.first(where: { $0.first == "location" })?[safe: 1]

        // Parse price: ["price", amount, currency, frequency?]
        if let priceTag = event.tags.first(where: { $0.first == "price" }),
           let amount = priceTag[safe: 1],
           let currency = priceTag[safe: 2] {
            self.price = ListingPrice(
                amount: amount,
                currency: currency,
                frequency: priceTag[safe: 3]
            )
        } else {
            self.price = nil
        }

        // Parse images from "image" tags
        self.images = event.tags
            .filter { $0.first == "image" }
            .compactMap { $0[safe: 1] }

        // Parse categories from "t" (hashtag) tags
        self.categories = event.tags
            .filter { $0.first == "t" }
            .compactMap { $0[safe: 1] }

        // Parse status, default to "active"
        self.status = event.tags.first(where: { $0.first == "status" })?[safe: 1] ?? "active"
    }

    public var isActive: Bool {
        status == "active"
    }

    public var isSold: Bool {
        status == "sold"
    }

    public var primaryImage: String? {
        images.first
    }
}
