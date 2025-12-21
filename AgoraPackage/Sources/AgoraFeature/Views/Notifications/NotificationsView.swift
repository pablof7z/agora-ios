import SwiftUI
import NDKSwiftCore
import NDKSwiftUI

public struct NotificationsView: View {
    @Environment(\.ndk) private var ndk
    @State private var notifications: [NotificationItem] = []
    @State private var currentUserPubkey: String?

    public init() {}

    public var body: some View {
        NavigationStack {
            Group {
                if notifications.isEmpty {
                    ContentUnavailableView(
                        "No Notifications",
                        systemImage: "bell.slash",
                        description: Text("When someone interacts with your posts, you'll see it here.")
                    )
                } else {
                    List(notifications) { notification in
                        NotificationRow(notification: notification)
                    }
                    .listStyle(.plain)
                    .refreshable {
                        await loadNotifications()
                    }
                }
            }
            .navigationTitle("Notifications")
        }
        .task {
            guard let ndk else { return }
            if let signer = ndk.signer,
               let pubkey = try? await signer.pubkey {
                currentUserPubkey = pubkey
            }
            await loadNotifications()
        }
    }

    private func loadNotifications() async {
        guard let ndk, let pubkey = currentUserPubkey else {
            return
        }

        // Subscribe to events that mention or reference this user
        // Kind 1 = text notes (mentions/replies)
        // Kind 6 = reposts
        // Kind 7 = reactions
        // Kind 9735 = zap receipts
        let filter = NDKFilter(
            kinds: [1, 6, 7, 9735],
            limit: 50,
            tags: ["p": [pubkey]]
        )

        let subscription = ndk.subscribe(filter: filter, cachePolicy: .cacheWithNetwork)

        var items: [NotificationItem] = []

        for await event in subscription.eventsUntilEOSE {
            // Skip own events
            guard event.pubkey != pubkey else { continue }

            let type: NotificationType
            switch event.kind {
            case 1:
                type = .mention
            case 6:
                type = .repost
            case 7:
                type = .reaction
            case 9735:
                type = .zap
            default:
                continue
            }

            items.append(NotificationItem(
                id: event.id,
                type: type,
                authorPubkey: event.pubkey,
                content: event.content,
                createdAt: Date(timeIntervalSince1970: TimeInterval(event.createdAt))
            ))
        }

        // Sort by date, newest first
        notifications = items.sorted { $0.createdAt > $1.createdAt }
    }
}

struct NotificationItem: Identifiable {
    let id: String
    let type: NotificationType
    let authorPubkey: String
    let content: String
    let createdAt: Date
}

enum NotificationType {
    case mention
    case repost
    case reaction
    case zap

    var icon: String {
        switch self {
        case .mention: return "at"
        case .repost: return "arrow.2.squarepath"
        case .reaction: return "heart.fill"
        case .zap: return "bolt.fill"
        }
    }

    var iconColor: Color {
        switch self {
        case .mention: return .blue
        case .repost: return .green
        case .reaction: return .pink
        case .zap: return .orange
        }
    }

    var label: String {
        switch self {
        case .mention: return "mentioned you"
        case .repost: return "reposted your note"
        case .reaction: return "reacted to your note"
        case .zap: return "zapped you"
        }
    }
}

struct NotificationRow: View {
    @Environment(\.ndk) private var ndk
    let notification: NotificationItem

    var body: some View {
        if let ndk {
            content(ndk: ndk)
        }
    }

    @ViewBuilder
    private func content(ndk: NDK) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: notification.type.icon)
                .font(.title2)
                .foregroundStyle(notification.type.iconColor)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    NDKUIProfilePicture(
                        ndk: ndk,
                        pubkey: notification.authorPubkey,
                        size: 24
                    )

                    NDKUIDisplayName(
                        ndk: ndk,
                        pubkey: notification.authorPubkey
                    )
                    .font(.subheadline)
                    .fontWeight(.semibold)

                    Text(notification.type.label)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if !notification.content.isEmpty && notification.type != .reaction {
                    Text(notification.content)
                        .font(.body)
                        .lineLimit(2)
                        .foregroundStyle(.primary)
                } else if notification.type == .reaction {
                    Text(notification.content.isEmpty ? "❤️" : notification.content)
                        .font(.title2)
                }

                Text(notification.createdAt, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Spacer()
        }
        .padding(.vertical, 8)
    }
}
