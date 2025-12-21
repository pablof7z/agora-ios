import Foundation

public struct Invite: Sendable {
    public let code: String
    public let eventId: String
    public let inviterPubkey: String
    public let relay: String
    public let welcomeMessage: String?
    public let recipientName: String?

    public init(
        code: String,
        eventId: String,
        inviterPubkey: String,
        relay: String,
        welcomeMessage: String? = nil,
        recipientName: String? = nil
    ) {
        self.code = code
        self.eventId = eventId
        self.inviterPubkey = inviterPubkey
        self.relay = relay
        self.welcomeMessage = welcomeMessage
        self.recipientName = recipientName
    }
}
