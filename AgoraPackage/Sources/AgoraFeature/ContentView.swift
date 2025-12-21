import SwiftUI
import NDKSwiftCore

public struct ContentView: View {
    @Environment(NostrManager.self) private var nostrManager
    @State private var relayCount: Int = 0

    public init() {}

    public var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if nostrManager.isAuthenticated {
                    Text("Welcome to Agora")
                        .font(.largeTitle)
                    Text("Connected to \(relayCount) relays")
                } else {
                    Text("Agora")
                        .font(.largeTitle)
                    Text("Connected to \(relayCount) relays")
                }
            }
            .padding()
            .task {
                relayCount = await nostrManager.connectedRelayCount
            }
        }
    }
}
