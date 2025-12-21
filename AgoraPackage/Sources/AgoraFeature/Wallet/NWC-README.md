# NWC Wallet Manager

A complete implementation of the Nostr Wallet Connect (NIP-47) protocol for Agora-iOS.

## Overview

The `NWCWalletManager` provides a fully-featured Lightning wallet interface using the NWC protocol. It handles all communication with NWC-compatible wallets like Alby, Mutiny, Zeus, and others through Nostr relays.

## Features

- ✅ Full NIP-47 protocol implementation
- ✅ All NWC methods supported:
  - `get_info` - Get wallet information and capabilities
  - `get_balance` - Retrieve current balance
  - `make_invoice` - Create Lightning invoices
  - `pay_invoice` - Pay Lightning invoices
  - `lookup_invoice` - Check invoice status
  - `list_transactions` - Query transaction history
- ✅ Automatic URI parsing and validation
- ✅ Secure keychain storage for credentials
- ✅ NIP-04 encrypted communication
- ✅ Observable state for SwiftUI integration
- ✅ Automatic balance refresh after payments
- ✅ MainActor isolation for thread safety

## Architecture

The implementation uses NDKSwift's `NDKNWCWallet` under the hood, providing:

1. **URI Parsing**: Validates and parses `nostr+walletconnect://` URIs
2. **Relay Management**: Connects to wallet-specific Nostr relays
3. **Encryption**: Uses NIP-04 for message encryption with shared secrets
4. **Request/Response**: Handles async request/response cycles with timeout
5. **Error Handling**: Comprehensive error handling with typed errors

## Usage

### Basic Connection

```swift
import NDKSwiftCore
import AgoraFeature

let ndk = NDK()
let manager = NWCWalletManager(ndk: ndk)

// Connect with a NWC URI
let uri = "nostr+walletconnect://pubkey?relay=wss://relay.getalby.com/v1&secret=secret"
try await manager.connect(uri: uri)

// The URI is saved to keychain automatically
// Next time, reconnect without providing the URI:
try await manager.connect()
```

### Check Balance

```swift
try await manager.refreshBalance()
print("Balance: \(manager.walletBalance) sats")
```

### Create Invoice

```swift
let invoice = try await manager.createInvoice(
    amountSats: 1000,
    description: "Coffee"
)
print("Invoice: \(invoice)")
```

### Pay Invoice

```swift
let bolt11 = "lnbc10n1..."
try await manager.payInvoice(bolt11)
// Balance is automatically refreshed after payment
```

### List Transactions

```swift
// Get last 10 transactions
let transactions = try await manager.listTransactions(limit: 10)

// Filter by type
let received = try await manager.listTransactions(type: .incoming)

// Get unpaid invoices
let unpaid = try await manager.listTransactions(unpaid: true)

// Date range
let recent = try await manager.listTransactions(
    from: Date().addingTimeInterval(-86400), // Last 24 hours
    limit: 50
)
```

### Get Wallet Info

```swift
let info = try await manager.getInfo()
print("Alias: \(info.alias ?? "Unknown")")
print("Methods: \(info.methods)")
print("Network: \(info.network ?? "Unknown")")
```

## SwiftUI Integration

```swift
@MainActor
struct WalletView: View {
    @State private var manager: NWCWalletManager

    init(ndk: NDK) {
        _manager = State(initialValue: NWCWalletManager(ndk: ndk))
    }

    var body: some View {
        VStack {
            switch manager.connectionStatus {
            case .disconnected:
                Button("Connect Wallet") {
                    Task {
                        let uri = // Get URI from user
                        try? await manager.connect(uri: uri)
                    }
                }
            case .connecting:
                ProgressView("Connecting...")
            case .connected:
                walletContent
            case .error(let message):
                errorView(message)
            }
        }
        .task {
            // Auto-reconnect from stored credentials
            try? await manager.connect()
        }
    }

    @ViewBuilder
    private var walletContent: some View {
        VStack {
            Text("Balance: \(manager.walletBalance) sats")
                .font(.title)

            Button("Refresh") {
                Task {
                    try? await manager.refreshBalance()
                }
            }

            // Add invoice/payment UI here
        }
    }

    private func errorView(_ message: String) -> some View {
        VStack {
            Text("Error: \(message)")
                .foregroundColor(.red)
            Button("Retry") {
                Task {
                    try? await manager.connect()
                }
            }
        }
    }
}
```

