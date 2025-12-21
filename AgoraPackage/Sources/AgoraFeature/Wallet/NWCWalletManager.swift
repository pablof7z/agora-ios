import Foundation
import NDKSwiftCore
import Security

/// NWC (Nostr Wallet Connect) wallet manager implementing NIP-47
///
/// This manager provides a full implementation of the Nostr Wallet Connect protocol,
/// allowing Lightning wallet operations over Nostr relays.
///
/// # Features
/// - Full NIP-47 protocol support (get_info, get_balance, make_invoice, pay_invoice, lookup_invoice, list_transactions)
/// - Automatic URI parsing and validation (nostr+walletconnect://...)
/// - Secure keychain storage of connection credentials
/// - Encrypted communication using NIP-04
/// - Observable state management with SwiftUI integration
///
/// # Usage
/// ```swift
/// let ndk = NDK()
/// let manager = NWCWalletManager(ndk: ndk)
///
/// // Connect with a NWC URI
/// let uri = "nostr+walletconnect://pubkey?relay=wss://relay.example.com&secret=secret"
/// try await manager.connect(uri: uri)
///
/// // Check balance
/// try await manager.refreshBalance()
/// print(manager.walletBalance)
///
/// // Create invoice
/// let invoice = try await manager.createInvoice(amountSats: 1000, description: "Payment")
///
/// // Pay invoice
/// try await manager.payInvoice(invoice)
///
/// // List transactions
/// let transactions = try await manager.listTransactions(limit: 10)
/// ```
///
/// # Connection URI Format
/// ```
/// nostr+walletconnect://<wallet-pubkey>?relay=<relay-url>&secret=<client-secret>&lud16=<optional-address>
/// ```
///
/// # Thread Safety
/// This class uses `@MainActor` isolation to ensure all operations happen on the main thread,
/// making it safe to use with SwiftUI views.
@MainActor
@Observable
public final class NWCWalletManager {
    private let ndk: NDK
    private var nwcWallet: NDKNWCWallet?
    private var connectionURI: String?

    public private(set) var walletBalance: Int64 = 0
    public private(set) var connectionStatus: ConnectionStatus = .disconnected

    public enum ConnectionStatus: Equatable, Sendable {
        case disconnected
        case connecting
        case connected
        case error(String)
    }

    public var balance: Int64 {
        get async { walletBalance }
    }

    public var isConnected: Bool {
        connectionStatus == .connected
    }

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    /// Connect to a NWC wallet using a connection URI
    ///
    /// This method parses the NWC URI, establishes a connection to the wallet service,
    /// and stores the URI securely in the keychain for future reconnection.
    ///
    /// - Parameter uri: NWC connection URI in the format:
    ///   `nostr+walletconnect://pubkey?relay=wss://...&secret=...`
    /// - Throws: `WalletError.connectionFailed` if the URI is invalid or connection fails
    public func connect(uri: String) async throws {
        connectionStatus = .connecting
        connectionURI = uri

        guard uri.hasPrefix("nostr+walletconnect://") else {
            connectionStatus = .error("Invalid NWC URI format")
            throw WalletError.connectionFailed("Invalid NWC URI format")
        }

        do {
            let wallet = try await NDKNWCWallet(ndk: ndk, connectionURI: uri)
            try await wallet.connect()

            nwcWallet = wallet

            saveURIToKeychain(uri)

            connectionStatus = .connected

            try await refreshBalance()
        } catch {
            nwcWallet = nil
            connectionStatus = .error(error.localizedDescription)
            throw WalletError.connectionFailed(error.localizedDescription)
        }
    }

    /// Reconnect using stored credentials from keychain
    ///
    /// This method retrieves the previously saved NWC URI from the keychain
    /// and attempts to reconnect to the wallet.
    ///
    /// - Throws: `WalletError.notConnected` if no stored credentials are found
    public func connect() async throws {
        guard let uri = loadURIFromKeychain() else {
            throw WalletError.notConnected
        }
        try await connect(uri: uri)
    }

    public func disconnect() async {
        if let wallet = nwcWallet {
            await wallet.disconnect()
        }
        nwcWallet = nil
        connectionStatus = .disconnected
        walletBalance = 0
    }

