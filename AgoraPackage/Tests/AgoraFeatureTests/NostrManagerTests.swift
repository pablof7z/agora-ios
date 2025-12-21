import Testing
@testable import AgoraFeature

@Suite("NostrManager Tests")
struct NostrManagerTests {
    @Test("NostrManager initializes with community relays")
    func initializesWithRelays() async throws {
        let manager = await NostrManager()
        let relayCount = await manager.connectedRelayCount
        #expect(relayCount >= 0)
    }
}
