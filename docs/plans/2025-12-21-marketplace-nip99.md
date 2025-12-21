# NIP-99 Marketplace Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Implement a full NIP-99 classified listings marketplace matching the Voces implementation.

**Architecture:** Add a new Marketplace tab with browse/search, listing creation, and detail views. Uses kind 30402 (parametrized replaceable event) with NDK subscriptions for fetching and builder pattern for publishing. Blossom protocol for image uploads.

**Tech Stack:** SwiftUI, NDKSwift, Blossom protocol for images

---

## Task 1: Add Event Kind Constant

**Files:**
- Modify: `AgoraPackage/Sources/AgoraFeature/Constants/AgoraConstants.swift:43-53`

**Step 1: Add classified event kind**

Add to the `EventKind` enum:

```swift
public static let classified: Int = 30402
```

After the existing `followPack` line (52).

**Step 2: Verify build**

Run: Build the project
Expected: No errors

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Constants/AgoraConstants.swift
git commit -m "feat: add NIP-99 classified event kind 30402"
```

---

## Task 2: Create Listing Model

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Models/Listing.swift`

**Step 1: Create the Listing model**

```swift
import Foundation
import NDKSwiftCore

public struct ListingPrice: Sendable, Hashable {
    public let amount: String
    public let currency: String
    public let frequency: String?

    public init(amount: String, currency: String, frequency: String? = nil) {
        self.amount = amount
        self.currency = currency
        self.frequency = frequency
    }

    public var displayText: String {
        if let frequency {
            return "\(amount) \(currency)/\(frequency)"
        }
        return "\(amount) \(currency)"
    }
}

public struct Listing: Identifiable, Sendable, Hashable {
    public static func == (lhs: Listing, rhs: Listing) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    public let id: String
    public let event: NDKEvent
    public let authorPubkey: String
    public let title: String
    public let summary: String
    public let content: String
    public let location: String?
    public let price: ListingPrice?
    public let images: [String]
    public let categories: [String]
    public let status: String
    public let createdAt: Date

    public init(event: NDKEvent) {
        self.id = event.id
        self.event = event
        self.authorPubkey = event.pubkey
        self.createdAt = Date(timeIntervalSince1970: TimeInterval(event.createdAt))

        // Parse title from "title" tag or "subject" tag
        self.title = event.tags.first(where: { $0.first == "title" })?[safe: 1]
            ?? event.tags.first(where: { $0.first == "subject" })?[safe: 1]
            ?? "Untitled"

        // Parse summary
        self.summary = event.tags.first(where: { $0.first == "summary" })?[safe: 1] ?? ""

        // Content is the event content
        self.content = event.content

        // Parse location
        self.location = event.tags.first(where: { $0.first == "location" })?[safe: 1]

        // Parse price: ["price", amount, currency, frequency?]
        if let priceTag = event.tags.first(where: { $0.first == "price" }),
           let amount = priceTag[safe: 1],
           let currency = priceTag[safe: 2] {
            self.price = ListingPrice(
                amount: amount,
                currency: currency,
                frequency: priceTag[safe: 3]
            )
        } else {
            self.price = nil
        }

        // Parse images from "image" tags
        self.images = event.tags
            .filter { $0.first == "image" }
            .compactMap { $0[safe: 1] }

        // Parse categories from "t" (hashtag) tags
        self.categories = event.tags
            .filter { $0.first == "t" }
            .compactMap { $0[safe: 1] }

        // Parse status, default to "active"
        self.status = event.tags.first(where: { $0.first == "status" })?[safe: 1] ?? "active"
    }

    public var isActive: Bool {
        status == "active"
    }

    public var isSold: Bool {
        status == "sold"
    }

    public var primaryImage: String? {
        images.first
    }
}
```

**Step 2: Verify build**

Run: Build the project
Expected: No errors

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Models/Listing.swift
git commit -m "feat: add Listing model for NIP-99 classified ads"
```

---

## Task 3: Create MarketplaceService

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Services/MarketplaceService.swift`

