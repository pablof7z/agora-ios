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
    @State private var showingAgoraSelector = false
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
            VStack(spacing: 0) {
                // Content type picker
                Picker("Content", selection: $selectedContentType) {
                    ForEach(FeedContentType.allCases) { type in
                        Text(type.rawValue).tag(type)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                Divider()

                // Feed content
                if let service = feedService {
                    if service.posts.isEmpty {
                        ContentUnavailableView(
                            "No posts yet",
                            systemImage: "text.bubble",
                            description: Text("Pull to refresh")
                        )
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(service.posts) { post in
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
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    AgoraHeader(relayURL: settings.selectedRelay) {
                        showingAgoraSelector = true
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingCompose = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                }
            }
            .sheet(isPresented: $showingCompose) {
                ComposeView()
            }
            .sheet(isPresented: $showingAgoraSelector) {
                AgoraSelectorSheet()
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
