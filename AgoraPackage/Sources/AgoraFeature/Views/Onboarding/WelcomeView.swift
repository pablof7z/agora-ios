import SwiftUI

public struct WelcomeView: View {
    let invite: Invite?
    let onComplete: () async -> Void

    public var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(.green)

            Text("You're All Set!")
                .font(.title)
                .fontWeight(.bold)

            if let invite = invite, let message = invite.welcomeMessage {
                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            Text("Welcome to Agora. Connect with your community on the decentralized social network.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Spacer()

            Button {
                Task {
                    await onComplete()
                }
            } label: {
                Text("Get Started")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}