**Step 1: Create the service**

```swift
import Foundation
import NDKSwiftCore

@MainActor
@Observable
public final class MarketplaceService {
    private let ndk: NDK
    private var subscriptionTask: Task<Void, Never>?

    public private(set) var listings: [Listing] = []
    private var seenListingIds = Set<String>()

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    public func loadListings(
        relay: String? = nil,
        category: String? = nil,
        searchQuery: String? = nil,
        limit: Int = 50
    ) async {
        seenListingIds.removeAll()
        listings.removeAll()

        subscriptionTask?.cancel()

        var filter = NDKFilter(
            kinds: [AgoraConstants.EventKind.classified],
            limit: limit
        )

        // Filter by category if specified
        if let category {
            filter.tags = ["t": [category]]
        }

        let relaySet: Set<String>? = relay.map { Set([$0]) }

        let subscription = ndk.subscribe(
            filter: filter,
            cachePolicy: .cacheWithNetwork,
            relays: relaySet,
            exclusiveRelays: relaySet != nil
        )

        subscriptionTask = Task { @MainActor in
            for await event in subscription.eventsUntilEOSE {
                guard !Task.isCancelled else { break }

                if seenListingIds.insert(event.id).inserted {
                    let listing = Listing(event: event)

                    // Skip sold listings unless explicitly searching for them
                    guard listing.isActive else { continue }

                    // Apply search filter client-side
                    if let query = searchQuery?.lowercased(), !query.isEmpty {
                        let searchable = "\(listing.title) \(listing.summary) \(listing.content) \(listing.location ?? "")".lowercased()
                        guard searchable.contains(query) else { continue }
                    }

                    // Insert sorted by date (newest first)
                    if let index = listings.firstIndex(where: { $0.createdAt < listing.createdAt }) {
                        listings.insert(listing, at: index)
                    } else {
                        listings.append(listing)
                    }
                }
            }
        }
    }

    public func loadListing(id: String) async -> Listing? {
        let filter = NDKFilter(
            kinds: [AgoraConstants.EventKind.classified],
            ids: [id]
        )

        let subscription = ndk.subscribe(filter: filter, cachePolicy: .cacheWithNetwork)

        for await event in subscription.eventsUntilEOSE {
            return Listing(event: event)
        }

        return nil
    }

    public func createListing(
        title: String,
        summary: String,
        content: String,
        location: String?,
        price: ListingPrice?,
        images: [String],
        categories: [String]
    ) async throws -> NDKEvent {
        let dTag = UUID().uuidString

        let (event, _) = try await ndk.publish { builder in
            var b = builder
                .kind(AgoraConstants.EventKind.classified)
                .content(content)
                .tag(["d", dTag])
                .tag(["title", title])
                .tag(["summary", summary])
                .tag(["published_at", String(Int(Date().timeIntervalSince1970))])
                .tag(["status", "active"])

            if let location, !location.isEmpty {
                b = b.tag(["location", location])
            }

            if let price {
                if let frequency = price.frequency {
                    b = b.tag(["price", price.amount, price.currency, frequency])
                } else {
                    b = b.tag(["price", price.amount, price.currency])
                }
            }

            for imageUrl in images {
                b = b.tag(["image", imageUrl])
            }

            for category in categories {
                b = b.tag(["t", category])
            }

            return b
        }

        return event
    }

    public func deleteListing(_ listing: Listing) async throws {
        _ = try await ndk.publish { builder in
            builder
                .kind(5)
                .content("Listing deleted")
                .tag(["e", listing.id])
                .tag(["a", "30402:\(listing.authorPubkey):\(listing.event.tags.first(where: { $0.first == "d" })?[safe: 1] ?? "")"])
        }
    }

    public func stopListening() {
        subscriptionTask?.cancel()
        subscriptionTask = nil
    }
}
```

