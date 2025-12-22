import Foundation
import NDKSwiftCore

/// Tracks profile loading statistics for debugging purposes
@MainActor
@Observable
public final class ProfileStatsService: Sendable {
    public struct ProfileStats: Sendable {
        public var totalAuthors: Int = 0
        public var withFullProfile: Int = 0      // Has name AND picture
        public var withPartialProfile: Int = 0   // Has name OR picture
        public var withNoProfile: Int = 0        // No metadata at all
        public var errors: Int = 0

        public var loadedPercentage: Double {
            guard totalAuthors > 0 else { return 0 }
            return Double(withFullProfile + withPartialProfile) / Double(totalAuthors) * 100
        }

        public var missingPercentage: Double {
            guard totalAuthors > 0 else { return 0 }
            return Double(withNoProfile) / Double(totalAuthors) * 100
        }
    }

    public struct ProfileDetail: Identifiable, Sendable {
        public let id: String
        public let pubkey: String
        public let hasName: Bool
        public let hasPicture: Bool
        public let name: String?
        public let picture: String?

        public var status: ProfileStatus {
            if hasName && hasPicture { return .full }
            if hasName || hasPicture { return .partial }
            return .missing
        }

        public enum ProfileStatus: String, Sendable {
            case full = "Full"
            case partial = "Partial"
            case missing = "Missing"
        }
    }

    private let ndk: NDK

    public private(set) var stats = ProfileStats()
    public private(set) var profileDetails: [ProfileDetail] = []
    public private(set) var isLoading = false
    public private(set) var lastAnalyzedAt: Date?

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    /// Analyze profiles for a set of pubkeys (typically from feed posts)
    public func analyzeProfiles(pubkeys: [String]) async {
        isLoading = true
        defer { isLoading = false }

        let uniquePubkeys = Array(Set(pubkeys))
        var newStats = ProfileStats()
        newStats.totalAuthors = uniquePubkeys.count

        var details: [ProfileDetail] = []

        for pubkey in uniquePubkeys {
            let user = NDKUser(pubkey: pubkey, ndk: ndk)
            let profile = user.profile  // New API: non-optional, auto-updates

            let hasName = !profile.name.isEmpty
            let pictureString = profile.metadata?.picture ?? ""
            let hasPicture = !pictureString.isEmpty

            let detail = ProfileDetail(
                id: pubkey,
                pubkey: pubkey,
                hasName: hasName,
                hasPicture: hasPicture,
                name: hasName ? profile.name : nil,
                picture: hasPicture ? pictureString : nil
            )
            details.append(detail)

            if hasName && hasPicture {
                newStats.withFullProfile += 1
            } else if hasName || hasPicture {
                newStats.withPartialProfile += 1
            } else {
                newStats.withNoProfile += 1
            }
        }

        stats = newStats
        profileDetails = details.sorted { $0.status.rawValue > $1.status.rawValue }
        lastAnalyzedAt = Date()

        // Log summary stats
        AgoraLogger.shared.info("profile_stats_analyzed", category: .profile, context: [
            "total_authors": String(newStats.totalAuthors),
            "with_full_profile": String(newStats.withFullProfile),
            "with_partial_profile": String(newStats.withPartialProfile),
            "with_no_profile": String(newStats.withNoProfile),
            "loaded_percentage": String(format: "%.1f", newStats.loadedPercentage),
            "missing_percentage": String(format: "%.1f", newStats.missingPercentage)
        ])

        // Log each missing profile for debugging
        let missingProfiles = details.filter { $0.status == .missing }
        if !missingProfiles.isEmpty {
            AgoraLogger.shared.warning("profiles_missing", category: .profile, context: [
                "count": String(missingProfiles.count),
                "pubkeys": missingProfiles.prefix(10).map { String($0.pubkey.prefix(8)) }.joined(separator: ",")
            ])
        }
    }
}
