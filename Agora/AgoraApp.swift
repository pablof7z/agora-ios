import SwiftUI
import AgoraFeature

@main
struct AgoraApp: App {
    @State private var nostrManager: NostrManager?
    @State private var settingsManager = SettingsManager()
    @State private var isInitializing = true

    var body: some Scene {
        WindowGroup {
            Group {
                if isInitializing {
                    ProgressView("Connecting...")
                } else if let manager = nostrManager {
                    ContentView()
                        .environment(manager)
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
        let manager = await NostrManager()
        do {
            try await manager.connect()
            self.nostrManager = manager
        } catch {
            print("Failed to connect: \(error)")
        }
        isInitializing = false
    }
}
