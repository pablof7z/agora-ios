import SwiftUI
import NDKSwiftCore
import NDKSwiftUI

public struct PostDetailView: View {
    @Environment(NostrManager.self) private var nostrManager
    @Environment(\.dismiss) private var dismiss

    let post: Post

    @State private var replies: [Post] = []
    @State private var isLoading = true
    @State private var showingReply = false

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            NDKUIProfilePicture(ndk: nostrManager.ndk, pubkey: post.authorPubkey, size: 50)

                            VStack(alignment: .leading) {
                                NDKUIDisplayName(ndk: nostrManager.ndk, pubkey: post.authorPubkey, fallbackStyle: .npub)
                                    .font(.headline)
                                Text(post.createdAt, style: .date)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Text(post.content)
                            .font(.body)
                    }
                    .padding()

                    Divider()

                    if isLoading {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else if replies.isEmpty {
                        Text("No replies yet")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding()
                    } else {
                        LazyVStack(spacing: 1) {
                            ForEach(replies) { reply in
                                ReplyCard(reply: reply)
                                Divider()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Post")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingReply = true
                    } label: {
                        Image(systemName: "arrowshape.turn.up.left")
                    }
                }
            }
            .sheet(isPresented: $showingReply) {
                ComposeView(replyTo: post)
            }
        }
        .task {
            await loadReplies()
        }
    }

    private func loadReplies() async {
        let service = FeedService(ndk: nostrManager.ndk)
        replies = await service.loadReplies(for: post.id)
        isLoading = false
    }
}

struct ReplyCard: View {
    @Environment(NostrManager.self) private var nostrManager

    let reply: Post

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            NDKUIProfilePicture(ndk: nostrManager.ndk, pubkey: reply.authorPubkey, size: 36)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    NDKUIDisplayName(ndk: nostrManager.ndk, pubkey: reply.authorPubkey, fallbackStyle: .npub)
                        .font(.subheadline)
                        .fontWeight(.medium)

                    Text(reply.createdAt, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(reply.content)
                    .font(.body)
            }
        }
        .padding()
    }
}
