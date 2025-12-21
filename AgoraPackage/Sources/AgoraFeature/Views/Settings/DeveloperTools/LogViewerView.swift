import NDKSwiftCore
import SwiftUI

struct LogViewerView: View {
    @State private var logs: [LogEntry] = []
    @State private var isCapturing = false
    @State private var selectedLevel: LogLevel? = nil

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(label: "All", isSelected: selectedLevel == nil) {
                            selectedLevel = nil
                        }

                        ForEach(LogLevel.allCases, id: \.self) { level in
                            FilterChip(
                                label: level.rawValue,
                                isSelected: selectedLevel == level,
                                color: level.color
                            ) {
                                selectedLevel = level
                            }
                        }
                    }
                    .padding(.horizontal)
                }

                Spacer()

                Button {
                    logs.removeAll()
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                }
                .padding(.trailing)
            }
            .padding(.vertical, 8)
            .background(Color(.systemGroupedBackground))

            Divider()

            if filteredLogs.isEmpty {
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: "doc.plaintext")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary)
                    Text("No logs captured")
                        .foregroundStyle(.secondary)
                    Text("Logs will appear here as they are generated")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 4) {
                            ForEach(filteredLogs) { log in
                                LogRow(entry: log)
                                    .id(log.id)
                            }
                        }
                        .padding()
                    }
                    .onChange(of: logs.count) { _, _ in
                        if let lastLog = filteredLogs.last {
                            withAnimation {
                                proxy.scrollTo(lastLog.id, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Log Viewer")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isCapturing.toggle()
                    if isCapturing {
                        startCapturing()
                    }
                } label: {
                    Image(systemName: isCapturing ? "pause.circle.fill" : "play.circle.fill")
                        .foregroundStyle(isCapturing ? .orange : .green)
                }
            }
        }
        .onAppear {
            isCapturing = true
            startCapturing()
        }
    }

    private var filteredLogs: [LogEntry] {
        guard let level = selectedLevel else { return logs }
        return logs.filter { $0.level == level }
    }

    private func startCapturing() {
        // In a real implementation, this would subscribe to NDK's logging system
        // For now, we'll add sample logs to demonstrate the UI
        Task {
            while isCapturing {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if isCapturing {
                    await MainActor.run {
                        let sampleLogs = [
                            LogEntry(level: .debug, message: "Relay connection established", source: "NDKPool"),
                            LogEntry(level: .info, message: "Subscription created: sub_\(Int.random(in: 1000...9999))", source: "NDKSubscription"),
                            LogEntry(level: .debug, message: "Received EVENT message", source: "NDKRelay"),
                            LogEntry(level: .info, message: "Cache hit for profile", source: "NDKCache"),
                        ]
                        logs.append(sampleLogs.randomElement()!)

                        // Keep only last 500 logs
                        if logs.count > 500 {
                            logs.removeFirst(logs.count - 500)
                        }
                    }
                }
            }
        }
    }
}

enum LogLevel: String, CaseIterable {
    case debug = "Debug"
    case info = "Info"
    case warning = "Warning"
    case error = "Error"

    var color: Color {
        switch self {
        case .debug: return .gray
        case .info: return .blue
        case .warning: return .orange
        case .error: return .red
        }
    }
}

struct LogEntry: Identifiable {
    let id = UUID()
    let timestamp = Date()
    let level: LogLevel
    let message: String
    let source: String
}

private struct FilterChip: View {
    let label: String
    let isSelected: Bool
    var color: Color = .blue
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption)
                .fontWeight(isSelected ? .semibold : .regular)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? color.opacity(0.2) : Color(.tertiarySystemGroupedBackground))
                .foregroundStyle(isSelected ? color : .primary)
                .cornerRadius(16)
        }
        .buttonStyle(.plain)
    }
}

private struct LogRow: View {
    let entry: LogEntry

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(formatTime(entry.timestamp))
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 70, alignment: .leading)

            Text(entry.level.rawValue.prefix(1).uppercased())
                .font(.system(.caption2, design: .monospaced))
                .fontWeight(.bold)
                .foregroundStyle(entry.level.color)
                .frame(width: 16)

            Text("[\(entry.source)]")
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.purple)

            Text(entry.message)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.primary)
        }
        .padding(.vertical, 2)
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter.string(from: date)
    }
}
