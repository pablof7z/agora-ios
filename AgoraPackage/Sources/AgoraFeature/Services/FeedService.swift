import Foundation
import NDKSwiftCore

@MainActor
@Observable
public final class FeedService {
    private let ndk: NDK
    private var subscription: NDKSubscription?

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

        subscription?.stop()

        subscription = ndk.subscribe(
            filter: filter,
            cachePolicy: .cacheWithNetwork
        )

        guard let subscription = subscription else { return }

        var loadedPosts: [Post] = []

        for await event in subscription.events {
            let post = Post(event: event)
            loadedPosts.append(post)

            if loadedPosts.count % 10 == 0 {
                posts = loadedPosts.sorted { $0.createdAt > $1.createdAt }
            }
        }

        posts = loadedPosts.sorted { $0.createdAt > $1.createdAt }
    }

    public func loadReplies(for postId: String) async -> [Post] {
        let filter = NDKFilter(
            kinds: [AgoraConstants.EventKind.genericReply],
            tags: ["e": [postId]],
            limit: 100
        )

        let subscription = ndk.subscribe(filter: filter)
        let events = await subscription.collect(timeout: 10.0)

        return events.map { Post(event: $0) }.sorted { $0.createdAt < $1.createdAt }
    }

    public func stopListening() {
        subscription?.stop()
        subscription = nil
    }
}
