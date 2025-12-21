import SwiftUI

/// View for creating and confirming backup passphrase
struct PassphraseSetupView: View {
    @Binding var passphrase: String
    @Binding var confirmPassphrase: String
    let onNext: () -> Void

    @State private var showPassphrase = false
    @State private var validationResult: PassphraseEncryption.ValidationResult?

    private var isValid: Bool {
        validationResult?.valid == true && passphrase == confirmPassphrase && !passphrase.isEmpty
    }

    private var passwordsMatch: Bool {
        passphrase == confirmPassphrase || confirmPassphrase.isEmpty
    }

    var body: some View {
        Form {
            Section {
                Text("Create a strong passphrase to encrypt your backup. You'll need this passphrase to recover your key.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section("Passphrase") {
                HStack {
                    if showPassphrase {
                        TextField("Enter passphrase", text: $passphrase)
                    } else {
                        SecureField("Enter passphrase", text: $passphrase)
                    }

                    Button {
                        showPassphrase.toggle()
                    } label: {
                        Image(systemName: showPassphrase ? "eye.slash" : "eye")
                            .foregroundStyle(.secondary)
                    }
                }

                if showPassphrase {
                    TextField("Confirm passphrase", text: $confirmPassphrase)
                } else {
                    SecureField("Confirm passphrase", text: $confirmPassphrase)
                }

                if !passwordsMatch {
                    Label("Passphrases don't match", systemImage: "xmark.circle")
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }

            Section("Requirements") {
                RequirementRow(
                    text: "At least 12 characters",
                    met: passphrase.count >= 12
                )
                RequirementRow(
                    text: "One uppercase letter",
                    met: passphrase.contains(where: { $0.isUppercase })
                )
                RequirementRow(
                    text: "One lowercase letter",
                    met: passphrase.contains(where: { $0.isLowercase })
                )
                RequirementRow(
                    text: "One number",
                    met: passphrase.contains(where: { $0.isNumber })
                )
                RequirementRow(
                    text: "One symbol",
                    met: passphrase.unicodeScalars.contains(where: { CharacterSet.alphanumerics.inverted.contains($0) })
                )
            }

            Section {
                Button("Continue") {
                    onNext()
                }
                .frame(maxWidth: .infinity)
                .disabled(!isValid)
            }
        }
        .onChange(of: passphrase) { _, newValue in
            validationResult = PassphraseEncryption.validateStrength(newValue)
        }
    }
}

struct RequirementRow: View {
    let text: String
    let met: Bool

    var body: some View {
        HStack {
            Image(systemName: met ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(met ? .green : .secondary)

            Text(text)
                .foregroundStyle(met ? .primary : .secondary)
        }
        .font(.subheadline)
    }
}
