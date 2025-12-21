import NDKSwiftCore
import NDKSwiftUI
import SwiftUI

/// View for selecting trustees from follows list
struct TrusteeSelectionView: View {
    @Environment(\.ndk) private var ndk

    @Binding var selectedTrustees: [Trustee]
    let requiredCount: Int
    let onNext: () -> Void
    let onBack: () -> Void

    @State private var followPubkeys: [String] = []
    @State private var isLoading = true
    @State private var searchText = ""

    private var filteredFollows: [String] {
        if searchText.isEmpty {
            return followPubkeys
        }
        return followPubkeys.filter { pubkey in
            pubkey.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var canContinue: Bool {
        selectedTrustees.count == requiredCount
    }

    var body: some View {
        VStack(spacing: 0) {
            // Selection status
            HStack {
                Text("Select \(requiredCount) trustees")
                    .font(.headline)

                Spacer()

                Text("\(selectedTrustees.count)/\(requiredCount)")
                    .font(.subheadline)
                    .foregroundStyle(selectedTrustees.count == requiredCount ? .green : .secondary)
            }
            .padding()
            .background(Color(.systemGroupedBackground))

            if isLoading {
                Spacer()
                ProgressView("Loading contacts...")
                Spacer()
            } else if followPubkeys.isEmpty {
                Spacer()
                ContentUnavailableView(
                    "No Contacts",
                    systemImage: "person.crop.circle.badge.questionmark",
                    description: Text("Follow some people first to use them as trustees for your backup.")
                )
                Spacer()
            } else if let ndk {
                List {
                    ForEach(filteredFollows, id: \.self) { pubkey in
                        TrusteeRow(
                            ndk: ndk,
                            pubkey: pubkey,
                            isSelected: selectedTrustees.contains { $0.pubkey == pubkey },
                            canSelect: selectedTrustees.count < requiredCount
                        ) {
                            toggleTrustee(pubkey)
                        }
                    }
                }
                .searchable(text: $searchText, prompt: "Search contacts")
            }

            // Bottom buttons
            HStack {
                Button("Back") {
                    onBack()
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("Continue") {
                    onNext()
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canContinue)
            }
            .padding()
            .background(Color(.systemGroupedBackground))
        }
        .task {
            await loadFollows()
        }
    }

    private func loadFollows() async {
        guard let ndk, let signer = ndk.signer else {
            isLoading = false
            return
        }

        do {
            let userPubkey = try await signer.pubkey

            // Fetch contact list (kind 3) for current user
            let filter = NDKFilter(
                authors: [userPubkey],
                kinds: [AgoraConstants.EventKind.contacts],
                limit: 1
            )

            let subscription = ndk.subscribe(filter: filter, cachePolicy: .cacheWithNetwork)

            var contactEvent: NDKEvent?
            for await event in subscription.eventsUntilEOSE {
                if contactEvent == nil || event.createdAt > contactEvent!.createdAt {
                    contactEvent = event
                }
            }

            // Extract pubkeys from "p" tags
            if let event = contactEvent {
                let pubkeys = event.tags
                    .filter { $0.first == "p" && $0.count > 1 }
                    .compactMap { $0[safe: 1] }
                followPubkeys = pubkeys
            }

            isLoading = false
        } catch {
            isLoading = false
        }
    }

    private func toggleTrustee(_ pubkey: String) {
        if let index = selectedTrustees.firstIndex(where: { $0.pubkey == pubkey }) {
            selectedTrustees.remove(at: index)
        } else if selectedTrustees.count < requiredCount {
            let trustee = Trustee(
                pubkey: pubkey,
                name: nil,
                nip05: nil,
                selected: true
            )
            selectedTrustees.append(trustee)
        }
    }
}

struct TrusteeRow: View {
    let ndk: NDK
    let pubkey: String
    let isSelected: Bool
    let canSelect: Bool
    let onTap: () -> Void

    var body: some View {
        Button {
            onTap()
        } label: {
            HStack {
                NDKUIProfilePicture(ndk: ndk, pubkey: pubkey, size: 44)

                VStack(alignment: .leading, spacing: 2) {
                    NDKUIDisplayName(ndk: ndk, pubkey: pubkey, fallbackStyle: .npub)
                        .font(.body)
                        .foregroundStyle(.primary)

                    Text(String(pubkey.prefix(16)) + "...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.title2)
                } else if canSelect {
                    Image(systemName: "circle")
                        .foregroundStyle(.secondary)
                        .font(.title2)
                } else {
                    Image(systemName: "circle")
                        .foregroundStyle(.quaternary)
                        .font(.title2)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(!canSelect && !isSelected)
    }
}
