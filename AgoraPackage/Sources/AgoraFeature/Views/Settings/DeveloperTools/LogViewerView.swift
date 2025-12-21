import NDKSwiftCore
import SwiftUI

struct LogViewerView: View {
    @State private var logs: [LogEntry] = []
    @State private var isCapturing = false
    @State private var selectedLevel: LogLevel? = nil
    @State private var selectedCategory: NDKLogCategory? = nil

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack {
                    Text("Level:")
                        .font(.caption)
                        .foregroundStyle(.secondary)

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
                    }

                    Spacer()

                    Button {
                        logs.removeAll()
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                    }
                }

                HStack {
                    Text("Category:")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            FilterChip(label: "All", isSelected: selectedCategory == nil) {
                                selectedCategory = nil
                            }

                            ForEach(commonCategories, id: \.self) { category in
                                FilterChip(
                                    label: category.rawValue,
                                    isSelected: selectedCategory == category,
                                    color: .purple
                                ) {
                                    selectedCategory = category
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal)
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
                    Text("NDK logs will appear here as they are generated")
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
                    } else {
                        stopCapturing()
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
        .onDisappear {
            stopCapturing()
        }
    }

    private var commonCategories: [NDKLogCategory] {
        [.relay, .subscription, .event, .cache, .auth, .connection, .network]
    }

    private var filteredLogs: [LogEntry] {
        var result = logs

        if let level = selectedLevel {
            result = result.filter { $0.level == level }
        }

        if let category = selectedCategory {
            result = result.filter { $0.category == category.rawValue }
        }

        return result
    }

    private func startCapturing() {
        NDKLogger.setLogLevel(.trace)
        NDKLogger.setLogHandler { [self] logMessage in
            Task { @MainActor in
                guard isCapturing else { return }

                let entry = parseLogMessage(logMessage)
                logs.append(entry)

                if logs.count > 500 {
                    logs.removeFirst(logs.count - 500)
                }
            }
        }
    }

    private func stopCapturing() {
        NDKLogger.setLogHandler(nil)
        NDKLogger.setLogLevel(.info)
    }

    private func parseLogMessage(_ message: String) -> LogEntry {
        var level: LogLevel = .info
        var category = "GENERAL"
        var content = message

        if message.contains("[ERROR]") {
            level = .error
        } else if message.contains("[WARNING]") {
            level = .warning
        } else if message.contains("[DEBUG]") || message.contains("[TRACE]") {
            level = .debug
        }

        for cat in NDKLogCategory.allCases {
            if message.contains("[\(cat.rawValue)]") {
                category = cat.rawValue
                break
            }
        }

        if let bracketEnd = message.lastIndex(of: "]") {
            let afterBrackets = message.index(after: bracketEnd)
            if afterBrackets < message.endIndex {
                content = String(message[afterBrackets...]).trimmingCharacters(in: .whitespaces)
            }
        }

        return LogEntry(level: level, message: content, source: category)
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
    var category: String { source }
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
