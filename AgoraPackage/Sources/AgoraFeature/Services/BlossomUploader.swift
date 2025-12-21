import Foundation
import NDKSwiftCore
import CryptoKit

public struct BlossomUploadResult: Sendable {
    public let url: String
    public let sha256: String
    public let size: Int
    public let mimeType: String
}

@MainActor
public final class BlossomUploader {
    private let ndk: NDK

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    public func upload(imageData: Data, mimeType: String = "image/jpeg") async throws -> BlossomUploadResult {
        let sha256Hash = SHA256.hash(data: imageData)
        let hashHex = sha256Hash.map { String(format: "%02x", $0) }.joined()

        // Create auth event for Blossom (signed but not published to relays)
        let authEvent = try await createAuthEvent(sha256: hashHex, size: imageData.count, mimeType: mimeType)
        let authHeader = "Nostr \(authEvent.base64Encoded)"

        // Try each Blossom server until one succeeds
        var lastError: Error?

        for server in AgoraConstants.blossomServers {
            do {
                guard let url = URL(string: "\(server)/upload") else {
                    lastError = NSError(domain: "BlossomUploader", code: -2,
                                       userInfo: [NSLocalizedDescriptionKey: "Invalid server URL: \(server)"])
                    continue
                }
                var request = URLRequest(url: url)
                request.httpMethod = "PUT"
                request.setValue(mimeType, forHTTPHeaderField: "Content-Type")
                request.setValue(authHeader, forHTTPHeaderField: "Authorization")
                request.httpBody = imageData

                let (data, response) = try await URLSession.shared.data(for: request)

                guard let httpResponse = response as? HTTPURLResponse,
                      (200...299).contains(httpResponse.statusCode) else {
                    continue
                }

                // Parse response to get URL
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let blobUrl = json["url"] as? String {
                    return BlossomUploadResult(
                        url: blobUrl,
                        sha256: hashHex,
                        size: imageData.count,
                        mimeType: mimeType
                    )
                }

                // Fallback: construct URL from hash
                return BlossomUploadResult(
                    url: "\(server)/\(hashHex)",
                    sha256: hashHex,
                    size: imageData.count,
                    mimeType: mimeType
                )
            } catch {
                lastError = error
                continue
            }
        }

        throw lastError ?? NSError(domain: "BlossomUploader", code: -1, userInfo: [NSLocalizedDescriptionKey: "All Blossom servers failed"])
    }

    private func createAuthEvent(sha256: String, size: Int, mimeType: String) async throws -> NDKEvent {
        let builder = NDKEventBuilder(ndk: ndk)
            .kind(24242)
            .content("Upload \(sha256)")
            .tag(["t", "upload"])
            .tag(["x", sha256])
            .tag(["size", String(size)])
            .tag(["m", mimeType])
            .tag(["expiration", String(Int(Date().timeIntervalSince1970) + 300)])

        // Build the event (signs it) but don't publish to relays
        let event = try await builder.build()
        return event
    }
}

extension NDKEvent {
    var base64Encoded: String {
        // Encode the signed event as base64 JSON for Authorization header
        guard let jsonData = try? JSONEncoder().encode(self),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            return ""
        }
        return Data(jsonString.utf8).base64EncodedString()
    }
}
