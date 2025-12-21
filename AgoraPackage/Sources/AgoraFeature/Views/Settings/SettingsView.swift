import NDKSwiftCore
import SwiftUI

public struct SettingsView: View {
    @Environment(NDKAuthManager.self) private var authManager
    @Environment(SettingsManager.self) private var settings
    @Environment(\.dismiss) private var dismiss

    public init() {}

    public var body: some View {
        List {
            Section("Account") {
                NavigationLink(destination: AccountSettingsView()) {
                    SettingsRow(icon: "person.circle", title: "Account", color: .blue)
                }
            }

            Section("Community") {
                NavigationLink(destination: CommunitySettingsView()) {
                    SettingsRow(icon: "person.3", title: "Community", color: .purple)
                }
            }

            Section("Wallet") {
                @Bindable var settings = settings
                Picker("Wallet Type", selection: $settings.walletType) {
                    ForEach(WalletType.allCases, id: \.self) { type in
                        Text(type.displayName).tag(type)
                    }
                }

                switch settings.walletType {
                case .spark:
                    NavigationLink(destination: SparkWalletSettingsView()) {
                        HStack {
                            SettingsRow(icon: "bolt.fill", title: "Spark Wallet", color: .orange)
                            Spacer()
                        }
                    }
                case .nwc:
                    NavigationLink(destination: NWCWalletSettingsView()) {
                        HStack {
                            SettingsRow(icon: "link", title: "NWC Wallet", color: .purple)
                            Spacer()
                        }
                    }
                case .cashu:
                    NavigationLink(destination: CashuWalletSettingsView()) {
                        HStack {
                            SettingsRow(icon: "banknote", title: "Cashu Wallet", color: .green)
                            Spacer()
                        }
                    }
                }
            }

            Section("Network") {
                NavigationLink(destination: RelaySettingsView()) {
                    SettingsRow(icon: "network", title: "Relays", color: .green)
                }
            }

            Section("Developer") {
                NavigationLink(destination: DeveloperToolsView()) {
                    SettingsRow(icon: "wrench.and.screwdriver", title: "Developer Tools", color: .gray)
                }
            }

            Section {
                Button(role: .destructive) {
                    Task {
                        await authManager.logout()
                        dismiss()
                    }
                } label: {
                    HStack {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                        Text("Logout")
                    }
                }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SettingsRow: View {
    let icon: String
    let title: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(color)
                .cornerRadius(6)
            Text(title)
        }
    }
}
