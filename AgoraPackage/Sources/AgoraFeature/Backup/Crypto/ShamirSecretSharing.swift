import Foundation

/// Shamir Secret Sharing implementation over GF(2^8)
/// Compatible with shamirs-secret-sharing-ts library format
enum ShamirSecretSharing {

    // MARK: - Constants

    enum Constants {
        static let minThreshold = 2
        static let maxThreshold = 5
        static let minTotalShards = 3
        static let maxTotalShards = 10
    }

    // MARK: - GF(2^8) Arithmetic

    /// Irreducible polynomial for GF(2^8): x^8 + x^4 + x^3 + x + 1 = 0x11B
    /// Same as AES specification
    private static let irreduciblePolynomial: UInt16 = 0x11B

    /// Multiply two elements in GF(2^8)
    private static func gf256Multiply(_ a: UInt8, _ b: UInt8) -> UInt8 {
        var result: UInt16 = 0
        var tempA = UInt16(a)
        var tempB = UInt16(b)

        while tempB > 0 {
            if tempB & 1 != 0 {
                result ^= tempA
            }
            tempB >>= 1
            tempA <<= 1
            if tempA & 0x100 != 0 {
                tempA ^= irreduciblePolynomial
            }
        }

        return UInt8(result & 0xFF)
    }

    /// Compute multiplicative inverse in GF(2^8) using extended Euclidean algorithm
    private static func gf256Inverse(_ a: UInt8) -> UInt8 {
        guard a != 0 else { return 0 }

        // Use exponentiation: a^(-1) = a^(254) in GF(2^8)
        var result: UInt8 = a
        for _ in 0..<6 {
            result = gf256Multiply(result, result)
            result = gf256Multiply(result, a)
        }
        result = gf256Multiply(result, result)
        return result
    }

    /// Divide in GF(2^8): a / b = a * b^(-1)
    private static func gf256Divide(_ a: UInt8, _ b: UInt8) -> UInt8 {
        guard b != 0 else { fatalError("Division by zero in GF(2^8)") }
        return gf256Multiply(a, gf256Inverse(b))
    }

    // MARK: - Polynomial Operations

    /// Evaluate polynomial at point x using Horner's method
    private static func evaluatePolynomial(_ coefficients: [UInt8], at x: UInt8) -> UInt8 {
        var result: UInt8 = 0
        for coefficient in coefficients.reversed() {
            result = gf256Multiply(result, x) ^ coefficient
        }
        return result
    }

    /// Generate random polynomial with given secret as constant term
    private static func generatePolynomial(secret: UInt8, degree: Int) -> [UInt8] {
        var coefficients = [UInt8](repeating: 0, count: degree + 1)
        coefficients[0] = secret

        // Generate random non-zero coefficients for higher degree terms
        for i in 1...degree {
            var randomByte: UInt8 = 0
            repeat {
                randomByte = UInt8.random(in: 0...255)
            } while randomByte == 0
            coefficients[i] = randomByte
        }

        return coefficients
    }

    // MARK: - Lagrange Interpolation

    /// Compute Lagrange basis polynomial L_i(0)
    private static func lagrangeBasis(points: [(x: UInt8, y: UInt8)], i: Int) -> UInt8 {
        var numerator: UInt8 = 1
        var denominator: UInt8 = 1

        let xi = points[i].x

        for j in 0..<points.count where j != i {
            let xj = points[j].x
            // L_i(0) = product of (0 - xj) / (xi - xj) = product of xj / (xi ^ xj)
            numerator = gf256Multiply(numerator, xj)
            denominator = gf256Multiply(denominator, xi ^ xj)
        }

        return gf256Divide(numerator, denominator)
    }

    /// Interpolate to find secret (constant term) using Lagrange interpolation
    private static func interpolate(points: [(x: UInt8, y: UInt8)]) -> UInt8 {
        var secret: UInt8 = 0

        for i in 0..<points.count {
            let basis = lagrangeBasis(points: points, i: i)
            secret ^= gf256Multiply(points[i].y, basis)
        }

        return secret
    }

    // MARK: - Public API

    /// Split a secret into shares
    /// - Parameters:
    ///   - secret: The secret data to split (typically a 32-byte private key)
    ///   - threshold: Minimum number of shares needed to reconstruct (k)
    ///   - totalShards: Total number of shares to generate (n)
    /// - Returns: Array of share data, each prefixed with its x-coordinate
    static func split(secret: Data, threshold: Int, totalShards: Int) throws -> [Data] {
        guard threshold >= Constants.minThreshold, threshold <= Constants.maxThreshold else {
            throw BackupError(code: .invalidThreshold, message: "Threshold must be between \(Constants.minThreshold) and \(Constants.maxThreshold)")
        }

        guard totalShards >= Constants.minTotalShards, totalShards <= Constants.maxTotalShards else {
            throw BackupError(code: .invalidShardCount, message: "Total shards must be between \(Constants.minTotalShards) and \(Constants.maxTotalShards)")
        }

        guard threshold <= totalShards else {
            throw BackupError(code: .invalidThreshold, message: "Threshold cannot be greater than total shards")
        }

        // Initialize shares array - each share has 1 byte for x-coordinate + secret.count bytes
        var shares = [[UInt8]](repeating: [UInt8](repeating: 0, count: secret.count + 1), count: totalShards)

        // Set x-coordinates (1, 2, 3, ... n) - never 0 as that would reveal the secret
        for i in 0..<totalShards {
            shares[i][0] = UInt8(i + 1)
        }

        // For each byte of the secret, create a polynomial and evaluate at each x
        for byteIndex in 0..<secret.count {
            let secretByte = secret[byteIndex]
            let polynomial = generatePolynomial(secret: secretByte, degree: threshold - 1)

            for shareIndex in 0..<totalShards {
                let x = shares[shareIndex][0]
                shares[shareIndex][byteIndex + 1] = evaluatePolynomial(polynomial, at: x)
            }
        }

        return shares.map { Data($0) }
    }

    /// Combine shares to reconstruct the secret
    /// - Parameter shares: Array of share data (each prefixed with x-coordinate)
    /// - Returns: The reconstructed secret
    static func combine(shares: [Data]) throws -> Data {
        guard !shares.isEmpty else {
            throw BackupError(code: .insufficientShards, message: "No shares provided")
        }

        // All shares must have the same length
        let shareLength = shares[0].count
        guard shares.allSatisfy({ $0.count == shareLength }) else {
            throw BackupError(code: .shamirJoinFailed, message: "All shares must have the same length")
        }

        guard shareLength > 1 else {
            throw BackupError(code: .shamirJoinFailed, message: "Invalid share format")
        }

        let secretLength = shareLength - 1
        var secret = [UInt8](repeating: 0, count: secretLength)

        // For each byte position, reconstruct using Lagrange interpolation
        for byteIndex in 0..<secretLength {
            var points: [(x: UInt8, y: UInt8)] = []

            for share in shares {
                let x = share[0]
                let y = share[byteIndex + 1]
                points.append((x: x, y: y))
            }

            secret[byteIndex] = interpolate(points: points)
        }

        return Data(secret)
    }
}
