import SwiftUI

struct SparkWalletSettingsView: View {
    @Environment(SparkWalletManager.self) private var walletManager

    @State private var showingCreateWallet = false
    @State private var showingImportWallet = false
    @State private var showingMnemonic = false
    @State private var importMnemonic = ""
    @State private var isProcessing = false

    var body: some View {
        List {
            Section("Status") {
                HStack {
                    Image(systemName: walletManager.connectionStatus.icon)
                        .foregroundStyle(walletManager.connectionStatus.color)
                    Text(walletManager.connectionStatus.description)
                    Spacer()
                    if walletManager.isLoading {
                        ProgressView()
                    }
                }

                if walletManager.connectionStatus == .connected {
                    HStack {
                        Text("Balance")
                        Spacer()
                        Text("\(walletManager.balance) sats")
                            .font(.system(.body, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    if let address = walletManager.lightningAddress {
                        HStack {
                            Text("Lightning Address")
                            Spacer()
                            Text(address)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }

            if walletManager.connectionStatus == .disconnected {
                Section("Setup") {
                    if walletManager.hasSavedWallet {
                        Button {
                            Task {
                                await walletManager.restoreWalletIfExists()
                            }
                        } label: {
                            Label("Restore Saved Wallet", systemImage: "arrow.clockwise")
                        }
                    }

                    Button {
                        showingCreateWallet = true
                    } label: {
                        Label("Create New Wallet", systemImage: "plus.circle")
                    }

                    Button {
                        showingImportWallet = true
                    } label: {
                        Label("Import Existing Wallet", systemImage: "square.and.arrow.down")
                    }
                }
            }

            if walletManager.connectionStatus == .connected {
                Section("Actions") {
                    Button {
                        Task {
                            await walletManager.sync()
                        }
                    } label: {
                        Label("Sync Wallet", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .disabled(walletManager.isLoading)

                    Button {
                        showingMnemonic = true
                    } label: {
                        Label("View Recovery Phrase", systemImage: "key")
                    }

                    Button(role: .destructive) {
                        Task {
                            await walletManager.disconnect(clearMnemonic: false)
                        }
                    } label: {
                        Label("Disconnect", systemImage: "xmark.circle")
                    }
                }

                Section("Danger Zone") {
                    Button(role: .destructive) {
                        Task {
                            await walletManager.disconnect(clearMnemonic: true)
                        }
                    } label: {
                        Label("Delete Wallet", systemImage: "trash")
                    }
                }
            }

            if let error = walletManager.error {
                Section("Error") {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
        }
        .navigationTitle("Spark Wallet")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Create New Wallet", isPresented: $showingCreateWallet) {
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                Task {
                    isProcessing = true
                    _ = try? await walletManager.createWallet()
                    isProcessing = false
                    showingMnemonic = true
                }
            }
        } message: {
            Text("This will create a new Lightning wallet. Make sure to save your recovery phrase!")
        }
        .sheet(isPresented: $showingImportWallet) {
            NavigationStack {
                ImportWalletView(
                    mnemonic: $importMnemonic,
                    isProcessing: $isProcessing
                ) {
                    Task {
                        isProcessing = true
                        try? await walletManager.importWallet(mnemonic: importMnemonic)
                        isProcessing = false
                        showingImportWallet = false
                        importMnemonic = ""
                    }
                }
            }
        }
        .sheet(isPresented: $showingMnemonic) {
            NavigationStack {
                MnemonicDisplayView(mnemonic: walletManager.retrieveMnemonic())
            }
        }
    }
}

private struct ImportWalletView: View {
    @Binding var mnemonic: String
    @Binding var isProcessing: Bool
    let onImport: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section("Recovery Phrase") {
                TextEditor(text: $mnemonic)
                    .frame(minHeight: 100)
                    .font(.system(.body, design: .monospaced))
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
            }

            Section {
                Text("Enter your 12 or 24 word recovery phrase, separated by spaces.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Import Wallet")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Import") {
                    onImport()
                }
                .disabled(mnemonic.split(separator: " ").count < 12 || isProcessing)
            }
        }
        .overlay {
            if isProcessing {
                ProgressView("Importing...")
                    .padding()
                    .background(.regularMaterial)
                    .cornerRadius(10)
            }
        }
    }
}

private struct MnemonicDisplayView: View {
    let mnemonic: String?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if let mnemonic = mnemonic {
                Section("Recovery Phrase") {
                    Text(mnemonic)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                }

                Section {
                    Text("Write down these words in order and store them safely. Anyone with this phrase can access your funds.")
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Section {
                    Button {
                        UIPasteboard.general.string = mnemonic
                    } label: {
                        Label("Copy to Clipboard", systemImage: "doc.on.doc")
                    }
                }
            } else {
                Section {
                    Text("No recovery phrase available")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Recovery Phrase")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    dismiss()
                }
            }
        }
    }
}
