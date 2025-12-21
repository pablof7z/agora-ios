import SwiftUI
import NDKSwiftCore

public struct ContentView: View {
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

            NotificationsView()
                .tabItem {
                    Label("Notifications", systemImage: "bell")
                }
                .tag(1)

            WalletTabView()
                .tabItem {
                    Label("Wallet", systemImage: "creditcard")
                }
                .tag(2)

            NavigationStack {
                ProfileView()
            }
            .tabItem {
                Label("Profile", systemImage: "person")
            }
            .tag(3)
        }
    }
}
