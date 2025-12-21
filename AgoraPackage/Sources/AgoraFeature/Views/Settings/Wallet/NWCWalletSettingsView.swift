import NDKSwiftCore
import NDKSwiftUI
import SwiftUI

struct NWCWalletSettingsView: View {
    @Environment(\.ndk) private var ndk
    @Environment(\.pendingNWCUri) private var pendingNWCUri

    @State private var nwcManager: NWCWalletManager?
    @State private var connectionURI = ""
    @State private var isConnecting = false
    @State private var showingPairingSheet = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            if let manager = nwcManager {
                Section("Status") {
                    HStack {
                        Circle()
                            .fill(statusColor(for: manager.connectionStatus))
                            .frame(width: 10, height: 10)
                        Text(statusText(for: manager.connectionStatus))
                        Spacer()
                        if isConnecting {
                            ProgressView()
                        }
                    }

                    if manager.isConnected {
                        HStack {
                            Text("Balance")
                            Spacer()
                            Text("\(manager.walletBalance) sats")
                                .font(.system(.body, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if !manager.isConnected {
                    Section("Quick Connect") {
                        Button {
                            showingPairingSheet = true
                        } label: {
                            Label("Connect with Wallet App", systemImage: "wallet.pass.fill")
                        }
                        .disabled(isConnecting)
                    }

                    Section("Manual Connect") {
                        TextField("nostr+walletconnect://...", text: $connectionURI)
                            .font(.system(.body, design: .monospaced))
                            .autocapitalization(.none)
                            .disableAutocorrection(true)

                        Button {
                            connectWithURI()
                        } label: {
                            Label("Connect with URI", systemImage: "link")
                        }
                        .disabled(connectionURI.isEmpty || isConnecting)

                        Button {
                            reconnectFromKeychain()
                        } label: {
                            Label("Reconnect Saved Wallet", systemImage: "arrow.clockwise")
                        }
                        .disabled(isConnecting)
                    }

                    Section {
                        Text("Use Quick Connect to pair with Alby, Primal, or other NWC wallets. Or paste a connection URI manually.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if manager.isConnected {
                    Section("Actions") {
                        Button {
                            Task {
                                try? await manager.refreshBalance()
                            }
                        } label: {
                            Label("Refresh Balance", systemImage: "arrow.triangle.2.circlepath")
                        }

                        Button {
                            Task {
                                let info = try? await manager.getInfo()
                                if let alias = info?.alias {
                                    errorMessage = "Connected to: \(alias)"
                                }
                            }
                        } label: {
                            Label("Get Wallet Info", systemImage: "info.circle")
                        }

                        Button(role: .destructive) {
                            Task {
                                await manager.disconnect()
                            }
                        } label: {
                            Label("Disconnect", systemImage: "xmark.circle")
                        }
                    }

                    Section("Danger Zone") {
                        Button(role: .destructive) {
                            manager.clearKeychain()
                            Task {
                                await manager.disconnect()
                            }
                        } label: {
                            Label("Clear Saved Connection", systemImage: "trash")
                        }
                    }
                }

                if let error = errorMessage {
                    Section("Info") {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(error.contains("Error") ? .red : .secondary)
                    }
                }
            } else {
                Section {
                    ProgressView("Initializing...")
                }
            }
        }
        .navigationTitle("NWC Wallet")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard let ndk else { return }
            nwcManager = NWCWalletManager(ndk: ndk)
        }
        .sheet(isPresented: $showingPairingSheet) {
            NWCPairingView { uri in
                connectionURI = uri
                connectWithURI()
                showingPairingSheet = false
            }
        }
        .onChange(of: pendingNWCUri.wrappedValue) { _, newValue in
            if let uri = newValue {
                connectionURI = uri
                connectWithURI()
                pendingNWCUri.wrappedValue = nil
            }
        }
    }

    private func connectWithURI() {
        guard let manager = nwcManager else { return }

        isConnecting = true
        errorMessage = nil

        Task {
            do {
                try await manager.connect(uri: connectionURI)
                connectionURI = ""
            } catch {
                errorMessage = "Error: \(error.localizedDescription)"
            }
            isConnecting = false
        }
    }

    private func reconnectFromKeychain() {
        guard let manager = nwcManager else { return }

        isConnecting = true
        errorMessage = nil

        Task {
            do {
                try await manager.connect()
            } catch WalletError.notConnected {
                errorMessage = "No saved connection found"
            } catch {
                errorMessage = "Error: \(error.localizedDescription)"
            }
            isConnecting = false
        }
    }

    private func statusColor(for status: NWCWalletManager.ConnectionStatus) -> Color {
        switch status {
        case .disconnected: return .gray
        case .connecting: return .yellow
        case .connected: return .green
        case .error: return .red
        }
    }

    private func statusText(for status: NWCWalletManager.ConnectionStatus) -> String {
        switch status {
        case .disconnected: return "Disconnected"
        case .connecting: return "Connecting..."
        case .connected: return "Connected"
        case .error(let msg): return "Error: \(msg)"
        }
    }
}
