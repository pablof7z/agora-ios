import Foundation
import NDKSwiftCore
import NDKSwiftCashu
import CashuSwift

@MainActor
@Observable
public final class CashuWalletManager {
    private let ndk: NDK
    private var mints: [String: CashuSwift.Mint] = [:]
    private var proofsByMint: [String: [CashuSwift.Proof]] = [:]
    private var walletEventId: String?
    private var tokenEventIds: Set<String> = []

    public private(set) var walletBalance: Int64 = 0
    public private(set) var balancesByMint: [String: Int64] = [:]
    public private(set) var configuredMints: [String] = []
    public private(set) var connectionStatus: ConnectionStatus = .disconnected

    public enum ConnectionStatus: Equatable, Sendable {
        case disconnected
        case loading
        case ready
        case error(String)
    }

    public var balance: Int64 {
        get async { walletBalance }
    }

    public var isConnected: Bool {
        connectionStatus == .ready
    }

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    public func connect() async throws {
        guard let signer = ndk.signer else {
            throw WalletError.notConnected
        }

        connectionStatus = .loading

        do {
            try await loadWalletState()
            connectionStatus = .ready
        } catch {
            connectionStatus = .error(error.localizedDescription)
            throw WalletError.connectionFailed(error.localizedDescription)
        }
    }

    public func disconnect() async {
        connectionStatus = .disconnected
        walletBalance = 0
        balancesByMint = [:]
        mints.removeAll()
        proofsByMint.removeAll()
        tokenEventIds.removeAll()
        walletEventId = nil
    }

    public func addMint(url: String) async throws {
        guard isConnected else {
            throw WalletError.notConnected
        }

        guard let signer = ndk.signer else {
            throw WalletError.notConnected
        }

        guard let mintURL = URL(string: url) else {
            throw WalletError.connectionFailed("Invalid mint URL")
        }

        let mint = try await CashuSwift.loadMint(url: mintURL)
        mints[url] = mint

        if !configuredMints.contains(url) {
            configuredMints.append(url)
        }

        try await saveWalletConfiguration()
    }

    public func removeMint(url: String) async throws {
        guard isConnected else {
            throw WalletError.notConnected
        }

        mints.removeValue(forKey: url)
        proofsByMint.removeValue(forKey: url)
        configuredMints.removeAll { $0 == url }

        try await saveWalletConfiguration()
        await recalculateBalances()
    }

    public func createInvoice(amountSats: Int64, description: String?) async throws -> String {
        guard isConnected, !configuredMints.isEmpty else {
            throw WalletError.notConnected
        }

        guard let signer = ndk.signer else {
            throw WalletError.notConnected
        }

        guard let firstMintURL = configuredMints.first,
              let mint = mints[firstMintURL] else {
            throw WalletError.connectionFailed("No mints configured")
        }

        let quoteRequest = CashuSwift.Bolt11.RequestMintQuote(
            unit: "sat",
            amount: Int(amountSats)
        )

        let quote = try await CashuSwift.getQuote(mint: mint, quoteRequest: quoteRequest)

        guard let mintQuote = quote as? CashuSwift.Bolt11.MintQuote else {
            throw WalletError.connectionFailed("Invalid quote response")
        }

        try await NDKCashuQuoteEvent.createAndPublish(
            ndk: ndk,
            quote: mintQuote,
            signer: signer
        )

        return mintQuote.request
    }

    public func payInvoice(_ invoice: String) async throws {
        guard isConnected else {
            throw WalletError.notConnected
        }

        guard let signer = ndk.signer else {
            throw WalletError.notConnected
        }

        let invoiceAmount = try CashuSwift.Bolt11.satAmountFromInvoice(pr: invoice)

        guard walletBalance >= invoiceAmount else {
            throw WalletError.insufficientBalance
        }

        guard let (mintURL, mint) = findMintWithSufficientBalance(amount: Int64(invoiceAmount)) else {
            throw WalletError.insufficientBalance
        }

        let quoteRequest = CashuSwift.Bolt11.RequestMeltQuote(
            unit: "sat",
            request: invoice,
            options: nil
        )

        let quote = try await CashuSwift.getQuote(mint: mint, quoteRequest: quoteRequest)

        guard let meltQuote = quote as? CashuSwift.Bolt11.MeltQuote else {
            throw WalletError.paymentFailed("Invalid melt quote")
        }

        let proofsToMelt = try selectProofs(
            fromMint: mintURL,
            amount: Int64(meltQuote.amount + meltQuote.feeReserve)
        )

        let feeOutputs = try generateBlankOutputs(
            mint: mint,
            amount: meltQuote.feeReserve
        )

        let meltResult = try await CashuSwift.melt(
            quote: meltQuote,
            mint: mint,
            proofs: proofsToMelt,
            blankOutputs: feeOutputs
        )

        try await removeProofs(proofsToMelt, fromMint: mintURL)

        if let change = meltResult.change, !change.isEmpty {
            try await addProofs(change, toMint: mintURL)
        }

        try await recordSpendingHistory(
            direction: .outgoing,
            amount: Int64(meltQuote.amount),
            memo: "Lightning payment",
            destroyedEventIds: nil,
            signer: signer
        )

        await recalculateBalances()
    }

