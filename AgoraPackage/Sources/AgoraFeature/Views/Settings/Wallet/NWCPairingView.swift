import SwiftUI

/// Sheet view for NIP-1777 wallet pairing via deep links
struct NWCPairingView: View {
    @Environment(\.dismiss) private var dismiss

    let onPairingComplete: (String) -> Void

    @State private var isOpening = false
    @State private var selectedWallet: NWCDeepLinkHandler.WalletApp?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Select a wallet app to connect. The wallet will ask you to approve the connection.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Section("Available Wallets") {
                    ForEach(NWCDeepLinkHandler.supportedWallets) { wallet in
                        Button {
                            openWallet(wallet)
                        } label: {
                            HStack {
                                Image(systemName: wallet.iconName)
                                    .foregroundStyle(.blue)
                                    .frame(width: 24)

                                Text(wallet.name)
                                    .foregroundStyle(.primary)

                                Spacer()

                                if isOpening && selectedWallet?.id == wallet.id {
                                    ProgressView()
                                } else {
                                    Image(systemName: "arrow.up.forward.app")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .disabled(isOpening)
                    }
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("How it works")
                            .font(.headline)

                        Text("1. Tap a wallet to open it")
                        Text("2. Approve the connection in your wallet")
                        Text("3. You'll be redirected back to Agora")
                        Text("4. Your wallet is now connected!")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Connect Wallet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func openWallet(_ wallet: NWCDeepLinkHandler.WalletApp) {
        isOpening = true
        selectedWallet = wallet

        Task {
            let opened = await NWCDeepLinkHandler.openWallet(wallet)
            if !opened {
                isOpening = false
                selectedWallet = nil
            }
            // Note: View will be dismissed when deep link callback arrives
            // If wallet isn't installed, user stays here
        }
    }
}
