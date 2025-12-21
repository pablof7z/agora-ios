import SwiftUI
@preconcurrency import NDKSwiftCore

public struct MarketplaceView: View {
    @Environment(\.ndk) private var ndk
    @Environment(SettingsManager.self) private var settings

    @State private var marketplaceService: MarketplaceService?
    @State private var searchText = ""
    @State private var selectedCategory: String?
    @State private var showingCreateListing = false
    @State private var navigationPath = NavigationPath()

    private let categories = [
        "electronics", "furniture", "clothing", "books", "services",
        "vehicles", "real-estate", "jobs", "free", "wanted"
    ]

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    public init() {}

    public var body: some View {
        if let ndk {
            content(ndk: ndk)
        } else {
            ProgressView()
        }
    }

    @ViewBuilder
    private func content(ndk: NDK) -> some View {
        NavigationStack(path: $navigationPath) {
            VStack(spacing: 0) {
                // Category filter
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        CategoryChip(
                            title: "All",
                            isSelected: selectedCategory == nil
                        ) {
                            selectedCategory = nil
                        }

                        ForEach(categories, id: \.self) { category in
                            CategoryChip(
                                title: category.capitalized,
                                isSelected: selectedCategory == category
                            ) {
                                selectedCategory = category
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                }

                Divider()

                // Listings grid
                if let service = marketplaceService {
                    if service.listings.isEmpty {
                        ContentUnavailableView(
                            "No listings",
                            systemImage: "tag",
                            description: Text("Pull to refresh or create a listing")
                        )
                    } else {
                        ScrollView {
                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(service.listings) { listing in
                                    ListingCardView(listing: listing)
                                        .onTapGesture {
                                            navigationPath.append(ListingDestination(listing: listing))
                                        }
                                }
                            }
                            .padding()
                        }
                        .refreshable {
                            await loadListings()
                        }
                    }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Marketplace")
            .searchable(text: $searchText, prompt: "Search listings")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingCreateListing = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingCreateListing) {
                CreateListingView()
            }
            .navigationDestination(for: ListingDestination.self) { destination in
                ListingDetailView(listing: destination.listing)
            }
            .navigationDestination(for: ProfileDestination.self) { destination in
                ProfileView(pubkey: destination.pubkey)
            }
        }
        .task {
            marketplaceService = MarketplaceService(ndk: ndk)
            await loadListings()
        }
        .onChange(of: selectedCategory) { _, _ in
            Task { await loadListings() }
        }
        .onChange(of: searchText) { _, _ in
            Task { await loadListings() }
        }
        .onChange(of: settings.selectedRelay) { _, _ in
            Task { await loadListings() }
        }
        .onDisappear {
            marketplaceService?.stopListening()
        }
    }

    private func loadListings() async {
        await marketplaceService?.loadListings(
            relay: settings.selectedRelay,
            category: selectedCategory,
            searchQuery: searchText.isEmpty ? nil : searchText
        )
    }
}

// Navigation destination
public struct ListingDestination: Hashable {
    public let listing: Listing

    public init(listing: Listing) {
        self.listing = listing
    }
}

// Category chip component
private struct CategoryChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .fontWeight(isSelected ? .semibold : .regular)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(isSelected ? Color.blue : Color(.secondarySystemBackground))
                .foregroundStyle(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
    }
}
