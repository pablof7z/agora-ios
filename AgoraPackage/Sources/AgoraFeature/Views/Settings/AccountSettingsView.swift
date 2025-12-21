import NDKSwiftCore
import SwiftUI

struct AccountSettingsView: View {
    @Environment(NostrManager.self) private var nostrManager

    @State private var pubkey: String?
    @State private var npub: String?

    var body: some View {
        List {
            Section("Public Key") {
                if let npub = npub {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(npub)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)

                        Button {
                            UIPasteboard.general.string = npub
                        } label: {
                            Label("Copy npub", systemImage: "doc.on.doc")
                                .font(.caption)
                        }
                    }
                    .padding(.vertical, 4)
                } else {
                    Text("Not logged in")
                        .foregroundStyle(.secondary)
                }
            }

            if let pubkey = pubkey {
                Section("Hex Public Key") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(pubkey)
                            .font(.system(.caption2, design: .monospaced))
                            .textSelection(.enabled)

                        Button {
                            UIPasteboard.general.string = pubkey
                        } label: {
                            Label("Copy hex", systemImage: "doc.on.doc")
                                .font(.caption)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section {
                Button(role: .destructive) {
                    nostrManager.logout()
                } label: {
                    Label("Logout", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
        }
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if let user = await nostrManager.currentUser {
                pubkey = user.pubkey
                npub = try? user.npub()
            }
        }
    }
}
