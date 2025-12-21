import SwiftUI

public struct ListingCardView: View {
    public let listing: Listing

    public init(listing: Listing) {
        self.listing = listing
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Image
            if let imageUrl = listing.primaryImage, let url = URL(string: imageUrl) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .empty:
                        Rectangle()
                            .fill(Color.gray.opacity(0.2))
                            .frame(height: 140)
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
                            .frame(height: 140)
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
                    .frame(height: 140)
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
                soldOverlay
            }
        }
    }

    @ViewBuilder
    private var soldOverlay: some View {
        if #available(iOS 26.0, *) {
            RoundedRectangle(cornerRadius: 12)
                .fill(.clear)
                .glassEffect()
                .overlay {
                    Text("SOLD")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Item sold")
        } else {
            RoundedRectangle(cornerRadius: 12)
                .fill(.ultraThinMaterial)
                .overlay {
                    Text("SOLD")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Item sold")
        }
    }
}
