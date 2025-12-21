import Foundation

public protocol WalletProtocol: Sendable {
    var balance: Int64 { get async }
    var isConnected: Bool { get }

    func connect() async throws
    func disconnect() async
    func createInvoice(amountSats: Int64, description: String?) async throws -> String
    func payInvoice(_ invoice: String) async throws
}

public enum WalletError: Error, LocalizedError {
    case notConnected
    case insufficientBalance
    case invalidInvoice
    case paymentFailed(String)
    case connectionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .notConnected: return "Wallet not connected"
        case .insufficientBalance: return "Insufficient balance"
        case .invalidInvoice: return "Invalid invoice"
        case .paymentFailed(let msg): return "Payment failed: \(msg)"
        case .connectionFailed(let msg): return "Connection failed: \(msg)"
        }
    }
}
