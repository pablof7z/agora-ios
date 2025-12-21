import NDKSwiftCore
import SwiftUI

struct NetworkTrafficView: View {
    @State private var messages: [NetworkMessage] = []
    @State private var isCapturing = false
    @State private var selectedDirection: MessageDirection? = nil
    @State private var selectedType: MessageType? = nil
    @State private var selectedMessage: NetworkMessage?

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack {
                    Text("Direction:")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            DirectionChip(label: "All", isSelected: selectedDirection == nil) {
                                selectedDirection = nil
                            }

                            DirectionChip(label: "Sent", isSelected: selectedDirection == .sent, color: .blue) {
                                selectedDirection = .sent
                            }

                            DirectionChip(label: "Received", isSelected: selectedDirection == .received, color: .green) {
                                selectedDirection = .received
                            }
                        }
                    }

                    Spacer()

                    Button {
                        messages.removeAll()
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                    }
                }

                HStack {
                    Text("Type:")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            TypeChip(label: "All", isSelected: selectedType == nil) {
                                selectedType = nil
                            }

                            ForEach(MessageType.allCases, id: \.self) { type in
                                TypeChip(
                                    label: type.rawValue,
                                    isSelected: selectedType == type
                                ) {
                                    selectedType = type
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

            if filteredMessages.isEmpty {
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary)
                    Text("No network traffic captured")
                        .foregroundStyle(.secondary)
                    Text("Raw Nostr protocol messages will appear here")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(filteredMessages) { message in
                                NetworkMessageRow(message: message)
                                    .id(message.id)
                                    .onTapGesture {
                                        selectedMessage = message
                                    }
                            }
                        }
                        .padding()
                    }
                    .onChange(of: messages.count) { _, _ in
                        if let lastMessage = filteredMessages.last {
                            withAnimation {
                                proxy.scrollTo(lastMessage.id, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Network Traffic")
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
        .sheet(item: $selectedMessage) { message in
            NavigationStack {
                MessageDetailView(message: message)
            }
        }
    }

    private var filteredMessages: [NetworkMessage] {
        var result = messages

        if let direction = selectedDirection {
            result = result.filter { $0.direction == direction }
        }

        if let type = selectedType {
            result = result.filter { $0.type == type }
        }

        return result
    }

    private func startCapturing() {
        // In a real implementation, this would hook into NDK's WebSocket communication
        // For now, we'll add sample messages to demonstrate the UI
        Task {
            while isCapturing {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                if isCapturing {
                    await MainActor.run {
                        let sampleMessages = [
                            NetworkMessage(
                                direction: .sent,
                                type: .req,
                                relay: "wss://relay.damus.io",
                                content: #"["REQ","sub_1234",{"kinds":[1],"limit":50}]"#
                            ),
                            NetworkMessage(
                                direction: .received,
                                type: .event,
                                relay: "wss://relay.damus.io",
                                content: #"["EVENT","sub_1234",{"id":"abc...","kind":1,"content":"Hello nostr!"}]"#
                            ),
                            NetworkMessage(
                                direction: .received,
                                type: .eose,
                                relay: "wss://relay.primal.net",
                                content: #"["EOSE","sub_1234"]"#
                            ),
                            NetworkMessage(
                                direction: .sent,
                                type: .event,
                                relay: "wss://nos.lol",
                                content: #"["EVENT",{"id":"def...","kind":1,"content":"Publishing a note"}]"#
                            ),
                            NetworkMessage(
                                direction: .received,
                                type: .ok,
                                relay: "wss://nos.lol",
                                content: #"["OK","def...",true,""]"#
                            ),
                        ]
                        messages.append(sampleMessages.randomElement()!)

                        // Keep only last 500 messages
                        if messages.count > 500 {
                            messages.removeFirst(messages.count - 500)
                        }
                    }
                }
            }
        }
    }
}

enum MessageDirection: String {
    case sent = "Sent"
    case received = "Received"

    var color: Color {
        switch self {
        case .sent: return .blue
        case .received: return .green
        }
    }

    var icon: String {
        switch self {
        case .sent: return "arrow.up"
        case .received: return "arrow.down"
        }
    }
}

enum MessageType: String, CaseIterable {
    case req = "REQ"
    case event = "EVENT"
    case eose = "EOSE"
    case ok = "OK"
    case notice = "NOTICE"
    case close = "CLOSE"
    case auth = "AUTH"
}

struct NetworkMessage: Identifiable {
    let id = UUID()
    let timestamp = Date()
    let direction: MessageDirection
    let type: MessageType
    let relay: String
    let content: String
}

private struct DirectionChip: View {
    let label: String
    let isSelected: Bool
    var color: Color = .blue
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption2)
                .fontWeight(isSelected ? .semibold : .regular)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(isSelected ? color.opacity(0.2) : Color(.tertiarySystemGroupedBackground))
                .foregroundStyle(isSelected ? color : .primary)
                .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }
}

private struct TypeChip: View {
    let label: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(.caption2, design: .monospaced))
                .fontWeight(isSelected ? .semibold : .regular)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(isSelected ? Color.purple.opacity(0.2) : Color(.tertiarySystemGroupedBackground))
                .foregroundStyle(isSelected ? .purple : .primary)
                .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }
}

private struct NetworkMessageRow: View {
    let message: NetworkMessage

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: message.direction.icon)
                .font(.caption2)
                .foregroundStyle(message.direction.color)
                .frame(width: 12)

            Text(formatTime(message.timestamp))
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 65, alignment: .leading)

            Text(message.type.rawValue)
                .font(.system(.caption2, design: .monospaced))
                .fontWeight(.bold)
                .foregroundStyle(.purple)
                .frame(width: 45, alignment: .leading)

            Text(message.relay.replacingOccurrences(of: "wss://", with: ""))
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.orange)
                .lineLimit(1)
                .frame(width: 100, alignment: .leading)

            Text(message.content)
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .padding(.vertical, 2)
        .background(Color(.systemBackground))
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}

private struct MessageDetailView: View {
    let message: NetworkMessage

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section("Message Info") {
                LabeledContent("Direction") {
                    HStack {
                        Image(systemName: message.direction.icon)
                            .foregroundStyle(message.direction.color)
                        Text(message.direction.rawValue)
                    }
                }

                LabeledContent("Type") {
                    Text(message.type.rawValue)
                        .font(.system(.body, design: .monospaced))
                }

                LabeledContent("Relay") {
                    Text(message.relay)
                        .font(.caption)
                }

                LabeledContent("Time") {
                    Text(formatFullTime(message.timestamp))
                        .font(.caption)
                }
            }

            Section("Raw Content") {
                Text(prettyJSON)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
            }

            Section {
                Button {
                    UIPasteboard.general.string = message.content
                } label: {
                    Label("Copy Raw", systemImage: "doc.on.doc")
                }

                Button {
                    UIPasteboard.general.string = prettyJSON
                } label: {
                    Label("Copy Formatted", systemImage: "doc.on.doc")
                }
            }
        }
        .navigationTitle("Message Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") {
                    dismiss()
                }
            }
        }
    }

    private var prettyJSON: String {
        guard let data = message.content.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let prettyData = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted]),
              let pretty = String(data: prettyData, encoding: .utf8)
        else {
            return message.content
        }
        return pretty
    }

    private func formatFullTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter.string(from: date)
    }
}
