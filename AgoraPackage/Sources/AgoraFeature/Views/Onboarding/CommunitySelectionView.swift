import SwiftUI

public struct CommunitySelectionView: View {
    @Environment(SettingsManager.self) private var settings
    let onNext: () -> Void

    public var body: some View {
        VStack(spacing: 24) {
            Image("AgoraIcon", bundle: .main)
                .resizable()
                .scaledToFit()
                .frame(width: 80, height: 80)

            Text("Choose Your Community")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Select a community to join. This determines your primary relay and language.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            VStack(spacing: 12) {
                ForEach(Array(AgoraConstants.communityRelays.keys.sorted()), id: \.self) { key in
                    if let community = AgoraConstants.communityRelays[key] {
                        CommunityRow(
                            name: community.name,
                            language: community.language,
                            isSelected: settings.selectedCommunity == key,
                            onTap: {
                                settings.selectCommunity(key)
                            }
                        )
                    }
                }
            }
            .padding()

            Spacer()

            Button("Continue") {
                onNext()
            }
            .buttonStyle(.borderedProminent)
            .disabled(settings.selectedCommunity == nil)
        }
        .padding()
    }
}

struct CommunityRow: View {
    let name: String
    let language: String
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading) {
                    Text(name)
                        .font(.headline)
                    Text("Language: \(language.uppercased())")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.blue)
                }
            }
            .padding()
            .background(isSelected ? Color.blue.opacity(0.1) : Color.gray.opacity(0.1))
            .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }
}