    public func createToken(amount: Int64) async throws -> String {
        guard isConnected else {
            throw WalletError.notConnected
        }

        guard let signer = ndk.signer else {
            throw WalletError.notConnected
        }

        guard walletBalance >= amount else {
            throw WalletError.insufficientBalance
        }

        guard let (mintURL, mint) = findMintWithSufficientBalance(amount: amount) else {
            throw WalletError.insufficientBalance
        }

        let proofsToSend = try selectProofs(fromMint: mintURL, amount: amount)

        let sendResult = try await CashuSwift.send(
            inputs: proofsToSend,
            mint: mint,
            amount: Int(amount),
            seed: nil,
            memo: nil,
            lockToPublicKey: nil
        )

        try await removeProofs(proofsToSend, fromMint: mintURL)

        if !sendResult.change.isEmpty {
            try await addProofs(sendResult.change, toMint: mintURL)
        }

        let tokenEvent = try await NDKCashuTokenEvent.createAndPublish(
            ndk: ndk,
            token: sendResult.token,
            signer: signer,
            deletedEventIds: nil
        )

        try await recordSpendingHistory(
            direction: .outgoing,
            amount: amount,
            memo: "Token sent",
            destroyedEventIds: nil,
            signer: signer
        )

        await recalculateBalances()

        return try sendResult.token.serialize(to: .V4)
    }

    public func receiveToken(_ tokenString: String) async throws {
        guard isConnected else {
            throw WalletError.notConnected
        }

        guard let signer = ndk.signer else {
            throw WalletError.notConnected
        }

        let token = try tokenString.deserializeToken()

        guard let (mintURL, proofs) = token.proofsByMint.first else {
            throw WalletError.paymentFailed("Token contains no proofs")
        }

        var mint = mints[mintURL]
        if mint == nil {
            guard let url = URL(string: mintURL) else {
                throw WalletError.connectionFailed("Invalid mint URL in token")
            }
            mint = try await CashuSwift.loadMint(url: url)
            mints[mintURL] = mint
            if !configuredMints.contains(mintURL) {
                configuredMints.append(mintURL)
            }
        }

        guard let validMint = mint else {
            throw WalletError.connectionFailed("Could not load mint")
        }

        let receiveResult = try await CashuSwift.receive(
            token: token,
            of: validMint,
            seed: nil,
            privateKey: nil
        )

        try await addProofs(receiveResult.proofs, toMint: mintURL)

        let tokenEvent = try await NDKCashuTokenEvent.createAndPublish(
            ndk: ndk,
            token: CashuSwift.Token(
                proofs: [mintURL: receiveResult.proofs],
                unit: token.unit
            ),
            signer: signer,
            deletedEventIds: nil
        )

        tokenEventIds.insert(tokenEvent.event.id)

        let amount = Int64(receiveResult.proofs.reduce(0) { $0 + $1.amount })

        try await recordSpendingHistory(
            direction: .incoming,
            amount: amount,
            memo: "Token received",
            createdEventIds: [tokenEvent.event.id],
            signer: signer
        )

        await recalculateBalances()
    }

    public func refreshBalance() async throws {
        guard isConnected else {
            throw WalletError.notConnected
        }

        for (mintURL, mint) in mints {
            var updatedMint = mint
            try await CashuSwift.update(&updatedMint)
            mints[mintURL] = updatedMint as? CashuSwift.Mint
        }

        await recalculateBalances()
    }

    private func loadWalletState() async throws {
        guard let signer = ndk.signer else {
            throw WalletError.notConnected
        }

        let userPubkey = try await signer.pubkey

        let filter = NDKFilter(
            kinds: [17375],
            authors: [userPubkey],
            limit: 1
        )

        let subscription = ndk.subscribe(with: filter, options: nil)

        var walletEvent: NDKCashuWalletEvent?

        for try await event in subscription {
            walletEvent = NDKCashuWalletEvent(event: event)
            walletEventId = event.id
            break
        }

        if let walletEvent = walletEvent {
            let mintURLs = try await walletEvent.mints(signer: signer)

            for mintURL in mintURLs {
                if let url = URL(string: mintURL) {
                    let mint = try await CashuSwift.loadMint(url: url)
                    mints[mintURL] = mint
                    configuredMints.append(mintURL)
                }
            }
        }

        try await loadProofs(signer: signer, userPubkey: userPubkey)
        await recalculateBalances()
    }

    private func loadProofs(signer: NDKSigner, userPubkey: String) async throws {
        let filter = NDKFilter(
            kinds: [7375],
            authors: [userPubkey]
        )

        let subscription = ndk.subscribe(with: filter, options: nil)

        for try await event in subscription {
            tokenEventIds.insert(event.id)

            guard let content = try? await signer.decrypt(
                senderPubkey: event.pubkey,
                value: event.content,
                scheme: .nip44
            ) else {
                continue
            }

            guard let contentData = content.data(using: .utf8),
                  let tokenData = try? JSONDecoder().decode(NIP60TokenEvent.self, from: contentData) else {
                continue
            }

            let mintURL = tokenData.mint
            var existingProofs = proofsByMint[mintURL] ?? []
            existingProofs.append(contentsOf: tokenData.proofs)
            proofsByMint[mintURL] = existingProofs
        }
    }

