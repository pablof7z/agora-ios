import SwiftUI
import NDKSwiftCore

public struct ContentView: View {
    @Environment(NostrManager.self) private var nostrManager
    @Environment(SettingsManager.self) private var settings

    public init() {}

    public var body: some View {
        Group {
            if !settings.hasCompletedOnboarding {
                OnboardingView()
            } else {
                MainTabView()
            }
        }
    }
}

public struct MainTabView: View {
    @State private var selectedTab = 0

    public var body: some View {
        TabView(selection: $selectedTab) {
            FeedView()
                .tabItem {
                    Label("Feed", systemImage: "house")
                }
                .tag(0)

            Text("Notifications")
                .tabItem {
                    Label("Notifications", systemImage: "bell")
                }
                .tag(1)

            Text("Wallet")
                .tabItem {
                    Label("Wallet", systemImage: "creditcard")
                }
                .tag(2)

            Text("Profile")
                .tabItem {
                    Label("Profile", systemImage: "person")
                }
                .tag(3)
        }
    }
}
