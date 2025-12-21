import Foundation
@preconcurrency import NDKSwiftCore

/// Service for handling Nostr event interactions (react, repost, zap)
@MainActor
enum InteractionService {

    /// React to an event with a "+" (like)
    /// - Parameters:
    ///   - ndk: NDK instance
    ///   - event: Event to react to
    /// - Returns: The published reaction event ID
    @discardableResult
    static func react(ndk: NDK, to event: NDKEvent) async throws -> String {
        let (reactionEvent, _) = try await ndk.publish { builder in
            builder
                .kind(AgoraConstants.EventKind.reaction)
                .content("+")
                .tag(["e", event.id])
                .tag(["p", event.pubkey])
        }
        return reactionEvent.id
    }

    /// Repost an event
    /// - Parameters:
    ///   - ndk: NDK instance
    ///   - event: Event to repost
    /// - Returns: The published repost event ID
    @discardableResult
    static func repost(ndk: NDK, event: NDKEvent) async throws -> String {
        // Encode the original event as JSON for the content
        let eventJSON = try JSONEncoder().encode(event)
        let eventJSONString = String(data: eventJSON, encoding: .utf8) ?? ""

        let (repostEvent, _) = try await ndk.publish { builder in
            builder
                .kind(AgoraConstants.EventKind.repost)
                .content(eventJSONString)
                .tag(["e", event.id, "", "mention"])
                .tag(["p", event.pubkey])
        }
        return repostEvent.id
    }

    /// Create a zap request for an event
    /// - Parameters:
    ///   - ndk: NDK instance
    ///   - event: Event to zap
    ///   - amountSats: Amount in satoshis
    ///   - comment: Optional zap comment
    /// - Returns: The zap request event (not published - sent to LNURL)
    static func createZapRequest(
        ndk: NDK,
        for event: NDKEvent,
        amountSats: Int,
        comment: String = ""
    ) async throws -> NDKEvent {
        guard let signer = ndk.signer else {
            throw InteractionError.noSigner
        }

        let userPubkey = try await signer.pubkey

        // Build zap request event (kind 9734)
        let zapRequest = try await NDKEventBuilder(ndk: ndk)
            .kind(9734)
            .content(comment)
            .tag(["e", event.id])
            .tag(["p", event.pubkey])
            .tag(["amount", String(amountSats * 1000)]) // millisats
            .tag(["relays"] + BackupConstants.defaultRelays.prefix(5))
            .build(signer: signer, generateContentTags: false)

        return zapRequest
    }
}

enum InteractionError: LocalizedError {
    case noSigner
    case zapFailed(String)

    var errorDescription: String? {
        switch self {
        case .noSigner:
            return "No signer available"
        case .zapFailed(let reason):
            return "Zap failed: \(reason)"
        }
    }
}
