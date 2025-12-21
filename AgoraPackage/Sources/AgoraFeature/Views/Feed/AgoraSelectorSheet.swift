import SwiftUI

public struct AgoraSelectorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SettingsManager.self) private var settings

    @State private var relayInfoCache: [String: RelayInfo] = [:]

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Agoras")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                        .padding(.horizontal)
                        .padding(.top, 20)
                        .padding(.bottom, 8)

                    VStack(spacing: 0) {
                        ForEach(sortedCommunities, id: \.key) { key, community in
                            Button {
                                settings.selectCommunity(key)
                                dismiss()
                            } label: {
                                AgoraRowContent(
                                    community: community,
                                    relayInfo: relayInfoCache[community.relay],
                                    isSelected: settings.selectedRelay == community.relay
                                )
                                .padding(.horizontal)
                                .padding(.vertical, 12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if key != sortedCommunities.last?.key {
                                Divider()
                                    .padding(.leading, 68)
                            }
                        }
                    }
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .padding(.horizontal)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Select Agora")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
        .glassSheetBackground()
        .task {
            await loadAllRelayInfo()
        }
    }

    private var sortedCommunities: [(key: String, value: CommunityInfo)] {
        AgoraConstants.communityRelays
            .sorted { $0.value.name < $1.value.name }
            .map { (key: $0.key, value: $0.value) }
    }

    private func loadAllRelayInfo() async {
        for (_, community) in AgoraConstants.communityRelays {
            if let info = await RelayInfoService.shared.getInfo(for: community.relay) {
                relayInfoCache[community.relay] = info
            }
        }
    }
}

struct AgoraRowContent: View {
    let community: CommunityInfo
    let relayInfo: RelayInfo?
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            RelayIconView(relayInfo: relayInfo)
                .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(relayInfo?.name ?? community.name)
                    .font(.body)
                    .fontWeight(.medium)

                if let description = relayInfo?.description {
                    Text(description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text(languageLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if isSelected {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.blue)
            }
        }
    }

    private var languageLabel: String {
        switch community.language {
        case "es": return "Spanish"
        case "en": return "English"
        default: return community.language.uppercased()
        }
    }
}

#Preview {
    AgoraSelectorSheet()
        .environment(SettingsManager())
}
