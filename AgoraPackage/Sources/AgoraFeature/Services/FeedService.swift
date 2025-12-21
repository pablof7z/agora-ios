import Foundation
import NDKSwiftCore

@MainActor
@Observable
public final class FeedService {
    private let ndk: NDK
    private var subscriptionTask: Task<Void, Never>?

    public private(set) var posts: [Post] = []
    private var seenEventIds = Set<String>()

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    public func loadFeed(relay: String? = nil, authors: [String]? = nil, kinds: [Int]? = nil, limit: Int = 50, clearExisting: Bool = false) async {
        if clearExisting {
            posts.removeAll()
        }
        seenEventIds.removeAll()
        seenEventIds = Set(posts.map { $0.id })

        let feedKinds = kinds ?? [
            AgoraConstants.EventKind.textNote,
            AgoraConstants.EventKind.repost
        ]

        var filter = NDKFilter(
            kinds: feedKinds,
            limit: limit
        )

        if let authors = authors {
            filter.authors = authors
        }

        subscriptionTask?.cancel()

        // Build relay set if a specific relay is selected
        let relaySet: Set<String>? = relay.map { Set([$0]) }

        let subscription = ndk.subscribe(
            filter: filter,
            cachePolicy: .cacheWithNetwork,
            relays: relaySet,
            exclusiveRelays: relaySet != nil
        )

        subscriptionTask = Task { @MainActor in
            var newPosts: [Post] = []

            for await event in subscription.eventsUntilEOSE {
                guard !Task.isCancelled else { break }

                if seenEventIds.insert(event.id).inserted {
                    let post = Post(event: event)
                    newPosts.append(post)
                }
            }

            // Replace posts atomically after receiving all data
            if !Task.isCancelled && !newPosts.isEmpty {
                posts = newPosts.sorted { $0.createdAt > $1.createdAt }
            }
        }
    }

    public func loadReplies(for postId: String) async -> [Post] {
        let filter = NDKFilter(
            kinds: [AgoraConstants.EventKind.genericReply],
            limit: 100,
            tags: ["e": [postId]]
        )

        let subscription = ndk.subscribe(filter: filter, cachePolicy: .cacheWithNetwork)
        var replies: [Post] = []
        var seenReplyIds = Set<String>()

        for await event in subscription.eventsUntilEOSE {
            if seenReplyIds.insert(event.id).inserted {
                let post = Post(event: event)
                replies.append(post)
            }
        }

        return replies.sorted { $0.createdAt < $1.createdAt }
    }

    public func stopListening() {
        subscriptionTask?.cancel()
        subscriptionTask = nil
    }
}
