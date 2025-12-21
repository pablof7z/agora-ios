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
            listingsContent
                .navigationTitle("Marketplace")
                .searchable(text: $searchText, prompt: "Search listings")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        HStack(spacing: 12) {
                            categoryFilterMenu
                            createListingButton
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
        .task(id: selectedCategory) {
            await loadListings()
        }
        .task(id: searchText) {
            await loadListings()
        }
        .task(id: settings.selectedRelay) {
            await loadListings()
        }
        .onDisappear {
            marketplaceService?.stopListening()
        }
    }

    @ViewBuilder
    private var listingsContent: some View {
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

    private var categoryFilterMenu: some View {
        Menu {
            Button {
                selectedCategory = nil
            } label: {
                if selectedCategory == nil {
                    Label("All Categories", systemImage: "checkmark")
                } else {
                    Text("All Categories")
                }
            }

            Divider()

            ForEach(categories, id: \.self) { category in
                Button {
                    selectedCategory = category
                } label: {
                    if selectedCategory == category {
                        Label(category.capitalized, systemImage: "checkmark")
                    } else {
                        Text(category.capitalized)
                    }
                }
            }
        } label: {
            Label(
                selectedCategory?.capitalized ?? "Filter",
                systemImage: selectedCategory != nil ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle"
            )
        }
    }

    private var createListingButton: some View {
        Button {
            showingCreateListing = true
        } label: {
            Image(systemName: "plus")
        }
        .glassToolbarButton()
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
