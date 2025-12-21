import Foundation
import NDKSwiftCore

public struct Post: Identifiable, Sendable, Hashable {
    public static func == (lhs: Post, rhs: Post) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    public let id: String
    public let event: NDKEvent
    public let authorPubkey: String
    public let content: String
    public let createdAt: Date
    public let replyTo: String?
    public let isRepost: Bool
    public let repostAuthor: String?

    public init(event: NDKEvent) {
        self.id = event.id
        self.event = event
        self.authorPubkey = event.pubkey
        self.content = event.content
        self.createdAt = Date(timeIntervalSince1970: TimeInterval(event.createdAt))
        self.replyTo = event.tags.first(where: { $0.first == "e" })?[safe: 1]
        self.isRepost = event.kind == AgoraConstants.EventKind.repost
        self.repostAuthor = nil
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
