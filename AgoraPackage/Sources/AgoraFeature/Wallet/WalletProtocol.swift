import Foundation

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
