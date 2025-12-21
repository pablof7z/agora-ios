import SwiftUI
import NDKSwiftCore

public struct OnboardingView: View {
    @Environment(NDK.self) private var ndk
    @Environment(NDKAuthManager.self) private var authManager
    @Environment(NDKProfileManager.self) private var profileManager
    @Environment(SettingsManager.self) private var settings

    @State private var currentStep = 0
    @State private var invite: Invite?
    @State private var profileName = ""
    @State private var profileAbout = ""

    private var totalSteps: Int {
        invite != nil ? 2 : 3  // Skip community selection if invited
    }

    public init(invite: Invite? = nil) {
        self._invite = State(initialValue: invite)
    }

    public var body: some View {
        NavigationStack {
            VStack {
                // Progress indicator
                ProgressView(value: Double(currentStep + 1), total: Double(totalSteps))
                    .padding()

                TabView(selection: $currentStep) {
                    if invite == nil {
                        CommunitySelectionView(onNext: nextStep)
                            .tag(0)
                    }

                    ProfileSetupView(
                        name: $profileName,
                        about: $profileAbout,
                        suggestedName: invite?.recipientName,
                        onNext: nextStep
                    )
                    .tag(invite != nil ? 0 : 1)

                    WelcomeView(
                        invite: invite,
                        onComplete: completeOnboarding
                    )
                    .tag(invite != nil ? 1 : 2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut, value: currentStep)
            }
            .navigationTitle("Welcome to Agora")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func nextStep() {
        withAnimation {
            currentStep += 1
        }
    }

    private func completeOnboarding() async {
        do {
            // Create account if not authenticated
            if !authManager.isAuthenticated {
                let signer = try NDKPrivateKeySigner.generate()
                _ = try await authManager.addSession(signer)
            }

            // Publish profile
            try await publishProfile()

            // Accept invite if present
            if let invite = invite {
                let inviteService = InviteService(ndk: ndk)
                try await inviteService.acceptInvite(invite)
            }

            settings.hasCompletedOnboarding = true
        } catch {
            print("Onboarding error: \(error)")
        }
    }

    private func publishProfile() async throws {
        let name = profileName
        let about = profileAbout
        let (event, _) = try await ndk.publish { builder in
            builder
                .kind(0)
                .content("""
                {"name":"\(name)","about":"\(about)"}
                """)
        }

        // Update profile manager cache with the new metadata
        await profileManager.processMetadataEvent(event)
    }
}
