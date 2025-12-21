import SwiftUI

public struct FeedView: View {
    @Environment(NostrManager.self) private var nostrManager

    public init() {}

    public var body: some View {
        NavigationStack {
            Text("Feed coming soon...")
                .navigationTitle("Agora")
        }
    }
}
