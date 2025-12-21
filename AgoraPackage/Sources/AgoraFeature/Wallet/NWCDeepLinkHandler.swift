import Foundation
import UIKit

/// Handles NIP-1777 deep link pairing for NWC wallets
///
/// NIP-1777 enables seamless wallet pairing via deep links. The flow:
/// 1. App opens wallet with callback URL: `nostrnwc+{wallet}://connect?callback=agora&appname=Agora`
/// 2. Wallet shows pairing dialog
/// 3. User approves, wallet opens: `agora://nwc?uri=nostr+walletconnect://...`
/// 4. App parses URI and connects
public enum NWCDeepLinkHandler {

    /// Known NWC-compatible wallet apps
    public struct WalletApp: Identifiable, Sendable {
        public let id: String
        public let name: String
        public let scheme: String
        public let iconName: String

        public var deepLinkURL: URL? {
            var components = URLComponents()
            components.scheme = scheme
            components.host = "connect"
            components.queryItems = [
                URLQueryItem(name: "appname", value: "Agora"),
                URLQueryItem(name: "callback", value: "agora")
            ]
            return components.url
        }

        public var isInstalled: Bool {
            guard let url = URL(string: "\(scheme)://") else { return false }
            return UIApplication.shared.canOpenURL(url)
        }
    }

    /// Available wallet apps that support NIP-1777 pairing
    public static let supportedWallets: [WalletApp] = [
        WalletApp(
            id: "alby",
            name: "Alby Go",
            scheme: "nostrnwc+alby",
            iconName: "bolt.fill"
        ),
        WalletApp(
            id: "primal",
            name: "Primal",
            scheme: "nostrnwc+primal",
            iconName: "flame.fill"
        ),
        WalletApp(
            id: "minibits",
            name: "Minibits",
            scheme: "nostrnwc+minibits",
            iconName: "bitcoinsign.circle.fill"
        ),
        WalletApp(
            id: "generic",
            name: "Other NWC Wallet",
            scheme: "nostrnwc",
            iconName: "wallet.pass.fill"
        )
    ]

    /// Result of parsing an incoming deep link
    public enum DeepLinkResult: Sendable {
        case nwcConnection(uri: String)
        case unknown
    }

    /// Parse an incoming URL from wallet callback
    public static func parse(url: URL) -> DeepLinkResult {
        // Expected format: agora://nwc?uri=nostr+walletconnect://...
        guard url.scheme == "agora" else { return .unknown }
        guard url.host == "nwc" else { return .unknown }

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        guard let uriValue = components?.queryItems?.first(where: { $0.name == "uri" })?.value else {
            return .unknown
        }

        // Validate it's a proper NWC URI
        guard uriValue.hasPrefix("nostr+walletconnect://") else {
            return .unknown
        }

        return .nwcConnection(uri: uriValue)
    }

    /// Open a wallet app for pairing
    @MainActor
    public static func openWallet(_ wallet: WalletApp) async -> Bool {
        guard let url = wallet.deepLinkURL else { return false }
        return await UIApplication.shared.open(url)
    }

    /// Get list of installed NWC wallets
    @MainActor
    public static var installedWallets: [WalletApp] {
        supportedWallets.filter { $0.isInstalled }
    }
}
