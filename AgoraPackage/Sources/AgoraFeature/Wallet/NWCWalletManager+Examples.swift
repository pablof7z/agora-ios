import Foundation
import NDKSwiftCore

// MARK: - Example Usage

#if DEBUG
extension NWCWalletManager {
    /// Example: Connecting to a NWC wallet
    static func exampleConnect() async throws {
        let ndk = NDK()
        let manager = NWCWalletManager(ndk: ndk)

        // Connect with a NWC URI from a wallet like Alby, Mutiny, etc.
        let uri = "nostr+walletconnect://abcd1234...?relay=wss://relay.getalby.com/v1&secret=xyz..."
        try await manager.connect(uri: uri)

        print("Connected! Status: \(manager.connectionStatus)")
        print("Balance: \(manager.walletBalance) sats")
    }

    /// Example: Creating and paying invoices
    static func examplePayments() async throws {
        let ndk = NDK()
        let manager = NWCWalletManager(ndk: ndk)

        // Reconnect from stored credentials
        try await manager.connect()

        // Get wallet info
        let info = try await manager.getInfo()
        print("Wallet alias: \(info.alias ?? "Unknown")")
        print("Supported methods: \(info.methods)")

        // Create an invoice
        let invoice = try await manager.createInvoice(
            amountSats: 1000,
            description: "Coffee payment"
        )
        print("Invoice created: \(invoice)")

        // Pay an invoice
        let paymentInvoice = "lnbc10n1..."
        try await manager.payInvoice(paymentInvoice)
        print("Payment sent!")

        // Check updated balance
        try await manager.refreshBalance()
        print("New balance: \(manager.walletBalance) sats")
    }

    /// Example: Listing transactions
    static func exampleTransactions() async throws {
        let ndk = NDK()
        let manager = NWCWalletManager(ndk: ndk)

        try await manager.connect()

        // Get last 10 transactions
        let transactions = try await manager.listTransactions(limit: 10)

        for tx in transactions {
            let type = tx.type == .incoming ? "Received" : "Sent"
            let amount = tx.amount / 1000 // Convert msat to sat
            print("\(type): \(amount) sats - \(tx.description ?? "No description")")
        }

        // Get only unpaid invoices
        let unpaidInvoices = try await manager.listTransactions(
            unpaid: true,
            type: .incoming
        )
        print("Unpaid invoices: \(unpaidInvoices.count)")
    }

    /// Example: SwiftUI integration
    static func exampleSwiftUIUsage() {
        // In a SwiftUI view:
        /*
        @State private var walletManager: NWCWalletManager

        init(ndk: NDK) {
            _walletManager = State(initialValue: NWCWalletManager(ndk: ndk))
        }

        var body: some View {
            VStack {
                switch walletManager.connectionStatus {
                case .disconnected:
                    Text("Disconnected")
                case .connecting:
                    ProgressView("Connecting...")
                case .connected:
                    VStack {
                        Text("Balance: \(walletManager.walletBalance) sats")
                        Button("Refresh") {
                            Task {
                                try? await walletManager.refreshBalance()
                            }
                        }
                    }
                case .error(let message):
                    Text("Error: \(message)")
                        .foregroundColor(.red)
                }
            }
            .task {
                // Auto-connect on appear
                try? await walletManager.connect()
            }
        }
        */
    }
}
#endif
