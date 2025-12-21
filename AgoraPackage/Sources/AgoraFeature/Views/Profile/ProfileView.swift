import SwiftUI
import NDKSwiftCore
import NDKSwiftUI

struct ProfileThreadDestination: Hashable {
    let post: Post
}

public struct ProfileView: View {
    @Environment(\.ndk) private var ndk

    let pubkey: String?

    @State private var currentUserPubkey: String?
    @State private var feedService: FeedService?
    @State private var showEditProfile = false
    @State private var showSettings = false

    private var displayPubkey: String {
        pubkey ?? currentUserPubkey ?? ""
    }

    private var isOwnProfile: Bool {
        pubkey == nil || pubkey == currentUserPubkey
    }

    public init(pubkey: String? = nil) {
        self.pubkey = pubkey
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if !displayPubkey.isEmpty, let ndk {
                    // Profile header
                    VStack(spacing: 12) {
                        NDKUIProfilePicture(ndk: ndk, pubkey: displayPubkey, size: 100)

                        NDKUIDisplayName(ndk: ndk, pubkey: displayPubkey, fallbackStyle: .npub)
                            .font(.title2)
                            .fontWeight(.bold)
                    }
                    .padding()

                    if isOwnProfile {
                        Button {
                            showEditProfile = true
                        } label: {
                            Text("Edit Profile")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .padding(.horizontal)
                    }

                    Divider()

                    // User's posts
                    if let posts = feedService?.posts, !posts.isEmpty {
                        LazyVStack(spacing: 0) {
                            ForEach(posts) { post in
                                NDKUIEventView(
                                    ndk: ndk,
                                    event: post.event,
                                    style: .feed,
                                    showAuthor: false
                                )

                                Divider()
                                    .padding(.leading, 16)
                            }
                        }
                        .ndk(ndk)
                    } else {
                        Text("No posts yet")
                            .foregroundStyle(.secondary)
                            .padding()
                    }
                }
            }
        }
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isOwnProfile {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
        }
        .sheet(isPresented: $showEditProfile) {
            NavigationStack {
                EditProfileView()
            }
        }
        .sheet(isPresented: $showSettings) {
            NavigationStack {
                SettingsView()
            }
        }
        .task {
            await loadProfile()
        }
    }

    private func loadProfile() async {
        guard let ndk else { return }

        // Get current user's pubkey if not viewing someone else's profile
        if pubkey == nil {
            if let signer = ndk.signer,
               let signerPubkey = try? await signer.pubkey {
                currentUserPubkey = signerPubkey
            }
        }

        guard !displayPubkey.isEmpty else {
            return
        }

        feedService = FeedService(ndk: ndk)
        await feedService?.loadFeed(authors: [displayPubkey], limit: 30)
    }
}
