import SwiftUI

struct CommunitySettingsView: View {
    @Environment(SettingsManager.self) private var settings

    var body: some View {
        List {
            Section {
                ForEach(Array(AgoraConstants.communityRelays.keys.sorted()), id: \.self) { key in
                    if let community = AgoraConstants.communityRelays[key] {
                        SettingsCommunityRow(
                            key: key,
                            community: community,
                            isSelected: settings.selectedCommunity == key
                        ) {
                            settings.selectCommunity(key)
                        }
                    }
                }
            } header: {
                Text("Select Community")
            } footer: {
                Text("Choose your community to connect to the appropriate relay and language settings.")
            }

            if let selectedCommunity = settings.selectedCommunity,
               let community = AgoraConstants.communityRelays[selectedCommunity] {
                Section("Current Settings") {
                    LabeledContent("Relay") {
                        Text(community.relay.replacingOccurrences(of: "wss://", with: ""))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    LabeledContent("Language") {
                        Text(community.language.uppercased())
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Community")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SettingsCommunityRow: View {
    let key: String
    let community: CommunityInfo
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(community.name)
                        .font(.body)
                        .foregroundStyle(.primary)

                    Text(community.relay.replacingOccurrences(of: "wss://", with: ""))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.blue)
                }
            }
        }
    }
}
