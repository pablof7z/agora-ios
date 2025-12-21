import SwiftUI

public struct AgoraHeader: View {
    let relayURL: String?
    let onTap: () -> Void

    @State private var relayInfo: RelayInfo?

    public init(relayURL: String?, onTap: @escaping () -> Void) {
        self.relayURL = relayURL
        self.onTap = onTap
    }

    public var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                // Relay icon
                RelayIconView(relayInfo: relayInfo)
                    .frame(width: 28, height: 28)

                // Relay name
                Text(displayName)
                    .font(.headline)
                    .fontWeight(.semibold)

                Image(systemName: "chevron.down")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(.primary)
        }
        .buttonStyle(.plain)
        .task(id: relayURL) {
            await loadRelayInfo()
        }
    }

    private var displayName: String {
        if let name = relayInfo?.name {
            return name
        }

        // Fall back to community name if it's an agora relay
        if let relay = relayURL {
            for (_, community) in AgoraConstants.communityRelays {
                if community.relay == relay {
                    return community.name
                }
            }
            // Extract domain from URL as last resort
            return relay
                .replacingOccurrences(of: "wss://", with: "")
                .replacingOccurrences(of: "/", with: "")
        }

        return "Agora"
    }

    private func loadRelayInfo() async {
        guard let relay = relayURL else {
            relayInfo = nil
            return
        }
        relayInfo = await RelayInfoService.shared.getInfo(for: relay)
    }
}

struct RelayIconView: View {
    let relayInfo: RelayInfo?

    var body: some View {
        if let iconURL = relayInfo?.icon {
            AsyncImage(url: iconURL) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .clipShape(Circle())
                case .failure, .empty:
                    fallbackIcon
                @unknown default:
                    fallbackIcon
                }
            }
        } else {
            fallbackIcon
        }
    }

    private var fallbackIcon: some View {
        Image(systemName: "antenna.radiowaves.left.and.right")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .padding(4)
            .foregroundStyle(.secondary)
            .background(Color(.systemGray5))
            .clipShape(Circle())
    }
}

#Preview {
    VStack(spacing: 20) {
        AgoraHeader(relayURL: "wss://ve.agorawlc.com/") {}
        AgoraHeader(relayURL: nil) {}
    }
    .padding()
}
