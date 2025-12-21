import SwiftUI
import AgoraFeature
import NDKSwiftCore
import NDKSwiftNostrDB

@main
struct AgoraApp: App {
    @State private var ndk: NDK?
    @State private var authManager: NDKAuthManager?
    @State private var profileManager: NDKProfileManager?
    @State private var settingsManager = SettingsManager()
    @State private var isInitializing = true

    var body: some Scene {
        WindowGroup {
            Group {
                if isInitializing {
                    ProgressView("Connecting...")
                } else if let ndk, let authManager, let profileManager {
                    ContentView()
                        .environment(ndk)
                        .environment(authManager)
                        .environment(profileManager)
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

        let auth = NDKAuthManager(ndk: ndkInstance)
        await auth.initialize()

        let profile = NDKProfileManager(ndk: ndkInstance)

        await ndkInstance.connect()

        self.ndk = ndkInstance
        self.authManager = auth
        self.profileManager = profile
        self.isInitializing = false
    }
}
