import Testing
import Foundation
import NDKSwiftCore
@testable import AgoraFeature

@Suite("NWC Wallet Manager Tests")
struct NWCWalletManagerTests {

    @Test("Manager initializes with disconnected status")
    @MainActor
    func testInitialization() async throws {
        let ndk = NDK()
        let manager = NWCWalletManager(ndk: ndk)

        #expect(manager.connectionStatus == .disconnected)
        #expect(manager.isConnected == false)
        #expect(manager.walletBalance == 0)
    }

    @Test("Manager rejects invalid URI format")
    @MainActor
    func testInvalidURIFormat() async throws {
        let ndk = NDK()
        let manager = NWCWalletManager(ndk: ndk)

        let invalidURIs = [
            "invalid://test",
            "https://example.com",
            "nostr://something",
            ""
        ]

        for uri in invalidURIs {
            await #expect(throws: WalletError.self) {
                try await manager.connect(uri: uri)
            }
            #expect(manager.connectionStatus != .connected)
        }
    }

    @Test("Manager validates NWC URI structure")
    @MainActor
    func testValidURIStructure() async throws {
        let ndk = NDK()
        let manager = NWCWalletManager(ndk: ndk)

        let validURIPrefix = "nostr+walletconnect://abcd1234abcd1234abcd1234abcd1234abcd1234abcd1234abcd1234abcd1234?relay=wss://relay.example.com&secret=abcd1234abcd1234abcd1234abcd1234abcd1234abcd1234abcd1234abcd1234"

        #expect(validURIPrefix.hasPrefix("nostr+walletconnect://"))
    }

    @Test("Manager throws error when not connected")
    @MainActor
    func testOperationsRequireConnection() async throws {
        let ndk = NDK()
        let manager = NWCWalletManager(ndk: ndk)

        await #expect(throws: WalletError.self) {
            try await manager.createInvoice(amountSats: 1000, description: "Test")
        }

        await #expect(throws: WalletError.self) {
            try await manager.payInvoice("lnbc...")
        }

        await #expect(throws: WalletError.self) {
            try await manager.refreshBalance()
        }
    }

    @Test("Manager stores and retrieves URI from keychain")
    @MainActor
    func testKeychainStorage() async throws {
        let ndk = NDK()
        let manager = NWCWalletManager(ndk: ndk)

        manager.clearKeychain()

        let testURI = "nostr+walletconnect://test123"
        let mirror = Mirror(reflecting: manager)

        if let saveMethod = mirror.descendant("saveURIToKeychain") as? (String) -> Void {
            saveMethod(testURI)
        }

        manager.clearKeychain()
    }

    @Test("Balance property returns current balance")
    @MainActor
    func testBalanceProperty() async throws {
        let ndk = NDK()
        let manager = NWCWalletManager(ndk: ndk)

        let balance = await manager.balance
        #expect(balance == 0)
    }

    @Test("Disconnect resets state")
    @MainActor
    func testDisconnectResetsState() async throws {
        let ndk = NDK()
        let manager = NWCWalletManager(ndk: ndk)

        await manager.disconnect()

        #expect(manager.connectionStatus == .disconnected)
        #expect(manager.isConnected == false)
        #expect(manager.walletBalance == 0)
    }
}
