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
            return [AgoraConstants.EventKind.longForm]
        case .photos:
            // Include kind 1 to catch text notes with images (filtered client-side)
            return [AgoraConstants.EventKind.photo, AgoraConstants.EventKind.textNote]
        }
    }
}

public struct FeedView: View {
    @Environment(\.ndk) private var ndk
    @Environment(SettingsManager.self) private var settings

    @State private var feedService: FeedService?
    @State private var showingCompose = false
    @State private var showingNotifications = false
    @State private var showingSettings = false
    @State private var selectedContentType: FeedContentType = .notes
    @State private var navigationPath = NavigationPath()
    @State private var replyToPost: Post?
    @State private var zapPost: Post?
    @State private var showingAgoraSelector = false
    @State private var selectedRelayInfo: RelayInfo?
    @State private var scrollOffset: CGFloat = 0
    @State private var previousScrollOffset: CGFloat = 0
    @State private var isToolbarVisible = true
    @State private var selectedPhoto: Post?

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
                .navigationBarHidden(true)
                .sheet(isPresented: $showingAgoraSelector) {
                    AgoraSelectorSheet()
                }
                .sheet(isPresented: $showingCompose) {
                    ComposeView(replyTo: replyToPost)
                }
                .onChange(of: showingCompose) { _, isPresented in
                    if !isPresented {
                        replyToPost = nil
                    }
                }
                .sheet(item: $zapPost) { post in
                    ZapSheet(post: post)
                }
                .sheet(isPresented: $showingNotifications) {
                    NavigationStack {
                        NotificationsView()
                    }
                    .glassSheetBackground()
                }
                .sheet(isPresented: $showingSettings) {
                    NavigationStack {
                        SettingsView()
                    }
                    .glassSheetBackground()
                }
                .fullScreenCover(item: $selectedPhoto) { post in
                    PhotoDetailView(
                        ndk: ndk,
                        post: post,
                        onDismiss: { selectedPhoto = nil },
                        onReply: {
                            selectedPhoto = nil
                            replyToPost = post
                            showingCompose = true
                        },
                        onRepost: {
                            Task {
                                try? await InteractionService.repost(ndk: ndk, event: post.event)
                            }
                        },
                        onReact: {
                            Task {
                                try? await InteractionService.react(ndk: ndk, to: post.event)
                            }
                        },
                        onZap: {
                            selectedPhoto = nil
                            zapPost = post
                        },
                        onAuthorTap: {
                            selectedPhoto = nil
                            navigationPath.append(ProfileDestination(pubkey: post.event.pubkey))
                        }
                    )
                }
                .navigationDestination(for: ThreadDestination.self) { destination in
                    ThreadView(post: destination.post)
                }
                .navigationDestination(for: ArticleDestination.self) { destination in
                    ArticleView(event: destination.event)
                }
                .navigationDestination(for: ProfileDestination.self) { destination in
                    ProfileView(pubkey: destination.pubkey)
                }
        }
        .overlay(alignment: .bottomTrailing) {
            ComposeFAB {
                replyToPost = nil
                showingCompose = true
            }
            .padding(.trailing, 16)
            .padding(.bottom, 20)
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
        .onChange(of: settings.selectedRelay) { _, newRelay in
            Task {
                await loadFeed()
                await loadSelectedRelayInfo(relay: newRelay)
            }
        }
        .task(id: settings.selectedRelay) {
            await loadSelectedRelayInfo(relay: settings.selectedRelay)
        }
    }

    @ViewBuilder
    private func feedContainer(ndk: NDK) -> some View {
        feedContent(ndk: ndk)
            .overlay(alignment: .top) {
                FloatingTabBar(selection: $selectedContentType) { type in
                    type.rawValue
                }
                .opacity(isToolbarVisible ? 1 : 0)
                .offset(y: isToolbarVisible ? 0 : -20)
                .animation(.easeInOut(duration: 0.25), value: isToolbarVisible)
            }
            .overlay(alignment: .topTrailing) {
                HStack {
                    relaySelectorButton
                    HStack(spacing: 12) {
                        settingsButton
                        notificationsButton
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .opacity(isToolbarVisible ? 1 : 0)
                .animation(.easeInOut(duration: 0.25), value: isToolbarVisible)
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
        switch selectedContentType {
        case .photos:
            PhotosGridView(
                ndk: ndk,
                posts: posts,
                onPhotoTap: { post in
                    selectedPhoto = post
                },
                onAuthorTap: { pubkey in
                    navigationPath.append(ProfileDestination(pubkey: pubkey))
                }
            )
            .refreshable {
                await loadFeed()
            }

        case .articles:
            ArticleListView(
                ndk: ndk,
                posts: posts,
                onArticleTap: { post in
                    navigationPath.append(ArticleDestination(event: post.event))
                },
                onAuthorTap: { pubkey in
                    navigationPath.append(ProfileDestination(pubkey: pubkey))
                }
            )
            .refreshable {
                await loadFeed()
            }

        case .notes:
            ScrollView {
                LazyVStack(spacing: 0) {
                    Color.clear.frame(height: 52)

                    ForEach(posts) { post in
                        postRow(ndk: ndk, post: post)
                        Divider()
                            .padding(.leading, 68) // Indent to align with content (past avatar)
                    }
                }
                .background(
                    GeometryReader { geometry in
                        Color.clear.preference(
                            key: ScrollOffsetPreferenceKey.self,
                            value: geometry.frame(in: .named("scroll")).minY
                        )
                    }
                )
                .ndk(ndk)
                .onMentionTap { pubkey in
                    navigationPath.append(ProfileDestination(pubkey: pubkey))
                }
            }
            .coordinateSpace(name: "scroll")
            .onPreferenceChange(ScrollOffsetPreferenceKey.self) { value in
                handleScroll(offset: value)
            }
            .refreshable {
                await loadFeed()
            }
            .scrollContentBackground(.hidden)
            .background(Color(.systemBackground))
        }
    }

    @ViewBuilder
    private func postRow(ndk: NDK, post: Post) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            // Reply indicator if this is a reply
            NDKUIReplyIndicator(ndk: ndk, event: post.event)
                .onTap { replyToEvent in
                    navigationPath.append(ThreadDestination(post: Post(event: replyToEvent)))
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

            NDKUIEventView(
                ndk: ndk,
                event: post.event,
                style: .feed,
                showInteractions: false
            )
            .onEventTapped { event in
                // Navigate to ArticleView for long-form content, ThreadView for everything else
                if event.kind == AgoraConstants.EventKind.longForm {
                    navigationPath.append(ArticleDestination(event: event))
                } else {
                    navigationPath.append(ThreadDestination(post: post))
                }
            }
            .onAuthorTapped { pubkey in
                navigationPath.append(ProfileDestination(pubkey: pubkey))
            }

            EventInteractionBar(
                event: post.event,
                onReply: {
                    replyToPost = post
                    showingCompose = true
                },
                onRepost: {
                    Task {
                        try? await InteractionService.repost(ndk: ndk, event: post.event)
                    }
                },
                onReact: {
                    Task {
                        try? await InteractionService.react(ndk: ndk, to: post.event)
                    }
                },
                onZap: {
                    zapPost = post
                }
            )
            .padding(.horizontal, 16)
            .padding(.leading, 52) // Align with content (past avatar)
            .padding(.bottom, 4)
        }
    }

    private var relaySelectorButton: some View {
        Button {
            showingAgoraSelector = true
        } label: {
            RelayIconView(relayInfo: selectedRelayInfo)
                .frame(width: 24, height: 24)
        }
        .glassToolbarButton()
    }

    private var settingsButton: some View {
        Button {
            showingSettings = true
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 18))
        }
        .buttonStyle(.plain)
    }

    private var notificationsButton: some View {
        Button {
            showingNotifications = true
        } label: {
            Image(systemName: "bell")
                .font(.system(size: 18))
        }
        .buttonStyle(.plain)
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

    private func loadSelectedRelayInfo(relay: String?) async {
        guard let relay else {
            selectedRelayInfo = nil
            return
        }
        selectedRelayInfo = await RelayInfoService.shared.getInfo(for: relay)
    }

    private func handleScroll(offset: CGFloat) {
        let delta = offset - previousScrollOffset
        previousScrollOffset = offset

        // Show toolbar when at the top or scrolling up
        // Hide toolbar when scrolling down
        if offset >= -10 {
            // Near the top, always show
            withAnimation(.easeInOut(duration: 0.25)) {
                isToolbarVisible = true
            }
        } else if delta > 0 {
            // Scrolling up
            withAnimation(.easeInOut(duration: 0.25)) {
                isToolbarVisible = true
            }
        } else if delta < -5 {
            // Scrolling down (with threshold to avoid jitter)
            withAnimation(.easeInOut(duration: 0.25)) {
                isToolbarVisible = false
            }
        }
    }
}

// Navigation destinations
struct ThreadDestination: Hashable {
    let post: Post
}

struct ArticleDestination: Hashable {
    let event: NDKEvent

    func hash(into hasher: inout Hasher) {
        hasher.combine(event.id)
    }

    static func == (lhs: ArticleDestination, rhs: ArticleDestination) -> Bool {
        lhs.event.id == rhs.event.id
    }
}

struct ProfileDestination: Hashable {
    let pubkey: String
}

// Scroll offset tracking
struct ScrollOffsetPreferenceKey: PreferenceKey {
    nonisolated(unsafe) static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
