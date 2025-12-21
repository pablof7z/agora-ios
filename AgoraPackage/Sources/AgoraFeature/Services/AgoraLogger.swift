import Foundation
import NDKSwiftCore

/// Structured logging for LLM debugging
/// Logs are formatted as structured key-value pairs for easy parsing
@MainActor
public final class AgoraLogger {
    public static let shared = AgoraLogger()

    /// Circular buffer of recent logs for export
    private var logBuffer: [LogEntry] = []
    private let maxBufferSize = 1000

    public enum Category: String, CaseIterable {
        case feed = "FEED"
        case compose = "COMPOSE"
        case profile = "PROFILE"
        case onboarding = "ONBOARDING"
        case invite = "INVITE"
        case wallet = "WALLET"
        case navigation = "NAV"
        case auth = "AUTH"
        case error = "ERROR"
    }

    public struct LogEntry: Identifiable, Codable {
        public let id: UUID
        public let timestamp: Date
        public let level: String
        public let category: String
        public let action: String
        public let context: [String: String]
        public let error: String?
        public let stackTrace: String?

        public init(
            level: String,
            category: String,
            action: String,
            context: [String: String],
            error: String?,
            stackTrace: String?
        ) {
            self.id = UUID()
            self.timestamp = Date()
            self.level = level
            self.category = category
            self.action = action
            self.context = context
            self.error = error
            self.stackTrace = stackTrace
        }
    }

    private init() {}

    // MARK: - Logging Methods

    public func debug(_ action: String, category: Category, context: [String: String] = [:]) {
        log(level: "DEBUG", category: category, action: action, context: context)
    }

    public func info(_ action: String, category: Category, context: [String: String] = [:]) {
        log(level: "INFO", category: category, action: action, context: context)
    }

    public func warning(_ action: String, category: Category, context: [String: String] = [:]) {
        log(level: "WARNING", category: category, action: action, context: context)
    }

    public func error(_ action: String, category: Category, error: Error, context: [String: String] = [:]) {
        let errorDescription = String(describing: error)
        let stackTrace = Thread.callStackSymbols.prefix(10).joined(separator: "\n")
        log(level: "ERROR", category: category, action: action, context: context, error: errorDescription, stackTrace: stackTrace)
    }

    private func log(
        level: String,
        category: Category,
        action: String,
        context: [String: String],
        error: String? = nil,
        stackTrace: String? = nil
    ) {
        let entry = LogEntry(
            level: level,
            category: category.rawValue,
            action: action,
            context: context,
            error: error,
            stackTrace: stackTrace
        )

        // Add to buffer
        logBuffer.append(entry)
        if logBuffer.count > maxBufferSize {
            logBuffer.removeFirst(logBuffer.count - maxBufferSize)
        }

        // Forward to NDKLogger for console/system logging
        let contextStr = context.isEmpty ? "" : " " + context.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
        let errorStr = error.map { " error=\"\($0)\"" } ?? ""
        let message = "[\(category.rawValue)] \(action)\(contextStr)\(errorStr)"

        let ndkLevel: NDKLogLevel = switch level {
        case "DEBUG": .debug
        case "INFO": .info
        case "WARNING": .warning
        case "ERROR": .error
        default: .info
        }

        NDKLogger.log(ndkLevel, category: .general, message)
    }

    // MARK: - Export for LLM

    /// Export recent logs as structured text for LLM analysis
    public func exportForLLM(lastN: Int = 100) -> String {
        let recentLogs = Array(logBuffer.suffix(lastN))

        var output = "# Agora iOS Debug Log Export\n"
        output += "Generated: \(ISO8601DateFormatter().string(from: Date()))\n"
        output += "Entries: \(recentLogs.count)\n\n"

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        if let jsonData = try? encoder.encode(recentLogs),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            output += "```json\n\(jsonString)\n```"
        }

        return output
    }

    /// Export as compact single-line-per-entry format
    public func exportCompact(lastN: Int = 100) -> String {
        let recentLogs = Array(logBuffer.suffix(lastN))
        let formatter = ISO8601DateFormatter()

        return recentLogs.map { entry in
            var line = "\(formatter.string(from: entry.timestamp)) [\(entry.level)] [\(entry.category)] \(entry.action)"
            if !entry.context.isEmpty {
                line += " " + entry.context.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
            }
            if let error = entry.error {
                line += " ERROR: \(error)"
            }
            return line
        }.joined(separator: "\n")
    }

    /// Get recent logs
    public var recentLogs: [LogEntry] {
        logBuffer
    }

    /// Clear log buffer
    public func clear() {
        logBuffer.removeAll()
    }
}

// MARK: - Convenience Extensions

public extension AgoraLogger {
    /// Log a user action (taps, navigations, etc.)
    func userAction(_ action: String, screen: String, details: [String: String] = [:]) {
        var context = details
        context["screen"] = screen
        info(action, category: .navigation, context: context)
    }

    /// Log feed operations
    func feedOperation(_ action: String, filter: [String: String] = [:]) {
        info(action, category: .feed, context: filter)
    }

    /// Log publish attempts
    func publishAttempt(kind: Int, contentLength: Int, hasReplyTo: Bool = false) {
        info("publish_attempt", category: .compose, context: [
            "kind": String(kind),
            "content_length": String(contentLength),
            "is_reply": String(hasReplyTo)
        ])
    }

    func publishSuccess(kind: Int, eventId: String) {
        info("publish_success", category: .compose, context: [
            "kind": String(kind),
            "event_id": String(eventId.prefix(16))
        ])
    }

    func publishFailed(kind: Int, error: Error) {
        self.error("publish_failed", category: .compose, error: error, context: [
            "kind": String(kind)
        ])
    }
}
