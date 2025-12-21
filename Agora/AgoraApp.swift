import SwiftUI
import AgoraFeature
import NDKSwiftCore
import NDKSwiftUI
import NDKSwiftNostrDB

@main
struct AgoraApp: App {
    @State private var ndk: NDK?
    @State private var authManager: NDKAuthManager?
    @State private var settingsManager = SettingsManager()
    @State private var isInitializing = true
    @State private var pendingNWCUri: String?

    var body: some Scene {
        WindowGroup {
            Group {
                if isInitializing {
                    VStack(spacing: 24) {
                        Image("AgoraIcon")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 120, height: 120)
                        ProgressView()
                    }
                } else if let ndk, let authManager {
                    ContentView()
                        .ndk(ndk)
                        .environment(authManager)
                        .environment(settingsManager)
                        .environment(\.pendingNWCUri, $pendingNWCUri)
                } else {
                    Text("Failed to initialize")
                }
            }
            .task {
                await initializeNostr()
            }
            .onOpenURL { url in
                handleDeepLink(url)
            }
        }
    }

    private func handleDeepLink(_ url: URL) {
        switch NWCDeepLinkHandler.parse(url: url) {
        case .nwcConnection(let uri):
            pendingNWCUri = uri
        case .unknown:
            break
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

        let authManagerInstance = NDKAuthManager(ndk: ndkInstance)
        await authManagerInstance.initialize()

        self.ndk = ndkInstance
        self.authManager = authManagerInstance
        self.isInitializing = false
    }
}
