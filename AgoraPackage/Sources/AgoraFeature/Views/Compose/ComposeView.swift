import SwiftUI
import NDKSwiftCore
import NDKSwiftUI

public struct ComposeView: View {
    @Environment(NostrManager.self) private var nostrManager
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
                if let replyTo = replyTo {
                    HStack {
                        Text("Replying to")
                            .foregroundStyle(.secondary)
                        NDKUIDisplayName(ndk: nostrManager.ndk, pubkey: replyTo.authorPubkey, fallbackStyle: .npub)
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
    }

    private func publish() async {
        isPublishing = true
        defer { isPublishing = false }

        let contentToPublish = content

        do {
            if let replyTo = replyTo {
                _ = try await nostrManager.ndk.publish { builder in
                    builder
                        .kind(AgoraConstants.EventKind.genericReply)
                        .content(contentToPublish)
                        .tag(["e", replyTo.id, "", "root"])
                        .tag(["p", replyTo.authorPubkey])
                }
            } else {
                _ = try await nostrManager.ndk.publish { builder in
                    builder
                        .kind(AgoraConstants.EventKind.textNote)
                        .content(contentToPublish)
                }
            }
            dismiss()
        } catch {
            print("Publish error: \(error)")
        }
    }
}
