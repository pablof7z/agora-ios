import Foundation

enum SatsConverter {
    private static let satsPerBTC: Double = 100_000_000.0

    static func satsToFiat(_ sats: Int64, btcRate: Double) -> Double {
        (Double(sats) / satsPerBTC) * btcRate
    }

    static func fiatToSats(_ fiat: Double, btcRate: Double) -> Int64 {
        guard btcRate > 0 else { return 0 }
        return Int64((fiat / btcRate) * satsPerBTC)
    }

    static func formatSats(_ sats: Int64, formatter: NumberFormatter? = nil) -> String {
        let fmt = formatter ?? {
            let f = NumberFormatter()
            f.numberStyle = .decimal
            return f
        }()
        return fmt.string(from: NSNumber(value: sats)) ?? "\(sats)"
    }

    static func formatFiat(_ value: Double, currencyCode: String, formatter: NumberFormatter? = nil) -> String {
        let fmt = formatter ?? {
            let f = NumberFormatter()
            f.numberStyle = .currency
            f.maximumFractionDigits = 2
            return f
        }()
        fmt.currencyCode = currencyCode
        return fmt.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
