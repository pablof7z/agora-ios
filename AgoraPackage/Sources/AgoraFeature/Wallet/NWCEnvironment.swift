import SwiftUI

/// Environment key for passing pending NWC connection URIs from deep links
public struct PendingNWCUriKey: EnvironmentKey {
    public static let defaultValue: Binding<String?> = .constant(nil)
}

public extension EnvironmentValues {
    var pendingNWCUri: Binding<String?> {
        get { self[PendingNWCUriKey.self] }
        set { self[PendingNWCUriKey.self] = newValue }
    }
}
