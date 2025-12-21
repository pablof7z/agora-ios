import SwiftUI
@preconcurrency import NDKSwiftCore
import NDKSwiftUI

public struct EditProfileView: View {
    @Environment(\.ndk) private var ndk
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var about = ""
    @State private var picture = ""
    @State private var nip05 = ""
    @State private var lud16 = ""
    @State private var isSaving = false

    public init() {}

    public var body: some View {
        Form {
            Section("Basic Info") {
                TextField("Display Name", text: $name)
                TextField("About", text: $about, axis: .vertical)
                    .lineLimit(3...6)
            }

            Section("Profile Picture") {
                TextField("Picture URL", text: $picture)
                    .textContentType(.URL)
                    .autocapitalization(.none)
            }

            Section("Verification") {
                TextField("NIP-05 (user@domain.com)", text: $nip05)
                    .textContentType(.emailAddress)
                    .autocapitalization(.none)
            }

            Section("Lightning") {
                TextField("Lightning Address", text: $lud16)
                    .textContentType(.emailAddress)
                    .autocapitalization(.none)
            }
        }
        .navigationTitle("Edit Profile")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await saveProfile() }
                } label: {
                    if isSaving {
                        ProgressView()
                    } else {
                        Text("Save")
                    }
                }
                .disabled(isSaving)
            }
        }
        .task {
            await loadCurrentProfile()
        }
    }

    private func loadCurrentProfile() async {
        guard let ndk,
              let signer = ndk.signer,
              let pubkey = try? await signer.pubkey else { return }

        let user = NDKUser(pubkey: pubkey, ndk: ndk)

        if let profile = await user.profile {
            name = profile.metadata?.name ?? ""
            about = profile.metadata?.about ?? ""
            picture = profile.metadata?.picture ?? ""
            nip05 = profile.metadata?.nip05 ?? ""
            lud16 = profile.metadata?.lud16 ?? ""
        }
    }

    private func saveProfile() async {
        guard let ndk else { return }

        isSaving = true
        defer { isSaving = false }

        var profileContent: [String: String] = [:]
        if !name.isEmpty { profileContent["name"] = name }
        if !about.isEmpty { profileContent["about"] = about }
        if !picture.isEmpty { profileContent["picture"] = picture }
        if !nip05.isEmpty { profileContent["nip05"] = nip05 }
        if !lud16.isEmpty { profileContent["lud16"] = lud16 }

        guard let jsonData = try? JSONEncoder().encode(profileContent),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            return
        }

        do {
            AgoraLogger.shared.info("profile_save_attempt", category: .profile, context: [
                "has_name": String(!name.isEmpty),
                "has_picture": String(!picture.isEmpty),
                "has_nip05": String(!nip05.isEmpty)
            ])

            _ = try await ndk.publish { builder in
                builder
                    .kind(0)
                    .content(jsonString)
            }

            AgoraLogger.shared.info("profile_save_success", category: .profile)
            dismiss()
        } catch {
            AgoraLogger.shared.error("profile_save_failed", category: .profile, error: error)
        }
    }
}
