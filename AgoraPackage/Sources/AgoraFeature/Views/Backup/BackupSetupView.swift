import NDKSwiftCore
import NDKSwiftUI
import SwiftUI

/// Main backup setup wizard
struct BackupSetupView: View {
    @Environment(\.ndk) private var ndk
    @Environment(\.dismiss) private var dismiss

    @State private var currentStep: BackupStep = .passphrase
    @State private var passphrase = ""
    @State private var confirmPassphrase = ""
    @State private var threshold = 2
    @State private var totalShards = 3
    @State private var selectedTrustees: [Trustee] = []
    @State private var backupManager: BackupManager?
    @State private var errorMessage: String?

    enum BackupStep {
        case passphrase
        case quorum
        case trustees
        case confirm
        case progress
        case complete
    }

    var body: some View {
        NavigationStack {
            Group {
                switch currentStep {
                case .passphrase:
                    PassphraseSetupView(
                        passphrase: $passphrase,
                        confirmPassphrase: $confirmPassphrase,
                        onNext: { currentStep = .quorum }
                    )
                case .quorum:
                    QuorumConfigView(
                        threshold: $threshold,
                        totalShards: $totalShards,
                        onNext: { currentStep = .trustees },
                        onBack: { currentStep = .passphrase }
                    )
                case .trustees:
                    TrusteeSelectionView(
                        selectedTrustees: $selectedTrustees,
                        requiredCount: totalShards,
                        onNext: { currentStep = .confirm },
                        onBack: { currentStep = .quorum }
                    )
                case .confirm:
                    BackupConfirmationView(
                        threshold: threshold,
                        totalShards: totalShards,
                        trustees: selectedTrustees,
                        onConfirm: startBackup,
                        onBack: { currentStep = .trustees }
                    )
                case .progress:
                    BackupProgressView(progress: backupManager?.backupProgress ?? .idle)
                case .complete:
                    BackupCompleteView(onDone: { dismiss() })
                }
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if currentStep != .progress {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
            .alert("Backup Error", isPresented: .init(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .task {
            guard let ndk else { return }
            backupManager = BackupManager(ndk: ndk)
        }
    }

    private var navigationTitle: String {
        switch currentStep {
        case .passphrase: return "Create Passphrase"
        case .quorum: return "Configure Backup"
        case .trustees: return "Select Trustees"
        case .confirm: return "Confirm Backup"
        case .progress: return "Creating Backup"
        case .complete: return "Backup Complete"
        }
    }

    private func startBackup() {
        guard let ndk, let signer = ndk.signer as? NDKPrivateKeySigner else {
            errorMessage = "No private key available"
            return
        }

        currentStep = .progress

        Task {
            do {
                let privateKeyHex = signer.privateKeyForNIP59

                let config = BackupConfig(
                    threshold: threshold,
                    totalShards: totalShards,
                    trustees: selectedTrustees,
                    passphrase: passphrase
                )

                try await backupManager?.performBackup(
                    privateKeyHex: privateKeyHex,
                    config: config
                )

                currentStep = .complete
            } catch {
                errorMessage = error.localizedDescription
                currentStep = .confirm
            }
        }
    }
}

// MARK: - Progress View

struct BackupProgressView: View {
    let progress: BackupProgress

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            ProgressView()
                .scaleEffect(1.5)

            Text(progress.description)
                .font(.headline)
                .multilineTextAlignment(.center)

            if case .publishing(let current, let total) = progress {
                ProgressView(value: Double(current), total: Double(total))
                    .padding(.horizontal, 40)
            }

            Spacer()
        }
        .padding()
    }
}

// MARK: - Complete View

struct BackupCompleteView: View {
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(.green)

            Text("Backup Complete!")
                .font(.title)
                .fontWeight(.bold)

            Text("Your key has been securely split and distributed to your trustees. Remember your passphrase - you'll need it to recover your key.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Spacer()

            Button("Done") {
                onDone()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding()
    }
}
