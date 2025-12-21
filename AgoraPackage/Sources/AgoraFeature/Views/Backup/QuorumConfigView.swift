import SwiftUI

/// View for configuring threshold and total shards
struct QuorumConfigView: View {
    @Binding var threshold: Int
    @Binding var totalShards: Int
    let onNext: () -> Void
    let onBack: () -> Void

    var body: some View {
        Form {
            Section {
                Text("Choose how to split your key. Your key will be divided into pieces distributed to trusted contacts.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section("Total Pieces") {
                Picker("Total pieces", selection: $totalShards) {
                    ForEach(BackupConstants.Shard.minTotalShards...BackupConstants.Shard.maxTotalShards, id: \.self) { count in
                        Text("\(count) pieces").tag(count)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 120)

                Text("Your key will be split into \(totalShards) pieces, each given to a different trusted contact.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Recovery Threshold") {
                Picker("Pieces needed", selection: $threshold) {
                    ForEach(BackupConstants.Shard.minThreshold...min(BackupConstants.Shard.maxThreshold, totalShards), id: \.self) { count in
                        Text("\(count) pieces").tag(count)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 120)

                Text("You'll need any \(threshold) of the \(totalShards) pieces to recover your key.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                QuorumSummary(threshold: threshold, totalShards: totalShards)
            }

            Section {
                HStack {
                    Button("Back") {
                        onBack()
                    }
                    .buttonStyle(.bordered)

                    Spacer()

                    Button("Continue") {
                        onNext()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .onChange(of: totalShards) { _, newValue in
            // Ensure threshold doesn't exceed total
            if threshold > newValue {
                threshold = newValue
            }
        }
    }
}

struct QuorumSummary: View {
    let threshold: Int
    let totalShards: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "key.fill")
                    .foregroundStyle(.orange)
                Text("Security Summary")
                    .fontWeight(.semibold)
            }

            VStack(alignment: .leading, spacing: 8) {
                SummaryRow(
                    icon: "person.3.fill",
                    text: "You'll select \(totalShards) trustees"
                )

                SummaryRow(
                    icon: "lock.shield.fill",
                    text: "Any \(threshold) trustees can help you recover"
                )

                SummaryRow(
                    icon: "xmark.shield.fill",
                    text: "\(totalShards - threshold + 1) can be unavailable and you can still recover"
                )
            }
            .font(.subheadline)
        }
        .padding(.vertical, 4)
    }
}

struct SummaryRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(.secondary)
                .frame(width: 20)

            Text(text)
                .foregroundStyle(.secondary)
        }
    }
}