**Step 2: Verify build**

Run: Build the project
Expected: No errors

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Services/MarketplaceService.swift
git commit -m "feat: add MarketplaceService for NIP-99 listings"
```

---

## Task 4: Create BlossomUploader for Image Uploads

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Services/BlossomUploader.swift`

**Step 1: Create the uploader**

```swift
import Foundation
import NDKSwiftCore
import CryptoKit

public struct BlossomUploadResult: Sendable {
    public let url: String
    public let sha256: String
    public let size: Int
    public let mimeType: String
}

@MainActor
public final class BlossomUploader {
    private let ndk: NDK

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    public func upload(imageData: Data, mimeType: String = "image/jpeg") async throws -> BlossomUploadResult {
        let sha256Hash = SHA256.hash(data: imageData)
        let hashHex = sha256Hash.map { String(format: "%02x", $0) }.joined()

        // Create auth event for Blossom
        let authEvent = try await createAuthEvent(sha256: hashHex, size: imageData.count, mimeType: mimeType)
        let authHeader = "Nostr \(authEvent.base64Encoded)"

        // Try each Blossom server until one succeeds
        var lastError: Error?

        for server in AgoraConstants.blossomServers {
            do {
                let url = URL(string: "\(server)/upload")!
                var request = URLRequest(url: url)
                request.httpMethod = "PUT"
                request.setValue(mimeType, forHTTPHeaderField: "Content-Type")
                request.setValue(authHeader, forHTTPHeaderField: "Authorization")
                request.httpBody = imageData

                let (data, response) = try await URLSession.shared.data(for: request)

                guard let httpResponse = response as? HTTPURLResponse,
                      (200...299).contains(httpResponse.statusCode) else {
                    continue
                }

                // Parse response to get URL
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let blobUrl = json["url"] as? String {
                    return BlossomUploadResult(
                        url: blobUrl,
                        sha256: hashHex,
                        size: imageData.count,
                        mimeType: mimeType
                    )
                }

                // Fallback: construct URL from hash
                return BlossomUploadResult(
                    url: "\(server)/\(hashHex)",
                    sha256: hashHex,
                    size: imageData.count,
                    mimeType: mimeType
                )
            } catch {
                lastError = error
                continue
            }
        }

        throw lastError ?? NSError(domain: "BlossomUploader", code: -1, userInfo: [NSLocalizedDescriptionKey: "All Blossom servers failed"])
    }

    private func createAuthEvent(sha256: String, size: Int, mimeType: String) async throws -> NDKEvent {
        let (event, _) = try await ndk.publish { builder in
            builder
                .kind(24242)
                .content("Upload \(sha256)")
                .tag(["t", "upload"])
                .tag(["x", sha256])
                .tag(["size", String(size)])
                .tag(["m", mimeType])
                .tag(["expiration", String(Int(Date().timeIntervalSince1970) + 300)])
        }
        return event
    }
}

extension NDKEvent {
    var base64Encoded: String {
        // Encode the signed event as base64 JSON for Authorization header
        guard let jsonData = try? JSONEncoder().encode(self),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            return ""
        }
        return Data(jsonString.utf8).base64EncodedString()
    }
}
```

**Step 2: Verify build**

Run: Build the project
Expected: No errors (may need to adjust NDKEvent encoding)

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Services/BlossomUploader.swift
git commit -m "feat: add BlossomUploader for image uploads"
```

---

## Task 5: Create ListingCardView

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Marketplace/ListingCardView.swift`

**Step 1: Create the card view**

