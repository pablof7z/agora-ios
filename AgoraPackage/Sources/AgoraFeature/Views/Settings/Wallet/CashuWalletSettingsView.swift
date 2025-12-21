import NDKSwiftCore
import SwiftUI

struct CashuWalletSettingsView: View {
    @Environment(NostrManager.self) private var nostrManager

    @State private var cashuManager: CashuWalletManager?
    @State private var newMintURL = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingAddMint = false

    var body: some View {
        List {
            if let manager = cashuManager {
                Section("Status") {
                    HStack {
                        Circle()
                            .fill(statusColor(for: manager.connectionStatus))
                            .frame(width: 10, height: 10)
                        Text(statusText(for: manager.connectionStatus))
                        Spacer()
                        if isLoading {
                            ProgressView()
                        }
                    }

                    if manager.isConnected {
                        HStack {
                            Text("Total Balance")
                            Spacer()
                            Text("\(manager.walletBalance) sats")
                                .font(.system(.body, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if !manager.isConnected {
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

                if manager.isConnected {
                    Section("Mints") {
                        if manager.configuredMints.isEmpty {
                            Text("No mints configured")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(manager.configuredMints, id: \.self) { mintURL in
                                MintRowView(
                                    mintURL: mintURL,
                                    balance: manager.balancesByMint[mintURL] ?? 0,
                                    onRemove: {
                                        removeMint(url: mintURL)
                                    }
                                )
                            }
                        }

                        Button {
                            showingAddMint = true
                        } label: {
                            Label("Add Mint", systemImage: "plus.circle")
                        }
                    }

                    Section("Actions") {
                        Button {
                            Task {
                                isLoading = true
                                try? await manager.refreshBalance()
                                isLoading = false
                            }
                        } label: {
                            Label("Refresh Balance", systemImage: "arrow.triangle.2.circlepath")
                        }
                        .disabled(isLoading)

                        Button(role: .destructive) {
                            Task {
                                await manager.disconnect()
                            }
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
            } else {
                Section {
                    ProgressView("Initializing...")
                }
            }
        }
        .navigationTitle("Cashu Wallet")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            cashuManager = CashuWalletManager(ndk: nostrManager.ndk)
        }
        .alert("Add Mint", isPresented: $showingAddMint) {
            TextField("https://mint.example.com", text: $newMintURL)
                .autocapitalization(.none)
                .disableAutocorrection(true)
            Button("Cancel", role: .cancel) {
                newMintURL = ""
            }
            Button("Add") {
                addMint()
            }
        } message: {
            Text("Enter the URL of a Cashu mint")
        }
    }

    private func connectWallet() {
        guard let manager = cashuManager else { return }

        isLoading = true
        errorMessage = nil

        Task {
            do {
                try await manager.connect()
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }

    private func addMint() {
        guard let manager = cashuManager, !newMintURL.isEmpty else { return }

        isLoading = true
        errorMessage = nil

        Task {
            do {
                try await manager.addMint(url: newMintURL)
                newMintURL = ""
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }

    private func removeMint(url: String) {
        guard let manager = cashuManager else { return }

        isLoading = true
        errorMessage = nil

        Task {
            do {
                try await manager.removeMint(url: url)
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }

    private func statusColor(for status: CashuWalletManager.ConnectionStatus) -> Color {
        switch status {
        case .disconnected: return .gray
        case .loading: return .yellow
        case .ready: return .green
        case .error: return .red
        }
    }

    private func statusText(for status: CashuWalletManager.ConnectionStatus) -> String {
        switch status {
        case .disconnected: return "Disconnected"
        case .loading: return "Loading..."
        case .ready: return "Ready"
        case .error(let msg): return "Error: \(msg)"
        }
    }
}

private struct MintRowView: View {
    let mintURL: String
    let balance: Int64
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(mintURL.replacingOccurrences(of: "https://", with: ""))
                .font(.system(.body, design: .monospaced))
                .lineLimit(1)

            HStack {
                Text("\(balance) sats")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button(role: .destructive) {
                    onRemove()
                } label: {
                    Image(systemName: "trash")
                        .font(.caption)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
