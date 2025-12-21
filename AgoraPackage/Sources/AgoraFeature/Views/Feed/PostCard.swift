import SwiftUI
import NDKSwiftCore
import NDKSwiftUI

public struct PostCard: View {
    @Environment(NostrManager.self) private var nostrManager

    let post: Post
    let onReply: () -> Void
    let onRepost: () -> Void
    let onReaction: () -> Void
    let onZap: () -> Void

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                NDKUIProfilePicture(ndk: nostrManager.ndk, pubkey: post.authorPubkey, size: 44)

                VStack(alignment: .leading, spacing: 2) {
                    NDKUIDisplayName(ndk: nostrManager.ndk, pubkey: post.authorPubkey, fallbackStyle: .npub)
                        .font(.headline)

                    Text(post.createdAt, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            Text(post.content)
                .font(.body)

            HStack(spacing: 24) {
                Button(action: onReply) {
                    Label("Reply", systemImage: "bubble.left")
                }

                Button(action: onRepost) {
                    Label("Repost", systemImage: "arrow.2.squarepath")
                }

                Button(action: onReaction) {
                    Label("Like", systemImage: "heart")
                }

                Button(action: onZap) {
                    Label("Zap", systemImage: "bolt")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .labelStyle(.iconOnly)
        }
        .padding()
        .background(Color(.systemBackground))
    }
}
