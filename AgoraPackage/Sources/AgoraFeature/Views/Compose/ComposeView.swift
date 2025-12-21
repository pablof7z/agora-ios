import SwiftUI
@preconcurrency import NDKSwiftCore
import NDKSwiftUI

public struct ComposeView: View {
    @Environment(\.ndk) private var ndk
    @Environment(\.dismiss) private var dismiss

    let replyTo: Post?

    @State private var content = ""
    @State private var isPublishing = false

    public init(replyTo: Post? = nil) {
        self.replyTo = replyTo
    }

    public var body: some View {
        NavigationStack {
            VStack {
                if let replyTo = replyTo, let ndk {
                    HStack {
                        Text("Replying to")
                            .foregroundStyle(.secondary)
                        NDKUIDisplayName(ndk: ndk, pubkey: replyTo.authorPubkey, fallbackStyle: .npub)
                    }
                    .font(.caption)
                    .padding(.horizontal)
                }

                TextEditor(text: $content)
                    .padding()
                    .overlay(alignment: .topLeading) {
                        if content.isEmpty {
                            Text(replyTo != nil ? "Write your reply..." : "What's happening?")
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 28)
                                .allowsHitTesting(false)
                        }
                    }

                Spacer()
            }
            .navigationTitle(replyTo != nil ? "Reply" : "Compose")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await publish() }
                    } label: {
                        if isPublishing {
                            ProgressView()
                        } else {
                            Text("Post")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(content.isEmpty || isPublishing)
                }
            }
        }
        .glassSheetBackground()
    }

    private func publish() async {
        guard let ndk else { return }

        isPublishing = true
        defer { isPublishing = false }

        let contentToPublish = content
        let kind = replyTo != nil ? AgoraConstants.EventKind.genericReply : AgoraConstants.EventKind.textNote

        do {
            AgoraLogger.shared.publishAttempt(kind: kind, contentLength: contentToPublish.count, hasReplyTo: replyTo != nil)

            let (event, _) = try await TracingService.shared.withSpan("publish_post", attributes: [
                "kind": String(kind),
                "content_length": String(contentToPublish.count),
                "is_reply": String(replyTo != nil)
            ]) {
                if let replyTo = replyTo {
                    try await ndk.publish { builder in
                        builder
                            .kind(AgoraConstants.EventKind.genericReply)
                            .content(contentToPublish)
                            .tag(["e", replyTo.id, "", "root"])
                            .tag(["p", replyTo.authorPubkey])
                    }
                } else {
                    try await ndk.publish { builder in
                        builder
                            .kind(AgoraConstants.EventKind.textNote)
                            .content(contentToPublish)
                    }
                }
            }

            AgoraLogger.shared.publishSuccess(kind: kind, eventId: event.id)
            dismiss()
        } catch {
            AgoraLogger.shared.publishFailed(kind: kind, error: error)
        }
    }
}