```swift
import SwiftUI

struct ListingCardView: View {
    let listing: Listing

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Image
            if let imageUrl = listing.primaryImage, let url = URL(string: imageUrl) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .empty:
                        Rectangle()
                            .fill(Color.gray.opacity(0.2))
                            .aspectRatio(4/3, contentMode: .fit)
                            .overlay {
                                ProgressView()
                            }
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(height: 140)
                            .clipped()
                    case .failure:
                        Rectangle()
                            .fill(Color.gray.opacity(0.2))
                            .aspectRatio(4/3, contentMode: .fit)
                            .overlay {
                                Image(systemName: "photo")
                                    .foregroundStyle(.secondary)
                            }
                    @unknown default:
                        EmptyView()
                    }
                }
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .aspectRatio(4/3, contentMode: .fit)
                    .overlay {
                        Image(systemName: "tag")
                            .font(.title)
                            .foregroundStyle(.secondary)
                    }
            }

            VStack(alignment: .leading, spacing: 4) {
                // Title
                Text(listing.title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .lineLimit(2)

                // Price
                if let price = listing.price {
                    Text(price.displayText)
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.green)
                }

                // Location
                if let location = listing.location {
                    HStack(spacing: 4) {
                        Image(systemName: "location")
                            .font(.caption2)
                        Text(location)
                            .font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        }
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay {
            if listing.isSold {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        Text("SOLD")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
            }
        }
    }
}
```

**Step 2: Verify build**

Run: Build the project
Expected: No errors

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Marketplace/ListingCardView.swift
git commit -m "feat: add ListingCardView for marketplace grid"
```

---

## Task 6: Create ListingDetailView

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Marketplace/ListingDetailView.swift`

**Step 1: Create the detail view**

```swift
import SwiftUI
@preconcurrency import NDKSwiftCore
import NDKSwiftUI

public struct ListingDetailView: View {
    @Environment(\.ndk) private var ndk
    @Environment(\.dismiss) private var dismiss

    let listing: Listing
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
                        // Share action
                        shareListing()
                    } label: {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }

                    if isOwner(ndk: ndk) {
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
    }

    private func isOwner(ndk: NDK) -> Bool {
        ndk.currentUser?.pubkey == listing.authorPubkey
    }

    private func shareListing() {
        // Create share URL or text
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
```

**Step 2: Verify build**

Run: Build the project
Expected: No errors

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Marketplace/ListingDetailView.swift
git commit -m "feat: add ListingDetailView for marketplace"
```

---

## Task 7: Create CreateListingView

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Marketplace/CreateListingView.swift`

**Step 1: Create the form view**