    /// Create a Lightning invoice for receiving payment
    ///
    /// - Parameters:
    ///   - amountSats: Amount in satoshis
    ///   - description: Optional payment description
    /// - Returns: Bolt11 Lightning invoice string
    /// - Throws: `WalletError.notConnected` if not connected, or `WalletError.paymentFailed` on error
    public func createInvoice(amountSats: Int64, description: String?) async throws -> String {
        guard isConnected, let wallet = nwcWallet else {
            throw WalletError.notConnected
        }

        do {
            let amountMsat = amountSats * 1000
            let response = try await wallet.makeInvoice(
                amount: amountMsat,
                description: description,
                descriptionHash: nil,
                expiry: nil
            )

            guard let invoice = response.invoice else {
                throw WalletError.paymentFailed("No invoice returned from wallet")
            }

            return invoice
        } catch {
            throw WalletError.paymentFailed(error.localizedDescription)
        }
    }

    /// Pay a Lightning invoice
    ///
    /// This method sends a payment request to the wallet and automatically
    /// refreshes the balance after successful payment.
    ///
    /// - Parameter invoice: Bolt11 Lightning invoice string
    /// - Throws: `WalletError.notConnected` if not connected, or `WalletError.paymentFailed` on error
    public func payInvoice(_ invoice: String) async throws {
        guard isConnected, let wallet = nwcWallet else {
            throw WalletError.notConnected
        }

        do {
            _ = try await wallet.payInvoice(invoice, amount: nil)
            try await refreshBalance()
        } catch {
            throw WalletError.paymentFailed(error.localizedDescription)
        }
    }

    public func lookupInvoice(paymentHash: String? = nil, invoice: String? = nil) async throws -> Transaction {
        guard isConnected, let wallet = nwcWallet else {
            throw WalletError.notConnected
        }

        do {
            return try await wallet.lookupInvoice(paymentHash: paymentHash, invoice: invoice)
        } catch {
            throw WalletError.paymentFailed(error.localizedDescription)
        }
    }

    /// List wallet transactions with optional filtering
    ///
    /// - Parameters:
    ///   - from: Filter transactions after this date
    ///   - until: Filter transactions before this date
    ///   - limit: Maximum number of transactions to return
    ///   - offset: Number of transactions to skip
    ///   - unpaid: Filter for unpaid invoices only
    ///   - type: Filter by transaction type (incoming/outgoing)
    /// - Returns: Array of transactions matching the filters
    /// - Throws: `WalletError.notConnected` if not connected
    public func listTransactions(
        from: Date? = nil,
        until: Date? = nil,
        limit: Int? = nil,
        offset: Int? = nil,
        unpaid: Bool? = nil,
        type: TransactionType? = nil
    ) async throws -> [Transaction] {
        guard isConnected, let wallet = nwcWallet else {
            throw WalletError.notConnected
        }

        do {
            return try await wallet.listTransactions(
                from: from,
                until: until,
                limit: limit,
                offset: offset,
                unpaid: unpaid,
                type: type
            )
        } catch {
            throw WalletError.paymentFailed(error.localizedDescription)
        }
    }

    public func getInfo() async throws -> GetInfoResponse {
        guard isConnected, let wallet = nwcWallet else {
            throw WalletError.notConnected
        }

        do {
            return try await wallet.getInfo()
        } catch {
            throw WalletError.connectionFailed(error.localizedDescription)
        }
    }

    public func refreshBalance() async throws {
        guard isConnected, let wallet = nwcWallet else {
            throw WalletError.notConnected
        }

        do {
            let response = try await wallet.getBalanceResponse()
            let sats = response.balance / 1000
            walletBalance = sats
        } catch {
            throw WalletError.connectionFailed(error.localizedDescription)
        }
    }

    private let keychainService = "com.agora.nwc"
    private let keychainAccount = "nwc_uri"

    private func saveURIToKeychain(_ uri: String) {
        guard let data = uri.data(using: .utf8) else { return }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecValueData as String: data
        ]

        SecItemDelete(query as CFDictionary)
        SecItemAdd(query as CFDictionary, nil)
    }

    private func loadURIFromKeychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess,
              let data = result as? Data,
              let uri = String(data: data, encoding: .utf8) else {
            return nil
        }

        return uri
    }

    public func clearKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        SecItemDelete(query as CFDictionary)
    }
}
