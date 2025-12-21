import Foundation
import NDKSwiftCore

public final class InviteService: @unchecked Sendable {
    private let ndk: NDK

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    /// Fetch invite by code (d-tag) from relay
    public func fetchInvite(code: String, relay: String) async throws -> Invite? {
        // Add relay if not already connected
        await ndk.addRelay(relay)

        let filter = NDKFilter(
            kinds: [Int(AgoraConstants.EventKind.invite)],
            tags: ["d": [code]]
        )

        let subscription = ndk.subscribe(filter: filter, cachePolicy: .cacheWithNetwork)

        var event: NDKEvent?
        for await receivedEvent in subscription.eventsUntilEOSE {
            event = receivedEvent
            break
        }

        guard let event = event else {
            return nil
        }

        // Parse content for welcome message and recipient name
        var welcomeMessage: String?
        var recipientName: String?

        if let data = event.content.data(using: String.Encoding.utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            welcomeMessage = json["welcomeMessage"] as? String
            recipientName = json["recipientName"] as? String
        }

        return Invite(
            code: code,
            eventId: event.id,
            inviterPubkey: event.pubkey,
            relay: relay,
            welcomeMessage: welcomeMessage,
            recipientName: recipientName
        )
    }

    /// Publish invite acceptance (kind 514)
    public func acceptInvite(_ invite: Invite) async throws {
        guard ndk.signer != nil else {
            throw InviteError.notAuthenticated
        }

        await AgoraLogger.shared.info("invite_accept_attempt", category: .invite, context: [
            "code": invite.code,
            "inviter": String(invite.inviterPubkey.prefix(16))
        ])

        let (event, _) = try await ndk.publish { builder in
            builder
                .kind(Int(AgoraConstants.EventKind.inviteAcceptance))
                .content("")
                .tag(["e", invite.eventId])
                .tag(["p", invite.inviterPubkey])
                .tag(["code", invite.code])
        }

        await AgoraLogger.shared.info("invite_accepted", category: .invite, context: [
            "event_id": String(event.id.prefix(16))
        ])
    }
}

public enum InviteError: Error {
    case notAuthenticated
    case inviteNotFound
    case alreadyRedeemed
}
