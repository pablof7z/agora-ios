import Foundation
import NDKSwiftCore
import NDKSwiftSQLite

@MainActor
@Observable
public final class NostrManager: Sendable {
    nonisolated(unsafe) public let ndk: NDK
    private let authManager: NDKAuthManager

    public var connectedRelayCount: Int {
        get async {
            await ndk.pool.connectedRelayURLs.count
        }
    }

    public var currentUser: NDKUser? {
        get async {
            guard let signer = ndk.signer else { return nil }
            guard let pubkey = try? await signer.pubkey else { return nil }
            return NDKUser(pubkey: pubkey, ndk: ndk)
        }
    }

    public var isAuthenticated: Bool {
        authManager.isAuthenticated
    }

    public init() async {
        let cache = try? await NDKSQLiteCache(path: nil as String?)

        let relayUrls = Array(AgoraConstants.communityRelays.values.map { $0.relay })

        self.ndk = NDK(
            relayURLs: relayUrls,
            cache: cache
        )
        self.authManager = NDKAuthManager(ndk: ndk)

        await authManager.initialize()
    }

    public func connect() async throws {
        await ndk.connect()
    }

    public func login(nsec: String) async throws {
        let signer = try NDKPrivateKeySigner(nsec: nsec)
        _ = try await authManager.addSession(signer)
    }

    public func createAccount() async throws -> String {
        let signer = try NDKPrivateKeySigner.generate()
        _ = try await authManager.addSession(signer)
        return try signer.nsec
    }

    public func logout() {
        authManager.logout()
    }

    public func addRelay(url: String) async throws {
        await ndk.addRelay(url)
    }
}
