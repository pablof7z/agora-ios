import SwiftUI
import AgoraFeature
import NDKSwiftCore
import NDKSwiftUI
import NDKSwiftNostrDB

@main
struct AgoraApp: App {
    @State private var ndk: NDK?
    @State private var settingsManager = SettingsManager()
    @State private var isInitializing = true

    var body: some Scene {
        WindowGroup {
            Group {
                if isInitializing {
                    ProgressView("Connecting...")
                } else if let ndk {
                    ContentView()
                        .ndk(ndk)
                        .environment(settingsManager)
                } else {
                    Text("Failed to initialize")
                }
            }
            .task {
                await initializeNostr()
            }
        }
    }

    private func initializeNostr() async {
        let cache = try? await NDKNostrDBCache()
        let relayUrls = Array(AgoraConstants.communityRelays.values.map { $0.relay })

        let ndkInstance = NDK(
            relayURLs: relayUrls,
            cache: cache
        )

        await ndkInstance.connect()

        self.ndk = ndkInstance
        self.isInitializing = false
    }
}
