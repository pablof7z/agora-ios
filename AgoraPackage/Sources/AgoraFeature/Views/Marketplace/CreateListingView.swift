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
                            publishingOverlay
                        }
                }
            }
        }
        .glassSheetBackground()
        .onChange(of: selectedPhotos) { _, newPhotos in
            Task { await uploadPhotos(newPhotos) }
        }
    }

    @ViewBuilder
    private var publishingOverlay: some View {
        if #available(iOS 26.0, *) {
            ProgressView("Publishing...")
                .padding()
                .background(.clear)
                .glassEffect()
                .clipShape(RoundedRectangle(cornerRadius: 12))
        } else {
            ProgressView("Publishing...")
                .padding()
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12))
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
