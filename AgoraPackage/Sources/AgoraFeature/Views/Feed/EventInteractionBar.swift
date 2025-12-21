import SwiftUI
@preconcurrency import NDKSwiftCore

/// Custom interaction bar for feed events with working action handlers
struct EventInteractionBar: View {
    let event: NDKEvent
    let onReply: () -> Void
    let onRepost: () -> Void
    let onReact: () -> Void
    let onZap: () -> Void

    @State private var hasReacted = false
    @State private var hasReposted = false

    var body: some View {
        HStack(spacing: 24) {
            // Reply
            InteractionButton(
                icon: "bubble.left",
                color: .primary,
                action: onReply
            )

            // Repost
            InteractionButton(
                icon: hasReposted ? "arrow.2.squarepath" : "arrow.2.squarepath",
                color: hasReposted ? .green : .primary,
                action: {
                    hasReposted = true
                    onRepost()
                }
            )

            // React/Like
            InteractionButton(
                icon: hasReacted ? "heart.fill" : "heart",
                color: hasReacted ? .red : .primary,
                action: {
                    hasReacted = true
                    onReact()
                }
            )

            // Zap
            InteractionButton(
                icon: "bolt",
                color: .orange,
                action: onZap
            )

            Spacer()
        }
        .padding(.top, 8)
    }
}

private struct InteractionButton: View {
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(color.opacity(0.7))
        }
        .buttonStyle(.plain)
    }
}
