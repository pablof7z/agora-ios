import NDKSwiftCore
import NDKSwiftUI
import NDKSwiftCashu
import SwiftUI

struct CashuWalletSettingsView: View {
    @Environment(\.ndk) private var ndk

    @State private var wallet: NIP60Wallet?
    @State private var balance: Int64 = 0
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var isConnected = false

    var body: some View {
        List {
            Section("Status") {
                HStack {
                    Circle()
                        .fill(isConnected ? Color.green : Color.gray)
                        .frame(width: 10, height: 10)
                    Text(isConnected ? "Connected" : "Disconnected")
                    Spacer()
                    if isLoading {
                        ProgressView()
                    }
                }

                if isConnected {
                    HStack {
                        Text("Total Balance")
                        Spacer()
                        Text("\(balance) sats")
                            .font(.system(.body, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if !isConnected {
                Section("Setup") {
                    Button {
                        connectWallet()
                    } label: {
                        Label("Connect Wallet", systemImage: "link")
                    }
                    .disabled(isLoading)
                }

                Section {
                    Text("Connect to load your NIP-60 Cashu wallet from Nostr relays.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if isConnected {
                Section("Actions") {
                    Button {
                        Task {
                            await refreshBalance()
                        }
                    } label: {
                        Label("Refresh Balance", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .disabled(isLoading)

                    Button(role: .destructive) {
                        disconnect()
                    } label: {
                        Label("Disconnect", systemImage: "xmark.circle")
                    }
                }
            }

            if let error = errorMessage {
                Section("Error") {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("Cashu Wallet")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func connectWallet() {
        guard let ndk else { return }

        isLoading = true
        errorMessage = nil

        Task {
            do {
                let newWallet = try NIP60Wallet(ndk: ndk)
                try await newWallet.load()
                wallet = newWallet
                isConnected = true
                await refreshBalance()
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }

    private func refreshBalance() async {
        guard let wallet else { return }
        balance = (try? await wallet.getBalance()) ?? 0
    }

    private func disconnect() {
        wallet = nil
        isConnected = false
        balance = 0
    }
}
