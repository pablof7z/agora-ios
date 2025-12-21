import SwiftUI
@preconcurrency import NDKSwiftCore
@preconcurrency import NDKSwiftCashu

public struct WalletTabView: View {
    @Environment(\.ndk) private var ndk
    @Environment(SettingsManager.self) private var settings

    @State private var nwcManager: NWCWalletManager?
    @State private var cashuWallet: NIP60Wallet?
    @State private var sparkManager = SparkWalletManager()
    @State private var cashuBalance: Int64 = 0

    private var isCashuConnected: Bool { cashuWallet != nil }

    public init() {}

    public var body: some View {
        NavigationStack {
            Group {
                switch settings.walletType {
                case .nwc:
                    if let manager = nwcManager, manager.isConnected {
                        NWCWalletView(manager: manager)
                    } else {
                        NWCSetupView(manager: nwcManager)
                    }
                case .cashu:
                    if isCashuConnected {
                        CashuWalletView(
                            balance: cashuBalance,
                            onRefresh: refreshCashuBalance,
                            onDisconnect: disconnectCashu
                        )
                    } else {
                        CashuSetupView(onConnect: connectCashu)
                    }
                case .spark:
                    if sparkManager.connectionStatus == .connected {
                        SparkWalletView(manager: sparkManager)
                    } else {
                        SparkSetupView(manager: sparkManager)
                    }
                }
            }
            .navigationTitle("Wallet")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        ForEach(WalletType.allCases, id: \.self) { type in
                            Button {
                                settings.walletType = type
                            } label: {
                                if settings.walletType == type {
                                    Label(type.displayName, systemImage: "checkmark")
                                } else {
                                    Text(type.displayName)
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .task {
            guard let ndk else { return }
            nwcManager = NWCWalletManager(ndk: ndk)

            // Try to restore connections
            try? await nwcManager?.connect()
        }
    }

    private func connectCashu() async {
        guard let ndk else { return }
        do {
            let wallet = try NIP60Wallet(ndk: ndk)
            try await wallet.load()
            cashuWallet = wallet
            await refreshCashuBalance()
        } catch {
            print("Failed to connect Cashu wallet: \(error)")
        }
    }

    private func refreshCashuBalance() async {
        guard let wallet = cashuWallet else { return }
        cashuBalance = (try? await wallet.getBalance()) ?? 0
    }

    private func disconnectCashu() {
        cashuWallet = nil
        cashuBalance = 0
    }
}

struct NWCSetupView: View {
    let manager: NWCWalletManager?
    @State private var connectionURI = ""
    @State private var isConnecting = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "link.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.blue)

            Text("Connect Your Wallet")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Paste your NWC connection string from your wallet app (Alby, Mutiny, etc.)")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            TextField("nostr+walletconnect://...", text: $connectionURI)
                .textFieldStyle(.roundedBorder)
                .autocapitalization(.none)
                .padding(.horizontal)

            if let error = errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Button {
                Task {
                    isConnecting = true
                    errorMessage = nil
                    do {
                        try await manager?.connect(uri: connectionURI)
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                    isConnecting = false
                }
            } label: {
                if isConnecting {
                    ProgressView()
                } else {
                    Text("Connect")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(connectionURI.isEmpty || isConnecting)

            Spacer()
        }
        .padding()
    }
}

struct CashuSetupView: View {
    let onConnect: () async -> Void
    @State private var isConnecting = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "dollarsign.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.green)

            Text("Setup Cashu Wallet")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Your NIP-60 Cashu wallet stores ecash tokens on Nostr relays.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            if let error = errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Button {
                Task {
                    isConnecting = true
                    errorMessage = nil
                    await onConnect()
                    isConnecting = false
                }
            } label: {
                if isConnecting {
                    ProgressView()
                } else {
                    Text("Connect Wallet")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(isConnecting)

            Spacer()
        }
        .padding()
    }
}

struct SparkSetupView: View {
    let manager: SparkWalletManager
    @State private var showingImport = false
    @State private var mnemonicInput = ""
    @State private var isCreating = false
    @State private var isRestoring = false
    @State private var createdMnemonic: String?

    var body: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "bolt.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.yellow)

            Text("Spark Wallet")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Self-custodial Lightning wallet powered by Breez SDK.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            if let error = manager.error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            VStack(spacing: 12) {
                Button {
                    Task {
                        isCreating = true
                        do {
                            createdMnemonic = try await manager.createWallet()
                        } catch {
                            manager.error = error.localizedDescription
                        }
                        isCreating = false
                    }
                } label: {
                    if isCreating {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else {
                        Text("Create New Wallet")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isCreating || isRestoring)

                Button {
                    showingImport = true
                } label: {
                    Text("Import Existing Wallet")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(isCreating || isRestoring)

                if manager.hasSavedWallet {
                    Button {
                        Task {
                            isRestoring = true
                            await manager.restoreWalletIfExists()
                            isRestoring = false
                        }
                    } label: {
                        if isRestoring {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("Restore Saved Wallet")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.bordered)
                    .tint(.green)
                    .disabled(isCreating || isRestoring)
                }
            }
            .padding(.horizontal, 40)

            Spacer()
        }
        .padding()
        .sheet(isPresented: $showingImport) {
            SparkImportView(manager: manager)
        }
        .sheet(item: $createdMnemonic) { mnemonic in
            SparkMnemonicView(mnemonic: mnemonic)
        }
    }
}

extension String: @retroactive Identifiable {
    public var id: String { self }
}

struct SparkImportView: View {
    let manager: SparkWalletManager
    @Environment(\.dismiss) private var dismiss
    @State private var mnemonicInput = ""
    @State private var isImporting = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Enter your 12 or 24 word recovery phrase, separated by spaces.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                TextEditor(text: $mnemonicInput)
                    .font(.body.monospaced())
                    .autocapitalization(.none)
                    .frame(height: 120)
                    .padding(8)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .padding(.horizontal)

                if let error = errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Button {
                    Task {
                        isImporting = true
                        errorMessage = nil
                        do {
                            try await manager.importWallet(mnemonic: mnemonicInput.trimmingCharacters(in: .whitespacesAndNewlines))
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                        isImporting = false
                    }
                } label: {
                    if isImporting {
                        ProgressView()
                    } else {
                        Text("Import Wallet")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(mnemonicInput.isEmpty || isImporting)

                Spacer()
            }
            .padding(.top)
            .navigationTitle("Import Wallet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

struct SparkMnemonicView: View {
    let mnemonic: String
    @Environment(\.dismiss) private var dismiss
    @State private var hasCopied = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.orange)

                Text("Save Your Recovery Phrase")
                    .font(.title2)
                    .fontWeight(.semibold)

                Text("Write down these words in order and store them safely. This is the ONLY way to recover your wallet.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Text(mnemonic)
                    .font(.body.monospaced())
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .padding(.horizontal)

                Button {
                    UIPasteboard.general.string = mnemonic
                    hasCopied = true
                } label: {
                    Label(hasCopied ? "Copied!" : "Copy to Clipboard", systemImage: hasCopied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("I've Saved My Phrase") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .padding(.bottom)
            }
            .padding()
            .navigationTitle("Recovery Phrase")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled()
        }
    }
}

struct SparkWalletView: View {
    let manager: SparkWalletManager
    @State private var showingReceive = false
    @State private var showingSend = false

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Text("\(manager.balance)")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                Text("sats")
                    .font(.title3)
                    .foregroundStyle(.secondary)

                if let fiatValue = manager.formatFiat(manager.balance) {
                    Text("≈ \(fiatValue)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 40)

            if let address = manager.lightningAddress {
                HStack {
                    Image(systemName: "bolt.fill")
                        .foregroundStyle(.yellow)
                    Text(address)
                        .font(.subheadline)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(.systemGray6))
                .clipShape(Capsule())
                .onTapGesture {
                    UIPasteboard.general.string = address
                }
            }

            HStack(spacing: 20) {
                Button {
                    showingReceive = true
                } label: {
                    VStack {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.title)
                        Text("Receive")
                    }
                }
                .buttonStyle(.bordered)
                .tint(.green)

                Button {
                    showingSend = true
                } label: {
                    VStack {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title)
                        Text("Send")
                    }
                }
                .buttonStyle(.bordered)
                .tint(.orange)
            }

            if manager.isLoading {
                ProgressView("Syncing...")
            }

            Spacer()

            Button {
                Task { await manager.sync() }
            } label: {
                Label("Sync", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)

            Button("Disconnect", role: .destructive) {
                Task {
                    await manager.disconnect(clearMnemonic: false)
                }
            }
            .padding(.bottom)
        }
        .sheet(isPresented: $showingReceive) {
            SparkReceiveView(manager: manager)
        }
        .sheet(isPresented: $showingSend) {
            SparkSendView(manager: manager)
        }
    }
}

struct SparkReceiveView: View {
    let manager: SparkWalletManager
    @Environment(\.dismiss) private var dismiss
    @State private var amount = ""
    @State private var invoice: String?
    @State private var isGenerating = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if let invoice = invoice {
                    Text(invoice)
                        .font(.system(.caption, design: .monospaced))
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .contextMenu {
                            Button("Copy") {
                                UIPasteboard.general.string = invoice
                            }
                        }

                    Button("Copy Invoice") {
                        UIPasteboard.general.string = invoice
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Generate New") {
                        self.invoice = nil
                        amount = ""
                    }
                    .buttonStyle(.bordered)
                } else {
                    TextField("Amount (sats)", text: $amount)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                        .padding()

                    if let error = errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    Button {
                        Task {
                            isGenerating = true
                            errorMessage = nil
                            do {
                                if let sats = UInt64(amount) {
                                    invoice = try await manager.createInvoice(amountSats: sats, description: "Agora payment")
                                }
                            } catch {
                                errorMessage = error.localizedDescription
                            }
                            isGenerating = false
                        }
                    } label: {
                        if isGenerating {
                            ProgressView()
                        } else {
                            Text("Generate Invoice")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(amount.isEmpty || isGenerating)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Receive")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

struct SparkSendView: View {
    let manager: SparkWalletManager
    @Environment(\.dismiss) private var dismiss
    @State private var invoice = ""
    @State private var isSending = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                TextField("Lightning Invoice or Address", text: $invoice, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(3...6)
                    .autocapitalization(.none)
                    .padding()

                if let error = errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Button {
                    Task {
                        isSending = true
                        errorMessage = nil
                        do {
                            try await manager.pay(invoice: invoice)
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                        isSending = false
                    }
                } label: {
                    if isSending {
                        ProgressView()
                    } else {
                        Text("Pay")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(invoice.isEmpty || isSending)

                Spacer()
            }
            .padding()
            .navigationTitle("Send")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

struct NWCWalletView: View {
    let manager: NWCWalletManager
    @State private var showingReceive = false
    @State private var showingSend = false

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Text("\(manager.walletBalance)")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                Text("sats")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 40)

            HStack(spacing: 20) {
                Button {
                    showingReceive = true
                } label: {
                    VStack {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.title)
                        Text("Receive")
                    }
                }
                .buttonStyle(.bordered)

                Button {
                    showingSend = true
                } label: {
                    VStack {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title)
                        Text("Send")
                    }
                }
                .buttonStyle(.bordered)
            }

            Spacer()

            Button("Disconnect", role: .destructive) {
                Task {
                    await manager.disconnect()
                    manager.clearKeychain()
                }
            }
            .padding(.bottom)
        }
        .sheet(isPresented: $showingReceive) {
            NWCReceiveView(manager: manager)
        }
        .sheet(isPresented: $showingSend) {
            NWCSendView(manager: manager)
        }
    }
}

struct CashuWalletView: View {
    let balance: Int64
    let onRefresh: () async -> Void
    let onDisconnect: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Text("\(balance)")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                Text("sats")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 40)

            Button {
                Task {
                    await onRefresh()
                }
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)

            Spacer()

            Button("Disconnect", role: .destructive) {
                onDisconnect()
            }
            .padding(.bottom)
        }
    }
}

struct NWCReceiveView: View {
    let manager: NWCWalletManager
    @Environment(\.dismiss) private var dismiss
    @State private var amount = ""
    @State private var invoice: String?
    @State private var isGenerating = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if let invoice = invoice {
                    Text(invoice)
                        .font(.system(.caption, design: .monospaced))
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .contextMenu {
                            Button("Copy") {
                                UIPasteboard.general.string = invoice
                            }
                        }

                    Button("Copy Invoice") {
                        UIPasteboard.general.string = invoice
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    TextField("Amount (sats)", text: $amount)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                        .padding()

                    Button {
                        Task {
                            isGenerating = true
                            if let sats = Int64(amount) {
                                invoice = try? await manager.createInvoice(amountSats: sats, description: nil)
                            }
                            isGenerating = false
                        }
                    } label: {
                        if isGenerating {
                            ProgressView()
                        } else {
                            Text("Generate Invoice")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(amount.isEmpty || isGenerating)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Receive")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

struct NWCSendView: View {
    let manager: NWCWalletManager
    @Environment(\.dismiss) private var dismiss
    @State private var invoice = ""
    @State private var isSending = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                TextField("Lightning Invoice", text: $invoice, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(3...6)
                    .padding()

                if let error = errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Button {
                    Task {
                        isSending = true
                        errorMessage = nil
                        do {
                            try await manager.payInvoice(invoice)
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                        isSending = false
                    }
                } label: {
                    if isSending {
                        ProgressView()
                    } else {
                        Text("Pay Invoice")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(invoice.isEmpty || isSending)

                Spacer()
            }
            .padding()
            .navigationTitle("Send")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
