import Foundation
import Testing
@testable import AgoraFeature

@Suite("Shamir Secret Sharing Tests")
struct ShamirSecretSharingTests {

    // MARK: - Basic Split and Combine

    @Test("Split and combine recovers original secret")
    func testBasicSplitAndCombine() throws {
        let secret = Data([0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08])

        let shares = try ShamirSecretSharing.split(secret: secret, threshold: 2, totalShards: 3)

        #expect(shares.count == 3)

        // Combine with exactly threshold shares
        let recovered = try ShamirSecretSharing.combine(shares: Array(shares.prefix(2)))

        #expect(recovered == secret)
    }

    @Test("Split and combine works with 32-byte secret (private key size)")
    func testPrivateKeySize() throws {
        // Simulate a 32-byte private key
        var secret = Data(count: 32)
        for i in 0..<32 {
            secret[i] = UInt8(i)
        }

        let shares = try ShamirSecretSharing.split(secret: secret, threshold: 3, totalShards: 5)

        #expect(shares.count == 5)

        // Combine with threshold shares
        let recovered = try ShamirSecretSharing.combine(shares: Array(shares.prefix(3)))

        #expect(recovered == secret)
    }

    @Test("Any combination of threshold shares works")
    func testDifferentShareCombinations() throws {
        let secret = Data([0xDE, 0xAD, 0xBE, 0xEF])

        let shares = try ShamirSecretSharing.split(secret: secret, threshold: 2, totalShards: 4)

        // Try different combinations
        let combinations: [[Int]] = [
            [0, 1],
            [0, 2],
            [0, 3],
            [1, 2],
            [1, 3],
            [2, 3],
        ]

        for combo in combinations {
            let selectedShares = combo.map { shares[$0] }
            let recovered = try ShamirSecretSharing.combine(shares: selectedShares)
            #expect(recovered == secret, "Failed for combination \(combo)")
        }
    }

    @Test("More than threshold shares also works")
    func testMoreThanThresholdShares() throws {
        let secret = Data([0x42, 0x42, 0x42, 0x42])

        let shares = try ShamirSecretSharing.split(secret: secret, threshold: 2, totalShards: 5)

        // Use all 5 shares
        let recovered = try ShamirSecretSharing.combine(shares: shares)

        #expect(recovered == secret)
    }

    // MARK: - Edge Cases

    @Test("Single byte secret works")
    func testSingleByteSecret() throws {
        let secret = Data([0xFF])

        let shares = try ShamirSecretSharing.split(secret: secret, threshold: 2, totalShards: 3)
        let recovered = try ShamirSecretSharing.combine(shares: Array(shares.prefix(2)))

        #expect(recovered == secret)
    }

    @Test("Zero bytes in secret are preserved")
    func testZeroBytes() throws {
        let secret = Data([0x00, 0x00, 0x00, 0x00])

        let shares = try ShamirSecretSharing.split(secret: secret, threshold: 2, totalShards: 3)
        let recovered = try ShamirSecretSharing.combine(shares: Array(shares.prefix(2)))

        #expect(recovered == secret)
    }

    @Test("Mixed zero and non-zero bytes work")
    func testMixedBytes() throws {
        let secret = Data([0x00, 0xFF, 0x00, 0xFF, 0x00])

        let shares = try ShamirSecretSharing.split(secret: secret, threshold: 3, totalShards: 5)
        let recovered = try ShamirSecretSharing.combine(shares: Array(shares.prefix(3)))

        #expect(recovered == secret)
    }

    // MARK: - Configuration Validation

    @Test("Invalid threshold throws error")
    func testInvalidThreshold() throws {
        let secret = Data([0x01, 0x02, 0x03, 0x04])

        // Threshold too low
        #expect(throws: BackupError.self) {
            _ = try ShamirSecretSharing.split(secret: secret, threshold: 1, totalShards: 3)
        }

        // Threshold too high
        #expect(throws: BackupError.self) {
            _ = try ShamirSecretSharing.split(secret: secret, threshold: 6, totalShards: 10)
        }
    }

    @Test("Invalid shard count throws error")
    func testInvalidShardCount() throws {
        let secret = Data([0x01, 0x02, 0x03, 0x04])

        // Too few shards
        #expect(throws: BackupError.self) {
            _ = try ShamirSecretSharing.split(secret: secret, threshold: 2, totalShards: 2)
        }

        // Too many shards
        #expect(throws: BackupError.self) {
            _ = try ShamirSecretSharing.split(secret: secret, threshold: 2, totalShards: 11)
        }
    }

    @Test("Threshold greater than total throws error")
    func testThresholdGreaterThanTotal() throws {
        let secret = Data([0x01, 0x02, 0x03, 0x04])

        #expect(throws: BackupError.self) {
            _ = try ShamirSecretSharing.split(secret: secret, threshold: 4, totalShards: 3)
        }
    }

    @Test("Empty shares array throws error")
    func testEmptySharesArray() throws {
        #expect(throws: BackupError.self) {
            _ = try ShamirSecretSharing.combine(shares: [])
        }
    }

    // MARK: - Share Format

    @Test("Shares have correct format")
    func testShareFormat() throws {
        let secret = Data([0x01, 0x02, 0x03, 0x04])

        let shares = try ShamirSecretSharing.split(secret: secret, threshold: 2, totalShards: 3)

        for (index, share) in shares.enumerated() {
            // Each share should be secret.count + 1 bytes (x-coordinate prefix)
            #expect(share.count == secret.count + 1)

            // First byte is x-coordinate (1-indexed)
            #expect(share[0] == UInt8(index + 1))
        }
    }

    @Test("Different secrets produce different shares")
    func testDifferentSecrets() throws {
        let secret1 = Data([0x01, 0x02, 0x03, 0x04])
        let secret2 = Data([0x05, 0x06, 0x07, 0x08])

        let shares1 = try ShamirSecretSharing.split(secret: secret1, threshold: 2, totalShards: 3)
        let shares2 = try ShamirSecretSharing.split(secret: secret2, threshold: 2, totalShards: 3)

        // Shares should be different (ignoring x-coordinate)
        for i in 0..<3 {
            let data1 = shares1[i].dropFirst()
            let data2 = shares2[i].dropFirst()
            #expect(data1 != data2)
        }
    }

    // MARK: - Randomness

    @Test("Same secret produces different shares each time")
    func testRandomness() throws {
        let secret = Data([0x01, 0x02, 0x03, 0x04])

        let shares1 = try ShamirSecretSharing.split(secret: secret, threshold: 2, totalShards: 3)
        let shares2 = try ShamirSecretSharing.split(secret: secret, threshold: 2, totalShards: 3)

        // At least one share should be different (statistically almost certain)
        var allSame = true
        for i in 0..<3 {
            if shares1[i] != shares2[i] {
                allSame = false
                break
            }
        }

        #expect(!allSame, "Shares should be randomized")
    }

    // MARK: - All Valid Configurations

    @Test("All valid threshold/shard combinations work")
    func testAllValidConfigurations() throws {
        let secret = Data([0xAB, 0xCD, 0xEF, 0x12])

        for threshold in 2...5 {
            for totalShards in max(3, threshold)...10 {
                let shares = try ShamirSecretSharing.split(
                    secret: secret,
                    threshold: threshold,
                    totalShards: totalShards
                )

                let recovered = try ShamirSecretSharing.combine(
                    shares: Array(shares.prefix(threshold))
                )

                #expect(recovered == secret, "Failed for \(threshold)-of-\(totalShards)")
            }
        }
    }
}
