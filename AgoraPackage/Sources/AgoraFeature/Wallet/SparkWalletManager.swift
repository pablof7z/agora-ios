@preconcurrency import BreezSdkSpark
import Foundation
import MnemonicSwift
import Network
import Observation
import Security
import SwiftUI

// MARK: - SDK Error Extension

extension SdkError {
    var userFriendlyMessage: String {
        switch self {
        case let .SparkError(message):
            return parseSparkError(message)

        case let .InvalidUuid(message):
            return "Invalid identifier: \(message)"

        case let .InvalidInput(message):
            return parseInvalidInputError(message)

        case let .NetworkError(message):
            return parseNetworkError(message)

        case .StorageError:
            return "Storage error: Unable to save wallet data. Please check available storage space."

        case let .ChainServiceError(message):
            return "Blockchain service error: \(message)"

        case let .MaxDepositClaimFeeExceeded(_, _, _, requiredFeeSats, _):
            return "The deposit claim fee (\(requiredFeeSats) sats) is too high. Please try again later when network fees are lower."

        case .MissingUtxo:
            return "Unable to find transaction output. Transaction may not be confirmed yet."

        case let .LnurlError(message):
            return parseLnurlError(message)

        case let .Generic(message):
            return parseGenericError(message)
        }
    }

    private func parseSparkError(_ message: String) -> String {
        let lowercased = message.lowercased()

        if lowercased.contains("mnemonic") || lowercased.contains("seed") {
            return "Invalid recovery phrase. Please check your words and try again."
        }

        if lowercased.contains("insufficient") && lowercased.contains("balance") {
            return "Insufficient balance to complete this transaction."
        }

        if lowercased.contains("timeout") {
            return "Connection timed out. Please check your internet connection and try again."
        }

        return "Wallet error: \(message)"
    }

    private func parseInvalidInputError(_ message: String) -> String {
        let lowercased = message.lowercased()

        if lowercased.contains("invoice") {
            return "Invalid Lightning invoice. Please check the invoice and try again."
        }

        if lowercased.contains("address") {
            return "Invalid Lightning address. Please check the address format."
        }

        if lowercased.contains("amount") {
            return "Invalid amount. Please enter a valid amount in satoshis."
        }

        if lowercased.contains("mnemonic") {
            return "Invalid recovery phrase. Please check that all words are correct and in the right order."
        }

        return "Invalid input: \(message)"
    }

    private func parseNetworkError(_ message: String) -> String {
        let lowercased = message.lowercased()

        if lowercased.contains("no internet") || lowercased.contains("not connected") {
            return "No internet connection. Please check your network settings and try again."
        }

        if lowercased.contains("timeout") {
            return "Connection timed out. Please check your internet connection and try again."
        }

        if lowercased.contains("dns") {
            return "Unable to reach the Lightning service. Please check your internet connection."
        }

        if lowercased.contains("refused") {
            return "Connection refused. The Lightning service may be temporarily unavailable."
        }

        return "Network error: Unable to connect to Lightning service. Please try again."
    }

    private func parseLnurlError(_ message: String) -> String {
        let lowercased = message.lowercased()

        if lowercased.contains("invalid") {
            return "Invalid Lightning URL. Please check the URL and try again."
        }

        if lowercased.contains("expired") {
            return "This Lightning URL has expired. Please request a new one."
        }

        if lowercased.contains("amount") {
            return "The amount is outside the allowed range for this Lightning URL."
        }

        return "Lightning URL error: \(message)"
    }

    private func parseGenericError(_ message: String) -> String {
        let lowercased = message.lowercased()

        if lowercased.contains("payment") && lowercased.contains("failed") {
            return "Payment failed. Please check your balance and try again."
        }

        if lowercased.contains("insufficient") && lowercased.contains("funds") {
            return "Insufficient funds. Please add more sats to your wallet."
        }

        if lowercased.contains("route") || lowercased.contains("routing") {
            return "Unable to find payment route. The recipient may be offline or unreachable."
        }

        if lowercased.contains("expired") {
            return "This invoice has expired. Please request a new one."
        }

        if lowercased.contains("already paid") {
            return "This invoice has already been paid."
        }

        return message.isEmpty ? "An unexpected error occurred. Please try again." : message
    }
}

