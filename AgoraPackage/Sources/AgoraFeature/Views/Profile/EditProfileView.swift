import SwiftUI
import NDKSwiftCore

/// Sendable struct for transferring profile values across isolation boundaries
struct ProfileValues: Sendable {
    let name: String
    let about: String
    let picture: String
    let nip05: String
    let lud16: String
}

extension NDKProfileManager {
    /// Load metadata and extract Sendable values within the actor
    func loadMetadataValues(for pubkey: String) async -> ProfileValues? {
        guard let metadata = await loadMetadata(for: pubkey) else { return nil }
        return ProfileValues(
            name: metadata.name ?? "",
            about: metadata.about ?? "",
            picture: metadata.picture ?? "",
            nip05: metadata.nip05 ?? "",
            lud16: metadata.lud16 ?? ""
        )
    }
}

public struct EditProfileView: View {
    @Environment(NDK.self) private var ndk
    @Environment(NDKProfileManager.self) private var profileManager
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
        guard let signer = ndk.signer,
              let pubkey = try? await signer.pubkey else { return }

        // Use profile manager to load cached profile
        // The helper extracts values within the actor to avoid Sendable issues
        if let values = await profileManager.loadMetadataValues(for: pubkey) {
            name = values.name
            about = values.about
            picture = values.picture
            nip05 = values.nip05
            lud16 = values.lud16
        }
    }

    private func saveProfile() async {
        isSaving = true
        defer { isSaving = false }

        var profileContent: [String: String] = [:]
        if !name.isEmpty { profileContent["name"] = name }
        if !about.isEmpty { profileContent["about"] = about }
        if !picture.isEmpty { profileContent["picture"] = picture }
        if !nip05.isEmpty { profileContent["nip05"] = nip05 }
        if !lud16.isEmpty { profileContent["lud16"] = lud16 }

        guard let jsonData = try? JSONSerialization.data(withJSONObject: profileContent),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            return
        }

        do {
            let (event, _) = try await ndk.publish { builder in
                builder
                    .kind(0)
                    .content(jsonString)
            }

            // Update profile manager cache with the new metadata
            await profileManager.processMetadataEvent(event)

            dismiss()
        } catch {
            print("Failed to save profile: \(error)")
        }
    }
}
