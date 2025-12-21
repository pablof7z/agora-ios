import NDKSwiftCore
import NDKSwiftUI
import SwiftUI

/// View for recovering key from backup
struct RecoveryView: View {
    @Environment(\.ndk) private var ndk
    @Environment(\.dismiss) private var dismiss

    @State private var currentStep: RecoveryStep = .passphrase
    @State private var passphrase = ""
    @State private var backupManager: BackupManager?
    @State private var metadata: BackupMetadata?
    @State private var collectedShards: [EncryptedShard] = []
    @State private var errorMessage: String?
    @State private var recoveredKey: String?

    enum RecoveryStep {
        case passphrase
        case collecting
        case progress
        case complete
    }

    var body: some View {
        NavigationStack {
            Group {
                switch currentStep {
                case .passphrase:
                    RecoveryPassphraseView(
                        passphrase: $passphrase,
                        onNext: startRecovery
                    )
                case .collecting:
                    ShardCollectionView(
                        metadata: metadata,
                        collectedShards: $collectedShards,
                        onRecover: recoverKey,
                        onBack: { currentStep = .passphrase }
                    )
                case .progress:
                    RecoveryProgressView(progress: backupManager?.recoveryProgress ?? .idle)
                case .complete:
                    RecoveryCompleteView(
                        recoveredKey: recoveredKey,
                        onDone: { dismiss() }
                    )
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
            .alert("Recovery Error", isPresented: .init(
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
        case .passphrase: return "Enter Passphrase"
        case .collecting: return "Collect Shards"
        case .progress: return "Recovering"
        case .complete: return "Recovery Complete"
        }
    }

    private func startRecovery() {
        Task {
            do {
                metadata = try await backupManager?.fetchMetadata()
                if metadata != nil {
                    currentStep = .collecting
                } else {
                    errorMessage = "No backup found for this account"
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func recoverKey() {
        guard !collectedShards.isEmpty else {
            errorMessage = "No shards collected"
            return
        }

        currentStep = .progress

        Task {
            do {
                recoveredKey = try await backupManager?.recoverKey(
                    shards: collectedShards,
                    passphrase: passphrase
                )
                currentStep = .complete
            } catch {
                errorMessage = error.localizedDescription
                currentStep = .collecting
            }
        }
    }
}

// MARK: - Recovery Passphrase View

struct RecoveryPassphraseView: View {
    @Binding var passphrase: String
    let onNext: () -> Void

    @State private var showPassphrase = false

    var body: some View {
        Form {
            Section {
                Text("Enter the passphrase you used when creating your backup.")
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
            }

            Section {
                Button("Continue") {
                    onNext()
                }
                .frame(maxWidth: .infinity)
                .disabled(passphrase.isEmpty)
            }
        }
    }
}

// MARK: - Shard Collection View

struct ShardCollectionView: View {
    let metadata: BackupMetadata?
    @Binding var collectedShards: [EncryptedShard]
    let onRecover: () -> Void
    let onBack: () -> Void

    private var threshold: Int {
        metadata?.threshold ?? 2
    }

    private var canRecover: Bool {
        collectedShards.count >= threshold
    }

    var body: some View {
        Form {
            Section {
                Text("You need \(threshold) of \(metadata?.totalShards ?? 0) shards to recover your key. Contact your trustees and ask them to share their shard with you.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section("Progress") {
                HStack {
                    Text("Shards collected")
                    Spacer()
                    Text("\(collectedShards.count) / \(threshold)")
                        .foregroundStyle(canRecover ? .green : .secondary)
                }

                ProgressView(value: Double(collectedShards.count), total: Double(threshold))
            }

            Section("Trustees") {
                if let trustees = metadata?.trustees {
                    ForEach(trustees, id: \.pubkey) { trustee in
                        HStack {
                            Text("Shard \(trustee.shardIndex)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 60)

                            Text(String(trustee.pubkey.prefix(16)) + "...")
                                .font(.body)

                            Spacer()

                            if collectedShards.contains(where: { $0.index == trustee.shardIndex }) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            } else {
                                Image(systemName: "circle.dashed")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Section {
                Text("To add a shard, paste the encrypted shard data you received from a trustee.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                NavigationLink("Add Shard Manually") {
                    ManualShardEntryView(collectedShards: $collectedShards)
                }
            }

            Section {
                HStack {
                    Button("Back") {
                        onBack()
                    }
                    .buttonStyle(.bordered)

                    Spacer()

                    Button("Recover Key") {
                        onRecover()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canRecover)
                }
            }
        }
    }
}

// MARK: - Manual Shard Entry

struct ManualShardEntryView: View {
    @Binding var collectedShards: [EncryptedShard]
    @Environment(\.dismiss) private var dismiss

    @State private var shardJson = ""
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section {
                Text("Paste the shard JSON you received from your trustee.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section("Shard Data") {
                TextEditor(text: $shardJson)
                    .frame(minHeight: 150)
                    .font(.system(.body, design: .monospaced))
            }

            if let error = errorMessage {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                }
            }

            Section {
                Button("Add Shard") {
                    addShard()
                }
                .frame(maxWidth: .infinity)
                .disabled(shardJson.isEmpty)
            }
        }
        .navigationTitle("Add Shard")
    }

    private func addShard() {
        guard let data = shardJson.data(using: .utf8) else {
            errorMessage = "Invalid input"
            return
        }

        do {
            let shard = try JSONDecoder().decode(EncryptedShard.self, from: data)

            if collectedShards.contains(where: { $0.index == shard.index }) {
                errorMessage = "This shard has already been added"
                return
            }

            collectedShards.append(shard)
            dismiss()
        } catch {
            errorMessage = "Invalid shard format: \(error.localizedDescription)"
        }
    }
}

// MARK: - Recovery Progress View

struct RecoveryProgressView: View {
    let progress: RecoveryProgress

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            ProgressView()
                .scaleEffect(1.5)

            Text(progress.description)
                .font(.headline)
                .multilineTextAlignment(.center)

            Spacer()
        }
        .padding()
    }
}

// MARK: - Recovery Complete View

struct RecoveryCompleteView: View {
    let recoveredKey: String?
    let onDone: () -> Void

    @State private var showKey = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(.green)

            Text("Key Recovered!")
                .font(.title)
                .fontWeight(.bold)

            Text("Your private key has been successfully reconstructed from your backup shards.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            if let key = recoveredKey {
                VStack(spacing: 8) {
                    Button {
                        showKey.toggle()
                    } label: {
                        Label(
                            showKey ? "Hide Key" : "Show Key",
                            systemImage: showKey ? "eye.slash" : "eye"
                        )
                    }

                    if showKey {
                        Text(key)
                            .font(.system(.caption, design: .monospaced))
                            .padding()
                            .background(Color(.systemGray6))
                            .cornerRadius(8)
                            .textSelection(.enabled)
                    }

                    Button {
                        UIPasteboard.general.string = key
                    } label: {
                        Label("Copy Key", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                }
            }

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
