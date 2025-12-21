import Foundation

public enum WalletType: String, CaseIterable, Sendable {
    case spark
    case cashu
    case nwc

    public var displayName: String {
        switch self {
        case .spark: return "Spark (Lightning)"
        case .cashu: return "Cashu (Ecash)"
        case .nwc: return "NWC (Remote Wallet)"
        }
    }
}

@MainActor
@Observable
public final class SettingsManager: Sendable {
    private let defaults = UserDefaults.standard

    public var selectedCommunity: String? {
        didSet {
            defaults.set(selectedCommunity, forKey: "selectedCommunity")
        }
    }

    public var selectedRelay: String? {
        didSet {
            defaults.set(selectedRelay, forKey: "selectedRelay")
        }
    }

    public var walletType: WalletType {
        didSet {
            defaults.set(walletType.rawValue, forKey: "walletType")
        }
    }

    public var hasCompletedOnboarding: Bool {
        didSet {
            defaults.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding")
        }
    }

    public var language: String {
        didSet {
            defaults.set(language, forKey: "language")
        }
    }

    public init() {
        self.selectedCommunity = defaults.string(forKey: "selectedCommunity")
        self.selectedRelay = defaults.string(forKey: "selectedRelay")
        self.walletType = WalletType(rawValue: defaults.string(forKey: "walletType") ?? "") ?? .spark
        self.hasCompletedOnboarding = defaults.bool(forKey: "hasCompletedOnboarding")
        self.language = defaults.string(forKey: "language") ?? "en"
    }

    public func selectCommunity(_ key: String) {
        guard let community = AgoraConstants.communityRelays[key] else { return }
        selectedCommunity = key
        selectedRelay = community.relay
        language = community.language
    }
}
