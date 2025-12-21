import SwiftUI

public struct LogExportView: View {
    @State private var exportedLogs = ""
    @State private var showShareSheet = false

    public init() {}

    public var body: some View {
        List {
            Section {
                Text("Export recent logs to help diagnose issues. Logs include user actions, errors, and system events.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Recent Activity") {
                ScrollView {
                    Text(AgoraLogger.shared.exportCompact(lastN: 50))
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 200)
            }

            Section {
                Button("Export Full Logs") {
                    exportedLogs = AgoraLogger.shared.exportForLLM(lastN: 100)
                    showShareSheet = true
                }

                Button("Clear Logs", role: .destructive) {
                    AgoraLogger.shared.clear()
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Total Entries: \(AgoraLogger.shared.recentLogs.count)")
                        .font(.caption)
                    Text("Buffer Size: 1000 max")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Debug Logs")
        .sheet(isPresented: $showShareSheet) {
            ShareSheet(items: [exportedLogs])
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
