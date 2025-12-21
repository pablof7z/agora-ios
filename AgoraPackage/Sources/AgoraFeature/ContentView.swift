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
    @Environment(SettingsManager.self) private var settings
    @State private var selectedTab = 0
    @State private var relayInfo: RelayInfo?

    public var body: some View {
        TabView(selection: $selectedTab) {
            FeedView()
                .tabItem {
                    Label {
                        Text(tabLabel)
                    } icon: {
                        if relayInfo?.icon != nil {
                            // When we have a relay icon, show a circle placeholder
                            // (actual icon shown via overlay)
                            Image(systemName: "circle.fill")
                        } else {
                            Image(systemName: "antenna.radiowaves.left.and.right")
                        }
                    }
                }
                .tag(0)

            MarketplaceView()
                .tabItem {
                    Label("Market", systemImage: "tag")
                }
                .tag(1)

            NotificationsView()
                .tabItem {
                    Label("Notifications", systemImage: "bell")
                }
                .tag(2)

            WalletTabView()
                .tabItem {
                    Label("Wallet", systemImage: "creditcard")
                }
                .tag(3)

            NavigationStack {
                ProfileView()
            }
            .tabItem {
                Label("Profile", systemImage: "person")
            }
            .tag(4)
        }
        .task(id: settings.selectedRelay) {
            await loadRelayInfo()
        }
    }

    private var tabLabel: String {
        if let name = relayInfo?.name {
            return name
        }
        if let relay = settings.selectedRelay,
           let community = AgoraConstants.communityRelays.values.first(where: { $0.relay == relay }) {
            return community.name
        }
        return "Feed"
    }

    private func loadRelayInfo() async {
        guard let relay = settings.selectedRelay else {
            relayInfo = nil
            return
        }
        relayInfo = await RelayInfoService.shared.getInfo(for: relay)
    }
}
