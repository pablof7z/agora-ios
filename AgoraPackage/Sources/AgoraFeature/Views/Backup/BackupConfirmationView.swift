import SwiftUI

/// View for reviewing and confirming backup settings
struct BackupConfirmationView: View {
    let threshold: Int
    let totalShards: Int
    let trustees: [Trustee]
    let onConfirm: () -> Void
    let onBack: () -> Void

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text("Important")
                            .fontWeight(.semibold)
                    }

                    Text("After backup, your key will be split into \(totalShards) encrypted pieces. You will need your passphrase and any \(threshold) trustees to recover.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Backup Configuration") {
                LabeledContent("Total pieces", value: "\(totalShards)")
                LabeledContent("Pieces needed to recover", value: "\(threshold)")
                LabeledContent("Pieces that can be lost", value: "\(totalShards - threshold)")
            }

            Section("Selected Trustees") {
                ForEach(Array(trustees.enumerated()), id: \.element.id) { index, trustee in
                    HStack {
                        Text("\(index + 1)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(width: 20)

                        VStack(alignment: .leading) {
                            Text(trustee.name ?? "Unknown")
                                .font(.body)

                            if let nip05 = trustee.nip05 {
                                Text(nip05)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text(String(trustee.pubkey.prefix(16)) + "...")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "lock.fill")
                            .foregroundStyle(.green)
                        Text("Security Note")
                            .fontWeight(.semibold)
                    }

                    Text("Each trustee will receive an encrypted piece. They cannot read your key - they only hold one piece of the puzzle. Only with your passphrase and enough pieces can the key be recovered.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                HStack {
                    Button("Back") {
                        onBack()
                    }
                    .buttonStyle(.bordered)

                    Spacer()

                    Button("Create Backup") {
                        onConfirm()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
    }
}
