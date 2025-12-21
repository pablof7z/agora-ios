import NDKSwiftCore
import NDKSwiftUI
import SwiftUI

struct AccountSettingsView: View {
    @Environment(\.ndk) private var ndk
    @Environment(\.dismiss) private var dismiss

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
                    ndk?.signer = nil
                    dismiss()
                } label: {
                    Label("Logout", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
        }
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard let ndk else { return }
            if let signer = ndk.signer {
                pubkey = try? await signer.pubkey
                if let pk = pubkey {
                    npub = try? NDKUser(pubkey: pk, ndk: ndk).npub
                }
            }
        }
    }
}