```swift
import SwiftUI
import PhotosUI
@preconcurrency import NDKSwiftCore

public struct CreateListingView: View {
    @Environment(\.ndk) private var ndk
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var summary = ""
    @State private var content = ""
    @State private var location = ""

    // Price
    @State private var hasPrice = false
    @State private var priceAmount = ""
    @State private var priceCurrency = "USD"
    @State private var priceFrequency: String?

    // Images
    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var uploadedImages: [String] = []
    @State private var isUploadingImages = false

    // Categories
    @State private var selectedCategories: Set<String> = []

    @State private var isPublishing = false
    @State private var errorMessage: String?

    private let currencies = ["USD", "EUR", "GBP", "BTC", "SATS"]
    private let frequencies = ["one-time", "hourly", "daily", "weekly", "monthly", "yearly"]
    private let categories = [
        "electronics", "furniture", "clothing", "books", "services",
        "vehicles", "real-estate", "jobs", "free", "wanted"
    ]

    public init() {}

    public var body: some View {
        NavigationStack {
            Form {
                // Basic Info
                Section("Details") {
                    TextField("Title", text: $title)
                    TextField("Summary (short description)", text: $summary)
                    TextField("Location (optional)", text: $location)
                }

                Section("Description") {
                    TextEditor(text: $content)
                        .frame(minHeight: 100)
                }

                // Images
                Section("Photos") {
                    PhotosPicker(selection: $selectedPhotos, maxSelectionCount: 5, matching: .images) {
                        Label("Select Photos", systemImage: "photo.on.rectangle.angled")
                    }

                    if isUploadingImages {
                        HStack {
                            ProgressView()
                            Text("Uploading...")
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !uploadedImages.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(uploadedImages, id: \.self) { url in
                                    AsyncImage(url: URL(string: url)) { image in
                                        image
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                    } placeholder: {
                                        Color.gray.opacity(0.2)
                                    }
                                    .frame(width: 80, height: 80)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                            }
                        }
                    }
                }

                // Price
                Section {
                    Toggle("Has Price", isOn: $hasPrice)

                    if hasPrice {
                        TextField("Amount", text: $priceAmount)
                            .keyboardType(.decimalPad)

                        Picker("Currency", selection: $priceCurrency) {
                            ForEach(currencies, id: \.self) { currency in
                                Text(currency).tag(currency)
                            }
                        }

                        Picker("Frequency", selection: $priceFrequency) {
                            Text("One-time").tag(nil as String?)
                            ForEach(frequencies.dropFirst(), id: \.self) { freq in
                                Text(freq.capitalized).tag(freq as String?)
                            }
                        }
                    }
                } header: {
                    Text("Price")
                }

                // Categories
                Section("Categories") {
                    ForEach(categories, id: \.self) { category in
                        Button {
                            if selectedCategories.contains(category) {
                                selectedCategories.remove(category)
                            } else {
                                selectedCategories.insert(category)
                            }
                        } label: {
                            HStack {
                                Text(category.capitalized)
                                Spacer()
                                if selectedCategories.contains(category) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }

                // Error
                if let error = errorMessage {
                    Section {
                        Text(error)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("New Listing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Post") {
                        Task { await publish() }
                    }
                    .disabled(!canPublish)
                }
            }
            .overlay {
                if isPublishing {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                        .overlay {
                            ProgressView("Publishing...")
                                .padding()
                                .background(.regularMaterial)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                }
            }
        }
        .onChange(of: selectedPhotos) { _, newPhotos in
            Task { await uploadPhotos(newPhotos) }
        }
    }

    private var canPublish: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !isPublishing &&
        !isUploadingImages
    }

    private func uploadPhotos(_ items: [PhotosPickerItem]) async {
        guard let ndk else { return }

        isUploadingImages = true
        let uploader = BlossomUploader(ndk: ndk)

        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self) {
                do {
                    let result = try await uploader.upload(imageData: data)
                    await MainActor.run {
                        uploadedImages.append(result.url)
                    }
                } catch {
                    // Handle upload error silently
                }
            }
        }

        isUploadingImages = false
    }

    private func publish() async {
        guard let ndk else { return }

        isPublishing = true
        errorMessage = nil

        let service = MarketplaceService(ndk: ndk)

        let price: ListingPrice? = hasPrice && !priceAmount.isEmpty
            ? ListingPrice(amount: priceAmount, currency: priceCurrency, frequency: priceFrequency)
            : nil

        do {
            _ = try await service.createListing(
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                summary: summary.trimmingCharacters(in: .whitespacesAndNewlines),
                content: content.trimmingCharacters(in: .whitespacesAndNewlines),
                location: location.isEmpty ? nil : location,
                price: price,
                images: uploadedImages,
                categories: Array(selectedCategories)
            )

            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }

        isPublishing = false
    }
}
```

**Step 2: Verify build**

Run: Build the project
Expected: No errors

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Marketplace/CreateListingView.swift
git commit -m "feat: add CreateListingView for posting marketplace listings"
```

---

## Task 8: Create MarketplaceView

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Marketplace/MarketplaceView.swift`

**Step 1: Create the main marketplace view**

```swift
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
struct ListingDestination: Hashable {
    let listing: Listing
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
```

**Step 2: Verify build**