    private func saveWalletConfiguration() async throws {
        guard let signer = ndk.signer else {
            throw WalletError.notConnected
        }

        let walletEvent = try await NDKCashuWalletEvent.createAndPublish(
            ndk: ndk,
            mints: configuredMints,
            relays: nil,
            p2pkPrivateKey: nil,
            signer: signer
        )

        walletEventId = walletEvent.event.id
    }

    private func addProofs(_ proofs: [CashuSwift.Proof], toMint mintURL: String) async throws {
        var existing = proofsByMint[mintURL] ?? []
        existing.append(contentsOf: proofs)
        proofsByMint[mintURL] = existing

        guard let signer = ndk.signer else {
            throw WalletError.notConnected
        }

        let token = CashuSwift.Token(
            proofs: [mintURL: proofs],
            unit: "sat"
        )

        let tokenEvent = try await NDKCashuTokenEvent.createAndPublish(
            ndk: ndk,
            token: token,
            signer: signer,
            deletedEventIds: nil
        )

        tokenEventIds.insert(tokenEvent.event.id)
    }

    private func removeProofs(_ proofs: [CashuSwift.Proof], fromMint mintURL: String) async throws {
        guard var existing = proofsByMint[mintURL] else {
            return
        }

        let proofsToRemove = Set(proofs.map { $0.secret })
        existing.removeAll { proofsToRemove.contains($0.secret) }

        if existing.isEmpty {
            proofsByMint.removeValue(forKey: mintURL)
        } else {
            proofsByMint[mintURL] = existing
        }
    }

    private func selectProofs(fromMint mintURL: String, amount: Int64) throws -> [CashuSwift.Proof] {
        guard let availableProofs = proofsByMint[mintURL] else {
            throw WalletError.insufficientBalance
        }

        var selected: [CashuSwift.Proof] = []
        var total: Int64 = 0

        for proof in availableProofs.sorted(by: { $0.amount < $1.amount }) {
            selected.append(proof)
            total += Int64(proof.amount)

            if total >= amount {
                break
            }
        }

        guard total >= amount else {
            throw WalletError.insufficientBalance
        }

        return selected
    }

    private func findMintWithSufficientBalance(amount: Int64) -> (String, CashuSwift.Mint)? {
        for (mintURL, balance) in balancesByMint {
            if balance >= amount, let mint = mints[mintURL] {
                return (mintURL, mint)
            }
        }
        return nil
    }

    private func recalculateBalances() async {
        var newBalancesByMint: [String: Int64] = [:]
        var newTotalBalance: Int64 = 0

        for (mintURL, proofs) in proofsByMint {
            let mintBalance = proofs.reduce(Int64(0)) { $0 + Int64($1.amount) }
            newBalancesByMint[mintURL] = mintBalance
            newTotalBalance += mintBalance
        }

        balancesByMint = newBalancesByMint
        walletBalance = newTotalBalance
    }

    private func generateBlankOutputs(
        mint: CashuSwift.Mint,
        amount: Int
    ) throws -> (outputs: [CashuSwift.Output], blindingFactors: [String], secrets: [String])? {
        guard amount > 0 else {
            return nil
        }

        guard let activeKeyset = mint.keysets.first(where: { $0.active && $0.unit == "sat" }) else {
            throw WalletError.connectionFailed("No active keyset for sat")
        }

        let distribution = CashuSwift.splitIntoBase2Numbers(amount)

        let outputs = try CashuSwift.Crypto.generateOutputs(
            amounts: distribution,
            keysetID: activeKeyset.keysetID
        )

        return outputs
    }

    private func recordSpendingHistory(
        direction: SpendingDirection,
        amount: Int64,
        memo: String?,
        destroyedEventIds: [String]? = nil,
        createdEventIds: [String]? = nil,
        signer: NDKSigner
    ) async throws {
        try await NDKCashuSpendingHistory.createAndPublish(
            ndk: ndk,
            direction: direction,
            amount: amount,
            memo: memo,
            destroyedEventIds: destroyedEventIds,
            createdEventIds: createdEventIds,
            redeemedEventId: nil,
            token: nil,
            signer: signer
        )
    }
}

public enum SpendingDirection: String, Codable, Sendable {
    case incoming = "in"
    case outgoing = "out"
}

public struct NIP60TokenEvent: Codable {
    public let mint: String
    public let proofs: [CashuSwift.Proof]
    public let del: [String]?

    public init(mint: String, proofs: [CashuSwift.Proof], del: [String]? = nil) {
        self.mint = mint
        self.proofs = proofs
        self.del = del
    }
}

public struct CashuMintQuote: Codable {
    let quote: String
    let request: String
    let paid: Bool?
    let state: String?
    let expiry: Int?
}