## NWC URI Format

The NWC connection URI follows this format:

```
nostr+walletconnect://<wallet-pubkey>?relay=<relay-url>&secret=<client-secret>&lud16=<optional-address>
```

- `wallet-pubkey`: The wallet service's public key (hex)
- `relay`: The Nostr relay URL where the wallet listens (can be multiple)
- `secret`: The client's secret key for encryption (hex)
- `lud16`: Optional Lightning address

### Example URI

```
nostr+walletconnect://abcd1234...?relay=wss://relay.getalby.com/v1&secret=xyz789...
```

## Getting a NWC URI

Most Lightning wallets that support NWC will provide a connection URI:

1. **Alby**: Settings → Developer → Create Connection
2. **Mutiny**: Settings → Connections → Nostr Wallet Connect
3. **Zeus**: Settings → NWC → Create Connection
4. **LNbits**: Extensions → NWC → Create Connection

## Error Handling

```swift
do {
    try await manager.payInvoice(invoice)
} catch WalletError.notConnected {
    print("Wallet not connected")
} catch WalletError.insufficientBalance {
    print("Not enough funds")
} catch WalletError.paymentFailed(let msg) {
    print("Payment failed: \(msg)")
} catch {
    print("Unexpected error: \(error)")
}
```

## Keychain Storage

The manager automatically stores the NWC URI in the iOS keychain with:
- Service: `com.agora.nwc`
- Account: `nwc_uri`

To clear stored credentials:
```swift
manager.clearKeychain()
```

## Connection States

The manager exposes an observable `connectionStatus` property:

- `.disconnected` - No active connection
- `.connecting` - Connection in progress
- `.connected` - Successfully connected
- `.error(String)` - Connection failed with error message

## Thread Safety

All methods are `@MainActor` isolated, ensuring thread-safe access from SwiftUI views. The underlying NWC wallet actor handles cross-actor communication safely.

## Implementation Details

### Satoshi/Millisatoshi Conversion

The manager handles conversion between satoshis (user-facing) and millisatoshis (NWC protocol):

- Balance is stored and exposed in satoshis
- Invoice amounts are converted: 1 sat = 1000 msat
- Internal NWC calls use millisatoshis

### Balance Caching

The underlying `NDKNWCWallet` caches balance for 30 seconds to reduce relay traffic. Call `refreshBalance()` to force an update.

### Relay Connection

The manager automatically:
1. Parses relay URLs from the NWC URI
2. Adds relays to the NDK instance
3. Waits for relay connection (5s timeout)
4. Fetches wallet info to verify connection

## Testing

See `NWCWalletManagerTests.swift` for unit tests covering:
- URI validation
- Connection state management
- Error handling
- Keychain operations
- Balance calculations

## Dependencies

- **NDKSwiftCore**: For Nostr protocol and NWC implementation
- **Security framework**: For keychain storage

## Related Files

- `NWCWalletManager.swift` - Main implementation
- `NWCWalletManager+Examples.swift` - Usage examples
- `NWCWalletManagerTests.swift` - Unit tests
- `WalletProtocol.swift` - Protocol definition
- `WalletError.swift` - Error types

## References

- [NIP-47: Nostr Wallet Connect](https://github.com/nostr-protocol/nips/blob/master/47.md)
- [NIP-04: Encrypted Direct Messages](https://github.com/nostr-protocol/nips/blob/master/04.md)
- [NDKSwift Documentation](https://github.com/pablof7z/NDKSwift)
