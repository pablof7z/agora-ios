import SwiftUI

public struct ProfileSetupView: View {
    @Binding var name: String
    @Binding var about: String
    let suggestedName: String?
    let onNext: () -> Void

    public var body: some View {
        VStack(spacing: 24) {
            Text("Set Up Your Profile")
                .font(.title2)
                .fontWeight(.semibold)

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Display Name")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    TextField("Your name", text: $name)
                        .textFieldStyle(.roundedBorder)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("About")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    TextField("Tell us about yourself", text: $about, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(3...6)
                }
            }
            .padding()

            Spacer()

            Button("Continue") {
                onNext()
            }
            .buttonStyle(.borderedProminent)
            .disabled(name.isEmpty)
        }
        .padding()
        .onAppear {
            if let suggested = suggestedName, name.isEmpty {
                name = suggested
            }
        }
    }
}