Run: Build the project
Expected: No errors

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Marketplace/MarketplaceView.swift
git commit -m "feat: add MarketplaceView for browsing listings"
```

---

## Task 9: Add Marketplace Tab to MainTabView

**Files:**
- Modify: `AgoraPackage/Sources/AgoraFeature/ContentView.swift:26-62`

**Step 1: Add the Marketplace tab**

Add a new tab between Feed and Notifications:

```swift
public struct MainTabView: View {
    @Environment(SettingsManager.self) private var settings
    @State private var selectedTab = 0
    @State private var relayInfo: RelayInfo?

    public var body: some View {
        TabView(selection: $selectedTab) {
            FeedView()
                .tabItem {
                    Label {
                        Text(tabLabel)
                    } icon: {
                        if relayInfo?.icon != nil {
                            Image(systemName: "circle.fill")
                        } else {
                            Image(systemName: "antenna.radiowaves.left.and.right")
                        }
                    }
                }
                .tag(0)

            MarketplaceView()
                .tabItem {
                    Label("Market", systemImage: "tag")
                }
                .tag(1)

            NotificationsView()
                .tabItem {
                    Label("Notifications", systemImage: "bell")
                }
                .tag(2)

            WalletTabView()
                .tabItem {
                    Label("Wallet", systemImage: "creditcard")
                }
                .tag(3)

            NavigationStack {
                ProfileView()
            }
            .tabItem {
                Label("Profile", systemImage: "person")
            }
            .tag(4)
        }
        .task(id: settings.selectedRelay) {
            await loadRelayInfo()
        }
    }

    private var tabLabel: String {
        if let name = relayInfo?.name {
            return name
        }
        if let relay = settings.selectedRelay,
           let community = AgoraConstants.communityRelays.values.first(where: { $0.relay == relay }) {
            return community.name
        }
        return "Feed"
    }

    private func loadRelayInfo() async {
        guard let relay = settings.selectedRelay else {
            relayInfo = nil
            return
        }
        relayInfo = await RelayInfoService.shared.getInfo(for: relay)
    }
}
```

**Step 2: Verify build**

Run: Build the project
Expected: No errors

**Step 3: Test on simulator**

Run the app and verify:
- Marketplace tab appears between Feed and Notifications
- Tab shows "Market" with tag icon
- Tapping navigates to MarketplaceView

**Step 4: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/ContentView.swift
git commit -m "feat: add Marketplace tab to main navigation"
```

---

## Task 10: Build and Test Full Flow

**Step 1: Build the project**

Run: Build for simulator
Expected: Success with no errors

**Step 2: Manual testing checklist**

- [ ] Marketplace tab visible
- [ ] Empty state shows "No listings" when no listings exist
- [ ] Create listing (+) button works
- [ ] Can fill out listing form (title, description, price, categories)
- [ ] Image picker works (upload may need Blossom auth fix)
- [ ] Publishing creates event successfully
- [ ] New listing appears in grid
- [ ] Tapping listing opens detail view
- [ ] Category filter works
- [ ] Search filters listings
- [ ] Pull to refresh reloads listings
- [ ] Delete works for own listings

**Step 3: Final commit**

```bash
git add -A
git commit -m "feat: complete NIP-99 marketplace implementation"
```

---

## Summary

| Task | Description |
|------|-------------|
| 1 | Add EventKind.classified constant |
| 2 | Create Listing model |
| 3 | Create MarketplaceService |
| 4 | Create BlossomUploader |
| 5 | Create ListingCardView |
| 6 | Create ListingDetailView |
| 7 | Create CreateListingView |
| 8 | Create MarketplaceView |
| 9 | Add Marketplace tab |
| 10 | Build and test |

**Files Created:**
- `Models/Listing.swift`
- `Services/MarketplaceService.swift`
- `Services/BlossomUploader.swift`
- `Views/Marketplace/ListingCardView.swift`
- `Views/Marketplace/ListingDetailView.swift`
- `Views/Marketplace/CreateListingView.swift`
- `Views/Marketplace/MarketplaceView.swift`

**Files Modified:**
- `Constants/AgoraConstants.swift`
- `ContentView.swift`