// MARK: - Wallet Manager

@Observable
@MainActor
public final class SparkWalletManager: Sendable {
    public private(set) var connectionStatus: SparkConnectionStatus = .disconnected
    public private(set) var balance: UInt64 = 0
    public private(set) var lightningAddress: String?
    public private(set) var isLoading = false
    public private(set) var payments: [Payment] = []
    public var error: String?
    public private(set) var networkStatus: NetworkStatus = .unknown

    public private(set) var fiatRates: [Rate] = []
    public var preferredCurrency: String = UserDefaults.standard.string(forKey: "preferred_fiat_currency") ?? "USD" {
        didSet {
            UserDefaults.standard.set(preferredCurrency, forKey: "preferred_fiat_currency")
        }
    }

    private var sdk: BreezSdk?
    @ObservationIgnored private var eventListenerId: String?
    private let pathMonitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "com.agora.spark.network")

    private var activeMonitors: [String: (UInt64, AsyncThrowingStream<DepositState, Error>.Continuation)] = [:]

    private let keychainService = "com.agora.spark"
    private let mnemonicAccount = "spark_mnemonic"

    public init() {
        setupNetworkMonitoring()
    }

    deinit {
        pathMonitor.cancel()
        Task { [weak self] in
            await self?.removeEventListener()
        }
    }

    // MARK: - Network Monitoring

    private func setupNetworkMonitoring() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor [weak self] in
                guard let self = self else { return }

                if path.status == .satisfied {
                    self.networkStatus = .connected
                } else {
                    self.networkStatus = .offline
                }
            }
        }
        pathMonitor.start(queue: monitorQueue)
    }

    // MARK: - Public Methods

    public func restoreWalletIfExists() async {
        guard let mnemonic = loadMnemonicFromKeychain() else { return }

        do {
            try await connect(mnemonic: mnemonic)
        } catch {
            deleteMnemonicFromKeychain()
            self.error = handleError(error)
        }
    }

    public func createWallet() async throws -> String {
        guard sdk == nil else {
            throw SparkWalletError.alreadyConnected
        }

        isLoading = true
        connectionStatus = .connecting
        defer { isLoading = false }

        let mnemonic = generateMnemonic()

        try await connect(mnemonic: mnemonic)

        try saveMnemonicToKeychain(mnemonic)

        return mnemonic
    }

    public func importWallet(mnemonic: String) async throws {
        guard sdk == nil else {
            throw SparkWalletError.alreadyConnected
        }

        isLoading = true
        connectionStatus = .connecting
        defer { isLoading = false }

        try await connect(mnemonic: mnemonic)

        try saveMnemonicToKeychain(mnemonic)
    }

    private func connect(mnemonic: String) async throws {
        guard sdk == nil else {
            throw SparkWalletError.alreadyConnected
        }

        connectionStatus = .connecting

        let seed = Seed.mnemonic(mnemonic: mnemonic, passphrase: nil)
        var config = defaultConfig(network: .mainnet)
        config.apiKey = AgoraConstants.breezApiKey

        let storageDir = getStorageDirectory()

        let connectedSdk = try await BreezSdkSpark.connect(
            request: ConnectRequest(
                config: config,
                seed: seed,
                storageDir: storageDir
            )
        )

        sdk = connectedSdk
        await setupSdk(connectedSdk)
    }

    public func disconnect(clearMnemonic: Bool = false) async {
        isLoading = true
        defer { isLoading = false }

        await removeEventListener()

        for (_, (_, continuation)) in activeMonitors {
            continuation.finish()
        }
        activeMonitors.removeAll()

        if let sdk = sdk {
            try? await sdk.disconnect()
        }

        sdk = nil
        connectionStatus = .disconnected
        balance = 0
        lightningAddress = nil
        payments = []

        if clearMnemonic {
            deleteMnemonicFromKeychain()
        }
    }

    public func sync() async {
        guard let sdk = sdk else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            _ = try await sdk.syncWallet(request: SyncWalletRequest())
            await refreshInfo()
        } catch {
            self.error = handleError(error)
        }
    }

    public func refreshInfo() async {
        guard let sdk = sdk else { return }

        do {
            let info = try await sdk.getInfo(request: GetInfoRequest(ensureSynced: false))
            balance = info.balanceSats

            if let addressInfo = try? await sdk.getLightningAddress() {
                lightningAddress = addressInfo.lightningAddress
            }

            let response = try await sdk.listPayments(request: ListPaymentsRequest())
            payments = response.payments

            await fetchFiatRates()
        } catch {
            self.error = handleError(error)
        }
    }

    public func fetchFiatRates() async {
        guard let sdk = sdk else { return }

        do {
            let response = try await sdk.listFiatRates()
            fiatRates = response.rates
        } catch {
            AgoraLogger.shared.warning("fiat_rates_fetch_failed", category: .wallet, context: [
                "error": String(describing: error)
            ])
        }
    }

    public func satsToFiat(_ sats: UInt64) -> Double? {
        guard let rate = fiatRates.first(where: { $0.coin == preferredCurrency }) else {
            return nil
        }
        return SatsConverter.satsToFiat(Int64(sats), btcRate: rate.value)
    }

    public func formatFiat(_ sats: UInt64) -> String? {
        guard let fiatValue = satsToFiat(sats) else {
            return nil
        }
        return SatsConverter.formatFiat(fiatValue, currencyCode: preferredCurrency)
    }

    public func parseInput(_ input: String) async throws -> InputType {
        guard let sdk = sdk else {
            throw SparkWalletError.notConnected
        }
        return try await sdk.parse(input: input)
    }

    public func preparePayment(input: String, amount: UInt64?) async throws -> PrepareSendPaymentResponse {
        guard let sdk = sdk else {
            throw SparkWalletError.notConnected
        }

        let amountU128: U128? = amount.map { U128(UInt64($0)) }
        return try await sdk.prepareSendPayment(
            request: PrepareSendPaymentRequest(
                paymentRequest: input,
                amount: amountU128
            )
        )
    }

    public func sendPreparedPayment(_ prepared: PrepareSendPaymentResponse) async throws {
        guard let sdk = sdk else {
            throw SparkWalletError.notConnected
        }

        isLoading = true
        defer { isLoading = false }

        _ = try await sdk.sendPayment(
            request: SendPaymentRequest(
                prepareResponse: prepared,
                options: nil,
                idempotencyKey: nil
            )
        )
        await refreshInfo()
    }

    public func registerLightningAddress(_ username: String) async throws {
        guard let sdk = sdk else {
            throw SparkWalletError.notConnected
        }

        let info = try await sdk.registerLightningAddress(
            request: RegisterLightningAddressRequest(username: username)
        )
        lightningAddress = info.lightningAddress
    }

    public func createInvoice(amountSats: UInt64, description: String?) async throws -> String {
        guard let sdk = sdk else {
            throw SparkWalletError.notConnected
        }

        AgoraLogger.shared.info("invoice_create_attempt", category: .wallet, context: [
            "amount_sats": String(amountSats),
            "has_description": String(description != nil)
        ])

        let response = try await sdk.receivePayment(
            request: ReceivePaymentRequest(
                paymentMethod: .bolt11Invoice(
                    description: description ?? "",
                    amountSats: amountSats
                )
            )
        )

        AgoraLogger.shared.info("invoice_created", category: .wallet, context: [
            "amount_sats": String(amountSats),
            "invoice_length": String(response.paymentRequest.count)
        ])

        return response.paymentRequest
    }

    public func createOpenInvoice(description: String?) async throws -> String {
        guard let sdk = sdk else {
            throw SparkWalletError.notConnected
        }

        AgoraLogger.shared.info("open_invoice_create_attempt", category: .wallet, context: [
            "has_description": String(description != nil)
        ])

        let response = try await sdk.receivePayment(
            request: ReceivePaymentRequest(
                paymentMethod: .bolt11Invoice(
                    description: description ?? "",
                    amountSats: nil
                )
            )
        )

        AgoraLogger.shared.info("open_invoice_created", category: .wallet, context: [
            "invoice_length": String(response.paymentRequest.count)
        ])

        return response.paymentRequest
    }

    public func monitorInvoice(
        expectedAmount: UInt64,
        timeout: TimeInterval = 600
    ) -> AsyncThrowingStream<DepositState, Error> {
        return AsyncThrowingStream { continuation in
            let monitorId = UUID().uuidString
            activeMonitors[monitorId] = (expectedAmount, continuation)

            let timeoutTask = Task {
                try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                if activeMonitors[monitorId] != nil {
                    continuation.yield(.expired)
                    continuation.finish()
                    activeMonitors.removeValue(forKey: monitorId)
                }
            }

            continuation.onTermination = { @Sendable [weak self] _ in
                Task { @MainActor in
                    timeoutTask.cancel()
                    self?.activeMonitors.removeValue(forKey: monitorId)
                }
            }
        }
    }

    public func pay(invoice: String) async throws {
        guard let sdk = sdk else {
            throw SparkWalletError.notConnected
        }

        isLoading = true
        defer { isLoading = false }

        let prepared = try await sdk.prepareSendPayment(
            request: PrepareSendPaymentRequest(paymentRequest: invoice)
        )
        _ = try await sdk.sendPayment(
            request: SendPaymentRequest(
                prepareResponse: prepared,
                options: nil,
                idempotencyKey: nil
            )
        )
        await refreshInfo()
    }

    public var hasSavedWallet: Bool {
        loadMnemonicFromKeychain() != nil
    }

    public func retrieveMnemonic() -> String? {
        loadMnemonicFromKeychain()
    }

    // MARK: - Private Helpers

    private func handleError(_ error: Error) -> String {
        if let sdkError = error as? SdkError {
            return sdkError.userFriendlyMessage
        }
        if let walletError = error as? SparkWalletError {
            return walletError.errorDescription ?? "An unexpected error occurred."
        }
        return error.localizedDescription
    }

    private func setupSdk(_ sdk: BreezSdk) async {
        connectionStatus = .connected

        let listener = SparkEventListener { [weak self] event in
            Task { @MainActor in
                await self?.handleEvent(event)
            }
        }
        eventListenerId = await sdk.addEventListener(listener: listener)

        await refreshInfo()
    }

    private func removeEventListener() async {
        guard let sdk = sdk, let listenerId = eventListenerId else { return }
        _ = await sdk.removeEventListener(id: listenerId)
        eventListenerId = nil
    }

    private func handleEvent(_ event: SdkEvent) async {
        switch event {
        case .synced:
            await refreshInfo()
        case let .paymentSucceeded(payment):
            await refreshInfo()

            if payment.paymentType == .receive {
                guard let paymentAmount = UInt64(payment.amount.description) else { break }
                for (monitorId, (expectedAmount, continuation)) in activeMonitors {
                    if paymentAmount == expectedAmount {
                        continuation.yield(.completed(amount: Int64(paymentAmount)))
                        continuation.finish()
                        activeMonitors.removeValue(forKey: monitorId)
                    }
                }
            }

            AgoraLogger.shared.info("payment_succeeded", category: .wallet, context: [
                "amount_sats": payment.amount.description,
                "type": payment.paymentType == .receive ? "receive" : "send"
            ])
        case let .paymentFailed(payment):
            error = "Payment failed. Please check your balance and try again."
            AgoraLogger.shared.warning("payment_failed", category: .wallet, context: [
                "payment_id": String(payment.id.prefix(16))
            ])
        case let .paymentPending(payment):
            AgoraLogger.shared.debug("payment_pending", category: .wallet, context: [
                "amount_sats": payment.amount.description
            ])
        case let .unclaimedDeposits(deposits):
            AgoraLogger.shared.info("unclaimed_deposits", category: .wallet, context: [
                "count": String(deposits.count)
            ])
        case let .claimedDeposits(deposits):
            AgoraLogger.shared.info("claimed_deposits", category: .wallet, context: [
                "count": String(deposits.count)
            ])
            await refreshInfo()
        }
    }

    private func getStorageDirectory() -> String {
        let fileManager = FileManager.default
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let sparkDir = appSupport.appendingPathComponent("spark_wallet", isDirectory: true)

        if !fileManager.fileExists(atPath: sparkDir.path) {
            try? fileManager.createDirectory(at: sparkDir, withIntermediateDirectories: true)
        }

        return sparkDir.path
    }

    private func generateMnemonic() -> String {
        do {
            return try Mnemonic.generateMnemonic(strength: 128)
        } catch {
            fatalError("Failed to generate mnemonic: \(error)")
        }
    }

    // MARK: - Keychain

    private func saveMnemonicToKeychain(_ mnemonic: String) throws {
        guard let data = mnemonic.data(using: .utf8) else {
            throw SparkWalletError.invalidMnemonic
        }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: mnemonicAccount,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]

        SecItemDelete(query as CFDictionary)

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw SparkWalletError.connectionFailed("Failed to save to keychain: \(status)")
        }
    }

    private func loadMnemonicFromKeychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: mnemonicAccount,
            kSecReturnData as String: true,
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess,
              let data = result as? Data,
              let mnemonic = String(data: data, encoding: .utf8)
        else {
            return nil
        }

        return mnemonic
    }

    private func deleteMnemonicFromKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: mnemonicAccount,
        ]

        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - Event Listener

