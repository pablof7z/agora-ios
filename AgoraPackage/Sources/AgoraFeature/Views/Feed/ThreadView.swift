import SwiftUI
@preconcurrency import NDKSwiftCore
import NDKSwiftUI

public struct ThreadView: View {
    @Environment(\.ndk) private var ndk
    @Environment(\.dismiss) private var dismiss

    let post: Post
    @State private var replies: [Post] = []
    @State private var replyText = ""
    @State private var isSending = false
    @State private var navigationPath = NavigationPath()

    public init(post: Post) {
        self.post = post
    }

    public var body: some View {
        if let ndk {
            content(ndk: ndk)
        } else {
            ProgressView()
        }
    }

    @ViewBuilder
    private func content(ndk: NDK) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    // Main post using NDKUIEventView
                    NDKUIEventView(
                        ndk: ndk,
                        event: post.event,
                        style: .thread
                    )
                    .onAuthorTapped { pubkey in
                        navigationPath.append(ProfileDestination(pubkey: pubkey))
                    }

                    Divider()

                    // Replies section
                    if replies.isEmpty {
                        HStack {
                            Spacer()
                            Text("No replies yet")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .padding()
                    } else {
                        ForEach(replies) { reply in
                            ReplyRow(
                                reply: reply,
                                onProfileTap: {
                                    navigationPath.append(ProfileDestination(pubkey: reply.authorPubkey))
                                }
                            )

                            Divider()
                                .padding(.leading, 66)
                        }
                    }
                }
                .ndk(ndk)
                .onMentionTap { pubkey in
                    navigationPath.append(ProfileDestination(pubkey: pubkey))
                }
            }

            Divider()

            // Reply composer
            HStack(spacing: 12) {
                TextField("Reply...", text: $replyText, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)

                Button {
                    Task { await sendReply() }
                } label: {
                    if isSending {
                        ProgressView()
                            .frame(width: 24, height: 24)
                    } else {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title2)
                    }
                }
                .disabled(replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending)
            }
            .padding()
            .background(Color(.systemBackground))
        }
        .navigationTitle("Thread")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: ProfileDestination.self) { destination in
            ProfileView(pubkey: destination.pubkey)
        }
        .task {
            await loadReplies()
        }
    }

    private func loadReplies() async {
        guard let ndk else { return }

        let filter = NDKFilter(
            kinds: [AgoraConstants.EventKind.textNote, AgoraConstants.EventKind.genericReply],
            limit: 100,
            tags: ["e": [post.id]]
        )

        let subscription = ndk.subscribe(filter: filter, cachePolicy: .cacheWithNetwork)

        for await event in subscription.eventsUntilEOSE {
            guard event.id != post.id else { continue }

            let newReply = Post(event: event)

            if !replies.contains(where: { $0.id == newReply.id }) {
                replies.append(newReply)
                replies.sort { $0.createdAt < $1.createdAt }
            }
        }
    }

    private func sendReply() async {
        guard let ndk else { return }

        let content = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return }

        isSending = true

        do {
            AgoraLogger.shared.publishAttempt(kind: AgoraConstants.EventKind.genericReply, contentLength: content.count, hasReplyTo: true)

            let (event, _) = try await ndk.publish { builder in
                builder
                    .kind(AgoraConstants.EventKind.genericReply)
                    .content(content)
                    .tag(["e", post.id, "", "root"])
                    .tag(["p", post.authorPubkey])
            }

            AgoraLogger.shared.publishSuccess(kind: AgoraConstants.EventKind.genericReply, eventId: event.id)
            replyText = ""
            await loadReplies()
        } catch {
            AgoraLogger.shared.publishFailed(kind: AgoraConstants.EventKind.genericReply, error: error)
        }

        isSending = false
    }
}

struct ReplyRow: View {
    @Environment(\.ndk) private var ndk
    let reply: Post
    let onProfileTap: () -> Void

    var body: some View {
        if let ndk {
            content(ndk: ndk)
        }
    }

    @ViewBuilder
    private func content(ndk: NDK) -> some View {
        HStack(alignment: .top, spacing: 12) {
            NDKUIProfilePicture(ndk: ndk, pubkey: reply.authorPubkey, size: 36)
                .onTapGesture { onProfileTap() }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    NDKUIDisplayName(ndk: ndk, pubkey: reply.authorPubkey, fallbackStyle: .npub)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .onTapGesture { onProfileTap() }

                    Text(reply.createdAt, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }

                // Use NDKRichText for content with mentions, links, hashtags
                NDKRichText(content: reply.content, tags: reply.event.tags)
                    .font(.body)
            }

            Spacer(minLength: 0)
        }
        .padding()
    }
}
