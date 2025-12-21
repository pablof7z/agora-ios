import Foundation
import NDKSwiftCore

@MainActor
@Observable
public final class FeedService {
    nonisolated(unsafe) private let ndk: NDK
    private var subscriptionTask: Task<Void, Never>?

    public private(set) var posts: [Post] = []
    public private(set) var isLoading = false

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    public func loadFeed(relay: String? = nil, authors: [String]? = nil, limit: Int = 50) async {
        isLoading = true
        defer { isLoading = false }

        var filter = NDKFilter(
            kinds: [
                AgoraConstants.EventKind.textNote,
                AgoraConstants.EventKind.repost
            ],
            limit: limit
        )

        if let authors = authors {
            filter.authors = authors
        }

        subscriptionTask?.cancel()

        let subscription = ndk.subscribe(
            filter: filter,
            cachePolicy: .cacheWithNetwork
        )

        var loadedPosts: [Post] = []

        for await eventBatch in subscription.events {
            for event in eventBatch {
                let post = Post(event: event)
                loadedPosts.append(post)
            }

            posts = loadedPosts.sorted { $0.createdAt > $1.createdAt }
        }
    }

    public func loadReplies(for postId: String) async -> [Post] {
        let filter = NDKFilter(
            kinds: [AgoraConstants.EventKind.genericReply],
            limit: 100,
            tags: ["e": [postId]]
        )

        nonisolated(unsafe) let subscription = ndk.subscribe(filter: filter)
        let events = await subscription.collect(timeout: 10.0)

        return events.map { Post(event: $0) }.sorted { $0.createdAt < $1.createdAt }
    }

    public func stopListening() {
        subscriptionTask?.cancel()
        subscriptionTask = nil
    }
}
