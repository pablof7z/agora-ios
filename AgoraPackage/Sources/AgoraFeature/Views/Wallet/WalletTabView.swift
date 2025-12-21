import SwiftUI
import NDKSwiftCore

public struct WalletTabView: View {
    @Environment(NDK.self) private var ndk
    @Environment(SettingsManager.self) private var settings

    @State private var nwcManager: NWCWalletManager?
    @State private var cashuManager: CashuWalletManager?
    @State private var sparkManager = SparkWalletManager()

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
                    if let manager = cashuManager, manager.isConnected {
                        CashuWalletView(manager: manager)
                    } else {
                        CashuSetupView(manager: cashuManager)
                    }
                case .spark:
                    SparkSetupView(manager: sparkManager)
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
            nwcManager = NWCWalletManager(ndk: ndk)
            cashuManager = CashuWalletManager(ndk: ndk)

            // Try to restore connections
            try? await nwcManager?.connect()
            try? await cashuManager?.connect()
        }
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
    let manager: CashuWalletManager?
    @State private var mintURL = "https://mint.minibits.cash/Bitcoin"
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

            Text("Your Cashu wallet stores ecash tokens. Add a mint to get started.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            TextField("Mint URL", text: $mintURL)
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
                        try await manager?.connect()
                        try await manager?.addMint(url: mintURL)
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                    isConnecting = false
                }
            } label: {
                if isConnecting {
                    ProgressView()
                } else {
                    Text("Setup Wallet")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(mintURL.isEmpty || isConnecting)

            Spacer()
        }
        .padding()
    }
}

struct SparkSetupView: View {
    let manager: SparkWalletManager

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

            Text("Coming Soon!")
                .font(.headline)
                .foregroundStyle(.orange)
                .padding()
                .background(Color.orange.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            Spacer()
        }
        .padding()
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
    let manager: CashuWalletManager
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

            if !manager.configuredMints.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Mints")
                        .font(.headline)
                    ForEach(manager.configuredMints, id: \.self) { mint in
                        Text(mint)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }

            Spacer()

            Button("Disconnect", role: .destructive) {
                Task {
                    await manager.disconnect()
                }
            }
            .padding(.bottom)
        }
        .sheet(isPresented: $showingReceive) {
            CashuReceiveView(manager: manager)
        }
        .sheet(isPresented: $showingSend) {
            CashuSendView(manager: manager)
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

struct CashuReceiveView: View {
    let manager: CashuWalletManager
    @Environment(\.dismiss) private var dismiss
    @State private var tokenInput = ""
    @State private var isReceiving = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Paste a Cashu token to receive")
                    .font(.headline)

                TextField("cashuA...", text: $tokenInput, axis: .vertical)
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
                        isReceiving = true
                        errorMessage = nil
                        do {
                            try await manager.receiveToken(tokenInput)
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                        isReceiving = false
                    }
                } label: {
                    if isReceiving {
                        ProgressView()
                    } else {
                        Text("Receive Token")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(tokenInput.isEmpty || isReceiving)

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

struct CashuSendView: View {
    let manager: CashuWalletManager
    @Environment(\.dismiss) private var dismiss
    @State private var amount = ""
    @State private var token: String?
    @State private var isSending = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if let token = token {
                    Text("Token Created")
                        .font(.headline)

                    Text(token)
                        .font(.system(.caption, design: .monospaced))
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    Button("Copy Token") {
                        UIPasteboard.general.string = token
                    }
                    .buttonStyle(.borderedProminent)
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
                            isSending = true
                            errorMessage = nil
                            do {
                                if let sats = Int64(amount) {
                                    token = try await manager.createToken(amount: sats)
                                }
                            } catch {
                                errorMessage = error.localizedDescription
                            }
                            isSending = false
                        }
                    } label: {
                        if isSending {
                            ProgressView()
                        } else {
                            Text("Create Token")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(amount.isEmpty || isSending)
                }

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