private class SparkEventListener: EventListener {
    private let handler: (SdkEvent) -> Void

    init(handler: @escaping (SdkEvent) -> Void) {
        self.handler = handler
    }

    func onEvent(event: SdkEvent) async {
        handler(event)
    }
}

// MARK: - Connection Status

public enum SparkConnectionStatus: Equatable {
    case disconnected
    case connecting
    case connected
    case error(String)

    public var icon: String {
        switch self {
        case .disconnected: return "bolt.slash.fill"
        case .connecting: return "bolt.horizontal.fill"
        case .connected: return "bolt.fill"
        case .error: return "exclamationmark.triangle.fill"
        }
    }

    public var color: Color {
        switch self {
        case .disconnected: return .secondary
        case .connecting: return .orange
        case .connected: return .yellow
        case .error: return .red
        }
    }

    public var description: String {
        switch self {
        case .disconnected: return "Not Connected"
        case .connecting: return "Connecting..."
        case .connected: return "Connected"
        case let .error(msg): return "Error: \(msg)"
        }
    }
}

// MARK: - Errors

public enum SparkWalletError: LocalizedError {
    case alreadyConnected
    case notConnected
    case invalidMnemonic
    case connectionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .alreadyConnected:
            return "Wallet is already connected"
        case .notConnected:
            return "Wallet is not connected"
        case .invalidMnemonic:
            return "Invalid mnemonic phrase"
        case let .connectionFailed(reason):
            return "Connection failed: \(reason)"
        }
    }
}

// MARK: - Network Status

public enum NetworkStatus: Equatable {
    case unknown
    case connected
    case offline

    public var isOffline: Bool {
        self == .offline
    }
}

// MARK: - Deposit State

public enum DepositState: Equatable {
    case monitoring(invoice: String)
    case detected(amount: Int64)
    case completed(amount: Int64)
    case expired
}
