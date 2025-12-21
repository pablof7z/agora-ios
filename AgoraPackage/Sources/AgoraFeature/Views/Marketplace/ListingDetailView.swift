import SwiftUI
@preconcurrency import NDKSwiftCore
import NDKSwiftUI

public struct ListingDetailView: View {
    @Environment(\.ndk) private var ndk
    @Environment(\.dismiss) private var dismiss

    let listing: Listing
    @State private var currentUserPubkey: String?
    @State private var showingDeleteConfirmation = false
    @State private var isDeleting = false
    @State private var selectedImageIndex = 0

    public init(listing: Listing) {
        self.listing = listing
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
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Image gallery
                if !listing.images.isEmpty {
                    TabView(selection: $selectedImageIndex) {
                        ForEach(Array(listing.images.enumerated()), id: \.offset) { index, imageUrl in
                            if let url = URL(string: imageUrl) {
                                AsyncImage(url: url) { phase in
                                    switch phase {
                                    case .success(let image):
                                        image
                                            .resizable()
                                            .aspectRatio(contentMode: .fit)
                                    case .failure:
                                        Rectangle()
                                            .fill(Color.gray.opacity(0.2))
                                            .overlay {
                                                Image(systemName: "photo")
                                                    .foregroundStyle(.secondary)
                                            }
                                    default:
                                        ProgressView()
                                    }
                                }
                                .tag(index)
                            }
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .automatic))
                    .frame(height: 300)
                }

                VStack(alignment: .leading, spacing: 12) {
                    // Status badge
                    if listing.isSold {
                        Label("This item has been sold", systemImage: "checkmark.seal.fill")
                            .font(.subheadline)
                            .foregroundStyle(.orange)
                            .padding(8)
                            .background(Color.orange.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    // Title
                    Text(listing.title)
                        .font(.title2)
                        .fontWeight(.bold)

                    // Price
                    if let price = listing.price {
                        Text(price.displayText)
                            .font(.title3)
                            .fontWeight(.semibold)
                            .foregroundStyle(.green)
                    }

                    // Location
                    if let location = listing.location {
                        HStack(spacing: 6) {
                            Image(systemName: "location.fill")
                            Text(location)
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }

                    // Categories
                    if !listing.categories.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(listing.categories, id: \.self) { category in
                                    Text(category)
                                        .font(.caption)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(Color.blue.opacity(0.1))
                                        .foregroundStyle(.blue)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }

                    Divider()

                    // Description
                    Text("Description")
                        .font(.headline)

                    Text(listing.content)
                        .font(.body)

                    Divider()

                    // Seller info
                    HStack {
                        NDKUIProfilePicture(ndk: ndk, pubkey: listing.authorPubkey, size: 44)

                        VStack(alignment: .leading) {
                            Text("Seller")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            NDKUIDisplayName(ndk: ndk, pubkey: listing.authorPubkey, fallbackStyle: .npub)
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }

                        Spacer()
                    }

                    // Posted date
                    Text("Posted \(listing.createdAt, style: .relative) ago")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal)
            }
        }
        .navigationTitle("Listing")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        shareListing()
                    } label: {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }

                    if isOwner {
                        Button(role: .destructive) {
                            showingDeleteConfirmation = true
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .confirmationDialog(
            "Delete Listing",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                Task { await deleteListing() }
            }
        } message: {
            Text("Are you sure you want to delete this listing? This cannot be undone.")
        }
        .task {
            await loadCurrentUser()
        }
    }

    private var isOwner: Bool {
        currentUserPubkey == listing.authorPubkey
    }

    private func loadCurrentUser() async {
        guard let ndk else { return }
        currentUserPubkey = await ndk.currentUser?.pubkey
    }

    private func shareListing() {
        let shareText = "\(listing.title)\n\(listing.price?.displayText ?? "")\n\(listing.summary)"
        let activityVC = UIActivityViewController(activityItems: [shareText], applicationActivities: nil)

        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController?.present(activityVC, animated: true)
        }
    }

    private func deleteListing() async {
        guard let ndk else { return }
        isDeleting = true

        do {
            let service = MarketplaceService(ndk: ndk)
            try await service.deleteListing(listing)
            dismiss()
        } catch {
            // Handle error
        }

        isDeleting = false
    }
}
