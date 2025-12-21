import SwiftUI
@preconcurrency import NDKSwiftCore
import NDKSwiftUI

/// Sheet for sending zaps to a post
struct ZapSheet: View {
    @Environment(\.ndk) private var ndk
    @Environment(\.dismiss) private var dismiss

    let post: Post

    @State private var selectedAmount: Int = 1000
    @State private var comment = ""
    @State private var isSending = false
    @State private var errorMessage: String?

    private let presetAmounts = [100, 500, 1000, 5000, 10000, 50000]

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // Author info
                if let ndk {
                    HStack {
                        NDKUIProfilePicture(ndk: ndk, pubkey: post.authorPubkey, size: 44)
                        VStack(alignment: .leading) {
                            NDKUIDisplayName(ndk: ndk, pubkey: post.authorPubkey, fallbackStyle: .npub)
                                .font(.headline)
                            Text("Zap this note")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal)
                }

                // Amount selector
                VStack(spacing: 12) {
                    Text("\(selectedAmount)")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                    Text("sats")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }

                // Preset amounts
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 12) {
                    ForEach(presetAmounts, id: \.self) { amount in
                        Button {
                            selectedAmount = amount
                        } label: {
                            Text(formatAmount(amount))
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(selectedAmount == amount ? Color.orange : Color(.systemGray5))
                                .foregroundStyle(selectedAmount == amount ? .white : .primary)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)

                // Comment field
                TextField("Add a comment (optional)", text: $comment)
                    .textFieldStyle(.roundedBorder)
                    .padding(.horizontal)

                Spacer()

                // Error message
                if let error = errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .padding(.horizontal)
                }

                // Zap button
                Button {
                    Task { await sendZap() }
                } label: {
                    HStack {
                        if isSending {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "bolt.fill")
                            Text("Zap \(formatAmount(selectedAmount)) sats")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.orange)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .disabled(isSending)
                .padding(.horizontal)
                .padding(.bottom)
            }
            .navigationTitle("Send Zap")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .glassSheetBackground()
        .presentationDetents([.medium])
    }

    private func formatAmount(_ amount: Int) -> String {
        if amount >= 1000 {
            return "\(amount / 1000)k"
        }
        return "\(amount)"
    }

    private func sendZap() async {
        guard let ndk else {
            errorMessage = "No connection available"
            return
        }

        isSending = true
        errorMessage = nil

        do {
            // Create zap request
            let zapRequest = try await InteractionService.createZapRequest(
                ndk: ndk,
                for: post.event,
                amountSats: selectedAmount,
                comment: comment
            )

            // For now, we'll just show a message that zaps require wallet integration
            // Full zap implementation would need:
            // 1. Fetch recipient's LNURL from their profile
            // 2. Send zap request to LNURL endpoint
            // 3. Get invoice and pay it
            errorMessage = "Zap request created. Wallet integration needed to complete payment."

            // In a full implementation:
            // try await WalletService.payZap(zapRequest: zapRequest, amountSats: selectedAmount)
            // dismiss()

        } catch {
            errorMessage = error.localizedDescription
        }

        isSending = false
    }
}
