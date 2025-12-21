import SwiftUI
import NDKSwiftCore

public struct FeedView: View {
    @Environment(NostrManager.self) private var nostrManager
    @Environment(SettingsManager.self) private var settings

    @State private var feedService: FeedService?
    @State private var showingCompose = false
    @State private var selectedPost: Post?

    public init() {}

    public var body: some View {
        NavigationStack {
            Group {
                if let service = feedService {
                    if service.isLoading && service.posts.isEmpty {
                        ProgressView("Loading feed...")
                    } else if service.posts.isEmpty {
                        ContentUnavailableView(
                            "No posts yet",
                            systemImage: "text.bubble",
                            description: Text("Be the first to post!")
                        )
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 1) {
                                ForEach(service.posts) { post in
                                    PostCard(
                                        post: post,
                                        onReply: { selectedPost = post },
                                        onRepost: { Task { await repost(post) } },
                                        onReaction: { Task { await react(to: post) } },
                                        onZap: { }
                                    )
                                    .onTapGesture {
                                        selectedPost = post
                                    }

                                    Divider()
                                }
                            }
                        }
                        .refreshable {
                            await loadFeed()
                        }
                    }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Agora")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingCompose = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                }
            }
            .sheet(isPresented: $showingCompose) {
                ComposeView()
            }
            .sheet(item: $selectedPost) { post in
                PostDetailView(post: post)
            }
        }
        .task {
            feedService = FeedService(ndk: nostrManager.ndk)
            await loadFeed()
        }
    }

    private func loadFeed() async {
        await feedService?.loadFeed(relay: settings.selectedRelay)
    }

    private func repost(_ post: Post) async {
        do {
            let serialized = try post.event.serialize()
            _ = try await nostrManager.ndk.publish { builder in
                builder
                    .kind(AgoraConstants.EventKind.repost)
                    .content(serialized)
                    .tag(["e", post.id])
                    .tag(["p", post.authorPubkey])
            }
        } catch {
            print("Repost error: \(error)")
        }
    }

    private func react(to post: Post) async {
        do {
            _ = try await nostrManager.ndk.publish { builder in
                builder
                    .kind(AgoraConstants.EventKind.reaction)
                    .content("+")
                    .tag(["e", post.id])
                    .tag(["p", post.authorPubkey])
            }
        } catch {
            print("Reaction error: \(error)")
        }
    }
}
