import SwiftUI
@preconcurrency import NDKSwiftCore
import NDKSwiftUI

public struct OnboardingView: View {
    @Environment(\.ndk) private var ndk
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

    @MainActor
    private func completeOnboarding() async {
        guard let ndk else { return }

        do {
            AgoraLogger.shared.info("onboarding_start", category: .onboarding, context: [
                "has_invite": String(invite != nil),
                "has_profile_name": String(!profileName.isEmpty)
            ])

            // Create account if not authenticated
            if ndk.signer == nil {
                let signer = try NDKPrivateKeySigner.generate()
                ndk.signer = signer
                AgoraLogger.shared.info("keypair_generated", category: .onboarding)
            }

            // Publish profile
            try await publishProfile()

            // Accept invite if present
            if let invite = invite {
                try await InviteService(ndk: ndk).acceptInvite(invite)
            }

            settings.hasCompletedOnboarding = true
            AgoraLogger.shared.info("onboarding_complete", category: .onboarding)
        } catch {
            AgoraLogger.shared.error("onboarding_failed", category: .onboarding, error: error)
        }
    }

    @MainActor
    private func publishProfile() async throws {
        guard let ndk else { return }

        var content: [String: String] = [:]
        if !profileName.isEmpty { content["name"] = profileName }
        if !profileAbout.isEmpty { content["about"] = profileAbout }

        let jsonData = try JSONEncoder().encode(content)
        let jsonString = String(data: jsonData, encoding: .utf8)!

        _ = try await ndk.publish { builder in
            builder
                .kind(0)
                .content(jsonString)
        }
    }
}
