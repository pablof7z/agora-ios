import SwiftUI
@preconcurrency import NDKSwiftCore
import NDKSwiftUI

public enum FeedContentType: String, CaseIterable, Identifiable {
    case notes = "Notes"
    case articles = "Articles"
    case photos = "Photos"

    public var id: String { rawValue }

    var kinds: [Int] {
        switch self {
        case .notes:
            return [AgoraConstants.EventKind.textNote]
        case .articles:
            return [30023] // Long-form content
        case .photos:
            return [20] // Kind 20 for photos/media
        }
    }
}

public struct FeedView: View {
    @Environment(\.ndk) private var ndk
    @Environment(SettingsManager.self) private var settings

    @State private var feedService: FeedService?
    @State private var showingCompose = false
    @State private var selectedContentType: FeedContentType = .notes
    @State private var navigationPath = NavigationPath()

    public init() {}

    public var body: some View {
        if let ndk {
            content(ndk: ndk)
        } else {
            ProgressView()
        }
    }

    @ViewBuilder
    private func content(ndk: NDK) -> some View {
        NavigationStack(path: $navigationPath) {
            feedContainer(ndk: ndk)
                .toolbarTitleMenu {
                    communityMenuContent
                }
                .navigationTitle(currentCommunityName)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        composeButton
                    }
                }
                .sheet(isPresented: $showingCompose) {
                    ComposeView()
                }
                .navigationDestination(for: ThreadDestination.self) { destination in
                    ThreadView(post: destination.post)
                }
                .navigationDestination(for: ProfileDestination.self) { destination in
                    ProfileView(pubkey: destination.pubkey)
                }
        }
        .task {
            feedService = FeedService(ndk: ndk)
            await loadFeed()
        }
        .onChange(of: selectedContentType) { _, _ in
            Task {
                await loadFeed()
            }
        }
        .onChange(of: settings.selectedRelay) { _, _ in
            Task {
                await loadFeed()
            }
        }
    }

    @ViewBuilder
    private func feedContainer(ndk: NDK) -> some View {
        ZStack(alignment: .top) {
            feedContent(ndk: ndk)

            FloatingTabBar(selection: $selectedContentType) { type in
                type.rawValue
            }
        }
    }

    @ViewBuilder
    private func feedContent(ndk: NDK) -> some View {
        if let service = feedService {
            if service.posts.isEmpty {
                ContentUnavailableView(
                    "No posts yet",
                    systemImage: "text.bubble",
                    description: Text("Pull to refresh")
                )
            } else {
                feedScrollView(ndk: ndk, posts: service.posts)
            }
        }
    }

    @ViewBuilder
    private func feedScrollView(ndk: NDK, posts: [Post]) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                Color.clear.frame(height: 52)

                ForEach(posts) { post in
                    postRow(ndk: ndk, post: post)
                    Divider()
                }
            }
            .ndk(ndk)
            .onMentionTap { pubkey in
                navigationPath.append(ProfileDestination(pubkey: pubkey))
            }
        }
        .refreshable {
            await loadFeed()
        }
    }

    @ViewBuilder
    private func postRow(ndk: NDK, post: Post) -> some View {
        NDKUIEventView(
            ndk: ndk,
            event: post.event,
            style: .feed
        )
        .onEventTapped { _ in
            navigationPath.append(ThreadDestination(post: post))
        }
        .onAuthorTapped { pubkey in
            navigationPath.append(ProfileDestination(pubkey: pubkey))
        }
    }

    @ViewBuilder
    private var communityMenuContent: some View {
        ForEach(sortedCommunityKeys, id: \.self) { key in
            if let community = AgoraConstants.communityRelays[key] {
                Button {
                    settings.selectCommunity(key)
                } label: {
                    Label(community.name, systemImage: "antenna.radiowaves.left.and.right")
                }
            }
        }
    }

    private var sortedCommunityKeys: [String] {
        AgoraConstants.communityRelays.keys.sorted()
    }

    private var composeButton: some View {
        Button {
            showingCompose = true
        } label: {
            Image(systemName: "square.and.pencil")
        }
    }

    private var currentCommunityName: String {
        for (_, community) in AgoraConstants.communityRelays {
            if community.relay == settings.selectedRelay {
                return community.name
            }
        }
        return settings.selectedRelay?
            .replacingOccurrences(of: "wss://", with: "")
            .replacingOccurrences(of: "/", with: "") ?? "Agora"
    }

    private func loadFeed() async {
        await feedService?.loadFeed(
            relay: settings.selectedRelay,
            kinds: selectedContentType.kinds
        )
    }
}

// Navigation destinations
struct ThreadDestination: Hashable {
    let post: Post
}

struct ProfileDestination: Hashable {
    let pubkey: String
}
