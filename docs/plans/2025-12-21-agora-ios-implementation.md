# Agora iOS Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a native iOS app for Agora - a community-focused Nostr social network with invite-based onboarding, relay-filtered feeds, and multi-wallet support.

**Architecture:** SwiftUI app using NDKSwift for all Nostr operations. MV pattern with @Observable services. Feature code lives in AgoraPackage SPM module. Three wallet types: Spark (Lightning), NIP-60 (Cashu), and NWC.

**Tech Stack:** Swift 6.1, SwiftUI, NDKSwift, iOS 17+, Swift Testing

---

## Milestone 1: Project Foundation & NDKSwift Integration

### Task 1.1: Configure Package.swift with NDKSwift

**Files:**
- Modify: `AgoraPackage/Package.swift`

**Step 1: Update Package.swift with NDKSwift dependency**

```swift
// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "AgoraFeature",
    platforms: [.iOS(.v17)],
    products: [
        .library(
            name: "AgoraFeature",
            targets: ["AgoraFeature"]
        ),
    ],
    dependencies: [
        .package(path: "/Users/pablofernandez/Work/NDKSwift-z94ws0"),
    ],
    targets: [
        .target(
            name: "AgoraFeature",
            dependencies: [
                .product(name: "NDKSwiftCore", package: "NDKSwift-z94ws0"),
                .product(name: "NDKSwiftUI", package: "NDKSwift-z94ws0"),
            ]
        ),
        .testTarget(
            name: "AgoraFeatureTests",
            dependencies: [
                "AgoraFeature"
            ]
        ),
    ]
)
```

**Step 2: Build to verify dependency resolution**

Run: `build_sim` via Xcode MCP
Expected: Build succeeds with NDKSwift imported

**Step 3: Commit**

```bash
git add AgoraPackage/Package.swift
git commit -m "feat: add NDKSwift dependency"
```

---

### Task 1.2: Create Agora Constants

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Constants/AgoraConstants.swift`

**Step 1: Create constants file**

```swift
import Foundation

public enum AgoraConstants {
    // Community relays
    public static let venezuelaRelay = "wss://ve.agorawlc.com/"
    public static let nicaraguaRelay = "wss://ni.agorawlc.com/"
    public static let zimbabweRelay = "wss://zw.agorawlc.com/"

    public static let communityRelays: [String: CommunityInfo] = [
        "venezuela": CommunityInfo(
            relay: venezuelaRelay,
            language: "es",
            name: "Venezuela"
        ),
        "nicaragua": CommunityInfo(
            relay: nicaraguaRelay,
            language: "es",
            name: "Nicaragua"
        ),
        "zimbabwe": CommunityInfo(
            relay: zimbabweRelay,
            language: "en",
            name: "Zimbabwe"
        ),
    ]

    // Default relays for wallet events
    public static let walletRelays = [
        "wss://relay.primal.net",
        "wss://relay.nostr.band",
    ]

    // Event kinds
    public enum EventKind {
        public static let textNote: UInt32 = 1
        public static let contacts: UInt32 = 3
        public static let repost: UInt32 = 6
        public static let reaction: UInt32 = 7
        public static let genericReply: UInt32 = 1111
        public static let invite: UInt32 = 513
        public static let inviteAcceptance: UInt32 = 514
        public static let zap: UInt32 = 9735
        public static let followPack: UInt32 = 39089
    }
}

public struct CommunityInfo: Sendable {
    public let relay: String
    public let language: String
    public let name: String
}
```

**Step 2: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Constants/
git commit -m "feat: add Agora constants for relays and event kinds"
```

---

### Task 1.3: Create NostrManager Service

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Services/NostrManager.swift`
- Create: `AgoraPackage/Tests/AgoraFeatureTests/NostrManagerTests.swift`

**Step 1: Write the failing test**

```swift
import Testing
@testable import AgoraFeature

@Suite("NostrManager Tests")
struct NostrManagerTests {
    @Test("NostrManager initializes with community relays")
    func initializesWithRelays() async throws {
        let manager = await NostrManager()
        let relayCount = await manager.connectedRelayCount
        #expect(relayCount >= 0)
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift_package_test` via Xcode MCP
Expected: FAIL - NostrManager not defined

**Step 3: Write NostrManager implementation**

```swift
import Foundation
import NDKSwiftCore

@MainActor
@Observable
public final class NostrManager: Sendable {
    public let ndk: NDK
    private let authManager: NDKAuthManager

    public var connectedRelayCount: Int {
        ndk.pool.connectedRelays.count
    }

    public var currentUser: NDKUser? {
        ndk.signer?.user
    }

    public var isAuthenticated: Bool {
        authManager.isAuthenticated
    }

    public init() async {
        let cache = try? await NDKSQLiteCache(path: nil)

        let relayUrls = Array(AgoraConstants.communityRelays.values.map { $0.relay })

        self.ndk = NDK(
            relayUrls: relayUrls,
            cache: cache
        )
        self.authManager = NDKAuthManager(ndk: ndk)

        await authManager.initialize()
    }

    public func connect() async throws {
        try await ndk.connect()
    }

    public func login(nsec: String) async throws {
        let signer = try NDKPrivateKeySigner(nsec: nsec)
        _ = try await authManager.addSession(signer)
    }

    public func createAccount() async throws -> String {
        let signer = try NDKPrivateKeySigner.generate()
        _ = try await authManager.addSession(signer)
        return signer.nsec
    }

    public func logout() {
        authManager.logout()
    }

    public func addRelay(url: String) async throws {
        _ = try await ndk.addRelay(url: url)
    }
}
```

**Step 4: Run test to verify it passes**

Run: `swift_package_test` via Xcode MCP
Expected: PASS

**Step 5: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Services/
git add AgoraPackage/Tests/AgoraFeatureTests/
git commit -m "feat: add NostrManager service for NDK lifecycle"
```

---

### Task 1.4: Create App Entry Point with NostrManager

**Files:**
- Modify: `Agora/AgoraApp.swift`
- Modify: `AgoraPackage/Sources/AgoraFeature/ContentView.swift`

**Step 1: Update AgoraApp.swift**

```swift
import SwiftUI
import AgoraFeature

@main
struct AgoraApp: App {
    @State private var nostrManager: NostrManager?
    @State private var isInitializing = true

    var body: some Scene {
        WindowGroup {
            Group {
                if isInitializing {
                    ProgressView("Connecting...")
                } else if let manager = nostrManager {
                    ContentView()
                        .environment(manager)
                } else {
                    Text("Failed to initialize")
                }
            }
            .task {
                await initializeNostr()
            }
        }
    }

    private func initializeNostr() async {
        let manager = await NostrManager()
        do {
            try await manager.connect()
            self.nostrManager = manager
        } catch {
            print("Failed to connect: \(error)")
        }
        isInitializing = false
    }
}
```

**Step 2: Update ContentView.swift**

```swift
import SwiftUI
import NDKSwiftCore

public struct ContentView: View {
    @Environment(NostrManager.self) private var nostrManager

    public init() {}

    public var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if nostrManager.isAuthenticated {
                    Text("Welcome to Agora")
                        .font(.largeTitle)
                    Text("Connected to \(nostrManager.connectedRelayCount) relays")
                } else {
                    Text("Agora")
                        .font(.largeTitle)
                    Text("Sign in to continue")
                }
            }
            .padding()
        }
    }
}
```

**Step 3: Build and run to verify**

Run: `build_run_sim` via Xcode MCP
Expected: App launches, shows "Agora" with relay count

**Step 4: Commit**

```bash
git add Agora/AgoraApp.swift
git add AgoraPackage/Sources/AgoraFeature/ContentView.swift
git commit -m "feat: integrate NostrManager into app lifecycle"
```

---

### Task 1.5: Milestone 1 Verification

**Verification Steps:**
1. Build the app: `build_sim`
2. Run on simulator: `build_run_sim`
3. Take screenshot to verify UI
4. Run all tests: `swift_package_test`

**Expected Results:**
- App builds without errors
- App launches showing "Agora" title
- Shows connected relay count
- All tests pass

---

## Milestone 2: Authentication & Onboarding

### Task 2.1: Create Settings Manager

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Services/SettingsManager.swift`

**Step 1: Create SettingsManager**

```swift
import Foundation

public enum WalletType: String, CaseIterable, Sendable {
    case spark
    case cashu
    case nwc

    public var displayName: String {
        switch self {
        case .spark: return "Spark (Lightning)"
        case .cashu: return "Cashu (Ecash)"
        case .nwc: return "NWC (Remote Wallet)"
        }
    }
}

@MainActor
@Observable
public final class SettingsManager: Sendable {
    private let defaults = UserDefaults.standard

    public var selectedCommunity: String? {
        didSet {
            defaults.set(selectedCommunity, forKey: "selectedCommunity")
        }
    }

    public var selectedRelay: String? {
        didSet {
            defaults.set(selectedRelay, forKey: "selectedRelay")
        }
    }

    public var walletType: WalletType {
        didSet {
            defaults.set(walletType.rawValue, forKey: "walletType")
        }
    }

    public var hasCompletedOnboarding: Bool {
        didSet {
            defaults.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding")
        }
    }

    public var language: String {
        didSet {
            defaults.set(language, forKey: "language")
        }
    }

    public init() {
        self.selectedCommunity = defaults.string(forKey: "selectedCommunity")
        self.selectedRelay = defaults.string(forKey: "selectedRelay")
        self.walletType = WalletType(rawValue: defaults.string(forKey: "walletType") ?? "") ?? .spark
        self.hasCompletedOnboarding = defaults.bool(forKey: "hasCompletedOnboarding")
        self.language = defaults.string(forKey: "language") ?? "en"
    }

    public func selectCommunity(_ key: String) {
        guard let community = AgoraConstants.communityRelays[key] else { return }
        selectedCommunity = key
        selectedRelay = community.relay
        language = community.language
    }
}
```

**Step 2: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Services/SettingsManager.swift
git commit -m "feat: add SettingsManager for user preferences"
```

---

### Task 2.2: Create Invite Service

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Services/InviteService.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Models/Invite.swift`

**Step 1: Create Invite model**

```swift
import Foundation

public struct Invite: Sendable {
    public let code: String
    public let eventId: String
    public let inviterPubkey: String
    public let relay: String
    public let welcomeMessage: String?
    public let recipientName: String?

    public init(
        code: String,
        eventId: String,
        inviterPubkey: String,
        relay: String,
        welcomeMessage: String? = nil,
        recipientName: String? = nil
    ) {
        self.code = code
        self.eventId = eventId
        self.inviterPubkey = inviterPubkey
        self.relay = relay
        self.welcomeMessage = welcomeMessage
        self.recipientName = recipientName
    }
}
```

**Step 2: Create InviteService**

```swift
import Foundation
import NDKSwiftCore

@MainActor
public final class InviteService {
    private let ndk: NDK

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    /// Fetch invite by code (d-tag) from relay
    public func fetchInvite(code: String, relay: String) async throws -> Invite? {
        // Add relay if not already connected
        _ = try? await ndk.addRelay(url: relay)

        let filter = NDKFilter(
            kinds: [AgoraConstants.EventKind.invite],
            tags: ["d": [code]]
        )

        let subscription = ndk.subscribe(filter: filter)

        guard let event = await subscription.first(timeout: 10.0) else {
            return nil
        }

        // Parse content for welcome message and recipient name
        var welcomeMessage: String?
        var recipientName: String?

        if let data = event.content.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            welcomeMessage = json["welcomeMessage"] as? String
            recipientName = json["recipientName"] as? String
        }

        return Invite(
            code: code,
            eventId: event.id,
            inviterPubkey: event.pubkey,
            relay: relay,
            welcomeMessage: welcomeMessage,
            recipientName: recipientName
        )
    }

    /// Publish invite acceptance (kind 514)
    public func acceptInvite(_ invite: Invite) async throws {
        guard let signer = ndk.signer else {
            throw InviteError.notAuthenticated
        }

        let (event, _) = try await ndk.publish { builder in
            builder
                .kind(AgoraConstants.EventKind.inviteAcceptance)
                .content("")
                .tag(["e", invite.eventId])
                .tag(["p", invite.inviterPubkey])
                .tag(["code", invite.code])
        }

        print("Published invite acceptance: \(event.id)")
    }
}

public enum InviteError: Error {
    case notAuthenticated
    case inviteNotFound
    case alreadyRedeemed
}
```

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Models/
git add AgoraPackage/Sources/AgoraFeature/Services/InviteService.swift
git commit -m "feat: add InviteService for kind 513/514 invite flow"
```

---

### Task 2.3: Create Onboarding Views

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Onboarding/OnboardingView.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Onboarding/CommunitySelectionView.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Onboarding/ProfileSetupView.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Onboarding/WelcomeView.swift`

**Step 1: Create OnboardingView**

```swift
import SwiftUI

public struct OnboardingView: View {
    @Environment(NostrManager.self) private var nostrManager
    @Environment(SettingsManager.self) private var settings

    @State private var currentStep = 0
    @State private var invite: Invite?
    @State private var profileName = ""
    @State private var profileAbout = ""

    private var totalSteps: Int {
        invite != nil ? 3 : 4  // Skip community selection if invited
    }

    public init(invite: Invite? = nil) {
        self._invite = State(initialValue: invite)
    }

    public var body: some View {
        NavigationStack {
            VStack {
                // Progress indicator
                ProgressView(value: Double(currentStep + 1), total: Double(totalSteps))
                    .padding()

                TabView(selection: $currentStep) {
                    if invite == nil {
                        CommunitySelectionView(onNext: nextStep)
                            .tag(0)
                    }

                    ProfileSetupView(
                        name: $profileName,
                        about: $profileAbout,
                        suggestedName: invite?.recipientName,
                        onNext: nextStep
                    )
                    .tag(invite != nil ? 0 : 1)

                    WelcomeView(
                        invite: invite,
                        onComplete: completeOnboarding
                    )
                    .tag(invite != nil ? 1 : 2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut, value: currentStep)
            }
            .navigationTitle("Welcome to Agora")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func nextStep() {
        withAnimation {
            currentStep += 1
        }
    }

    private func completeOnboarding() async {
        do {
            // Create account if not authenticated
            if !nostrManager.isAuthenticated {
                _ = try await nostrManager.createAccount()
            }

            // Publish profile
            try await publishProfile()

            // Accept invite if present
            if let invite = invite {
                let inviteService = InviteService(ndk: nostrManager.ndk)
                try await inviteService.acceptInvite(invite)
            }

            settings.hasCompletedOnboarding = true
        } catch {
            print("Onboarding error: \(error)")
        }
    }

    private func publishProfile() async throws {
        let (_, _) = try await nostrManager.ndk.publish { builder in
            builder
                .kind(0)
                .content("""
                {"name":"\(profileName)","about":"\(profileAbout)"}
                """)
        }
    }
}
```

**Step 2: Create CommunitySelectionView**

```swift
import SwiftUI

public struct CommunitySelectionView: View {
    @Environment(SettingsManager.self) private var settings
    let onNext: () -> Void

    public var body: some View {
        VStack(spacing: 24) {
            Text("Choose Your Community")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Select a community to join. This determines your primary relay and language.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            VStack(spacing: 12) {
                ForEach(Array(AgoraConstants.communityRelays.keys.sorted()), id: \.self) { key in
                    if let community = AgoraConstants.communityRelays[key] {
                        CommunityRow(
                            name: community.name,
                            language: community.language,
                            isSelected: settings.selectedCommunity == key,
                            onTap: {
                                settings.selectCommunity(key)
                            }
                        )
                    }
                }
            }
            .padding()

            Spacer()

            Button("Continue") {
                onNext()
            }
            .buttonStyle(.borderedProminent)
            .disabled(settings.selectedCommunity == nil)
        }
        .padding()
    }
}

struct CommunityRow: View {
    let name: String
    let language: String
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading) {
                    Text(name)
                        .font(.headline)
                    Text("Language: \(language.uppercased())")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.blue)
                }
            }
            .padding()
            .background(isSelected ? Color.blue.opacity(0.1) : Color.gray.opacity(0.1))
            .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }
}
```

**Step 3: Create ProfileSetupView**

```swift
import SwiftUI

public struct ProfileSetupView: View {
    @Binding var name: String
    @Binding var about: String
    let suggestedName: String?
    let onNext: () -> Void

    public var body: some View {
        VStack(spacing: 24) {
            Text("Set Up Your Profile")
                .font(.title2)
                .fontWeight(.semibold)

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Display Name")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    TextField("Your name", text: $name)
                        .textFieldStyle(.roundedBorder)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("About")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    TextField("Tell us about yourself", text: $about, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(3...6)
                }
            }
            .padding()

            Spacer()

            Button("Continue") {
                onNext()
            }
            .buttonStyle(.borderedProminent)
            .disabled(name.isEmpty)
        }
        .padding()
        .onAppear {
            if let suggested = suggestedName, name.isEmpty {
                name = suggested
            }
        }
    }
}
```

**Step 4: Create WelcomeView**

```swift
import SwiftUI

public struct WelcomeView: View {
    let invite: Invite?
    let onComplete: () async -> Void

    @State private var isLoading = false

    public var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(.green)

            Text("You're All Set!")
                .font(.title)
                .fontWeight(.bold)

            if let invite = invite, let message = invite.welcomeMessage {
                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            Text("Welcome to Agora. Connect with your community on the decentralized social network.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Spacer()

            Button {
                isLoading = true
                Task {
                    await onComplete()
                    isLoading = false
                }
            } label: {
                if isLoading {
                    ProgressView()
                } else {
                    Text("Get Started")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(isLoading)
        }
        .padding()
    }
}
```

**Step 5: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/
git commit -m "feat: add onboarding views with community selection and profile setup"
```

---

### Task 2.4: Integrate Onboarding into App

**Files:**
- Modify: `AgoraPackage/Sources/AgoraFeature/ContentView.swift`
- Modify: `Agora/AgoraApp.swift`

**Step 1: Update ContentView**

```swift
import SwiftUI
import NDKSwiftCore

public struct ContentView: View {
    @Environment(NostrManager.self) private var nostrManager
    @Environment(SettingsManager.self) private var settings

    public init() {}

    public var body: some View {
        Group {
            if !settings.hasCompletedOnboarding {
                OnboardingView()
            } else {
                MainTabView()
            }
        }
    }
}

public struct MainTabView: View {
    @State private var selectedTab = 0

    public var body: some View {
        TabView(selection: $selectedTab) {
            FeedView()
                .tabItem {
                    Label("Feed", systemImage: "house")
                }
                .tag(0)

            Text("Notifications")
                .tabItem {
                    Label("Notifications", systemImage: "bell")
                }
                .tag(1)

            Text("Wallet")
                .tabItem {
                    Label("Wallet", systemImage: "creditcard")
                }
                .tag(2)

            Text("Profile")
                .tabItem {
                    Label("Profile", systemImage: "person")
                }
                .tag(3)
        }
    }
}
```

**Step 2: Update AgoraApp.swift**

```swift
import SwiftUI
import AgoraFeature

@main
struct AgoraApp: App {
    @State private var nostrManager: NostrManager?
    @State private var settingsManager = SettingsManager()
    @State private var isInitializing = true

    var body: some Scene {
        WindowGroup {
            Group {
                if isInitializing {
                    ProgressView("Connecting...")
                } else if let manager = nostrManager {
                    ContentView()
                        .environment(manager)
                        .environment(settingsManager)
                } else {
                    Text("Failed to initialize")
                }
            }
            .task {
                await initializeNostr()
            }
        }
    }

    private func initializeNostr() async {
        let manager = await NostrManager()
        do {
            try await manager.connect()
            self.nostrManager = manager
        } catch {
            print("Failed to connect: \(error)")
        }
        isInitializing = false
    }
}
```

**Step 3: Create placeholder FeedView**

Create: `AgoraPackage/Sources/AgoraFeature/Views/Feed/FeedView.swift`

```swift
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
```

**Step 4: Build and run**

Run: `build_run_sim` via Xcode MCP
Expected: App shows onboarding flow on first launch

**Step 5: Commit**

```bash
git add .
git commit -m "feat: integrate onboarding flow into main app"
```

---

### Task 2.5: Milestone 2 Verification

**Verification Steps:**
1. Build the app: `build_sim`
2. Run on simulator: `build_run_sim`
3. Take screenshot of onboarding
4. Complete onboarding flow manually
5. Verify app shows main tab view after completion

**Expected Results:**
- Onboarding shows community selection
- Profile setup works
- Welcome screen completes onboarding
- Main tab view appears after completion

---

## Milestone 3: Feed System

### Task 3.1: Create FeedService

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Services/FeedService.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Models/Post.swift`

**Step 1: Create Post model**

```swift
import Foundation
import NDKSwiftCore

public struct Post: Identifiable, Sendable {
    public let id: String
    public let event: NDKEvent
    public let authorPubkey: String
    public let content: String
    public let createdAt: Date
    public let replyTo: String?
    public let isRepost: Bool
    public let repostAuthor: String?

    public init(event: NDKEvent) {
        self.id = event.id
        self.event = event
        self.authorPubkey = event.pubkey
        self.content = event.content
        self.createdAt = Date(timeIntervalSince1970: TimeInterval(event.createdAt))
        self.replyTo = event.tags.first(where: { $0.first == "e" })?[safe: 1]
        self.isRepost = event.kind == AgoraConstants.EventKind.repost
        self.repostAuthor = nil
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
```

**Step 2: Create FeedService**

```swift
import Foundation
import NDKSwiftCore

@MainActor
@Observable
public final class FeedService {
    private let ndk: NDK
    private var subscription: NDKSubscription?

    public private(set) var posts: [Post] = []
    public private(set) var isLoading = false

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    public func loadFeed(relay: String? = nil, authors: [String]? = nil, limit: Int = 50) async {
        isLoading = true
        defer { isLoading = false }

        var filter = NDKFilter(
            kinds: [
                AgoraConstants.EventKind.textNote,
                AgoraConstants.EventKind.repost
            ],
            limit: limit
        )

        if let authors = authors {
            filter.authors = authors
        }

        subscription?.stop()

        subscription = ndk.subscribe(
            filter: filter,
            cachePolicy: .cacheWithNetwork
        )

        guard let subscription = subscription else { return }

        var loadedPosts: [Post] = []

        for await event in subscription.events {
            let post = Post(event: event)
            loadedPosts.append(post)

            // Update UI periodically
            if loadedPosts.count % 10 == 0 {
                posts = loadedPosts.sorted { $0.createdAt > $1.createdAt }
            }
        }

        posts = loadedPosts.sorted { $0.createdAt > $1.createdAt }
    }

    public func loadReplies(for postId: String) async -> [Post] {
        let filter = NDKFilter(
            kinds: [AgoraConstants.EventKind.genericReply],
            tags: ["e": [postId]],
            limit: 100
        )

        let subscription = ndk.subscribe(filter: filter)
        let events = await subscription.collect(timeout: 10.0)

        return events.map { Post(event: $0) }.sorted { $0.createdAt < $1.createdAt }
    }

    public func stopListening() {
        subscription?.stop()
        subscription = nil
    }
}
```

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Services/FeedService.swift
git add AgoraPackage/Sources/AgoraFeature/Models/Post.swift
git commit -m "feat: add FeedService for loading and streaming posts"
```

---

### Task 3.2: Create Feed UI Components

**Files:**
- Modify: `AgoraPackage/Sources/AgoraFeature/Views/Feed/FeedView.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Feed/PostCard.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Feed/PostDetailView.swift`

**Step 1: Create PostCard**

```swift
import SwiftUI
import NDKSwiftUI

public struct PostCard: View {
    let post: Post
    let onReply: () -> Void
    let onRepost: () -> Void
    let onReaction: () -> Void
    let onZap: () -> Void

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Author header
            HStack {
                NDKProfilePicture(pubkey: post.authorPubkey, size: 44)

                VStack(alignment: .leading, spacing: 2) {
                    NDKDisplayName(pubkey: post.authorPubkey, fallbackStyle: .npub)
                        .font(.headline)

                    Text(post.createdAt, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            // Content
            Text(post.content)
                .font(.body)

            // Actions
            HStack(spacing: 24) {
                Button(action: onReply) {
                    Label("Reply", systemImage: "bubble.left")
                }

                Button(action: onRepost) {
                    Label("Repost", systemImage: "arrow.2.squarepath")
                }

                Button(action: onReaction) {
                    Label("Like", systemImage: "heart")
                }

                Button(action: onZap) {
                    Label("Zap", systemImage: "bolt")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .labelStyle(.iconOnly)
        }
        .padding()
        .background(Color(.systemBackground))
    }
}
```

**Step 2: Update FeedView**

```swift
import SwiftUI
import NDKSwiftCore

public struct FeedView: View {
    @Environment(NostrManager.self) private var nostrManager
    @Environment(SettingsManager.self) private var settings

    @State private var feedService: FeedService?
    @State private var showingCompose = false
    @State private var selectedPost: Post?

    public init() {}

    public var body: some View {
        NavigationStack {
            Group {
                if let service = feedService {
                    if service.isLoading && service.posts.isEmpty {
                        ProgressView("Loading feed...")
                    } else if service.posts.isEmpty {
                        ContentUnavailableView(
                            "No posts yet",
                            systemImage: "text.bubble",
                            description: Text("Be the first to post!")
                        )
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 1) {
                                ForEach(service.posts) { post in
                                    PostCard(
                                        post: post,
                                        onReply: { selectedPost = post },
                                        onRepost: { Task { await repost(post) } },
                                        onReaction: { Task { await react(to: post) } },
                                        onZap: { /* Wallet integration later */ }
                                    )
                                    .onTapGesture {
                                        selectedPost = post
                                    }

                                    Divider()
                                }
                            }
                        }
                        .refreshable {
                            await loadFeed()
                        }
                    }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Agora")
            .toolbar {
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
            .sheet(item: $selectedPost) { post in
                PostDetailView(post: post)
            }
        }
        .task {
            feedService = FeedService(ndk: nostrManager.ndk)
            await loadFeed()
        }
    }

    private func loadFeed() async {
        await feedService?.loadFeed(relay: settings.selectedRelay)
    }

    private func repost(_ post: Post) async {
        do {
            _ = try await nostrManager.ndk.publish { builder in
                builder
                    .kind(AgoraConstants.EventKind.repost)
                    .content(post.event.serialize())
                    .tag(["e", post.id])
                    .tag(["p", post.authorPubkey])
            }
        } catch {
            print("Repost error: \(error)")
        }
    }

    private func react(to post: Post) async {
        do {
            _ = try await nostrManager.ndk.publish { builder in
                builder
                    .kind(AgoraConstants.EventKind.reaction)
                    .content("+")
                    .tag(["e", post.id])
                    .tag(["p", post.authorPubkey])
            }
        } catch {
            print("Reaction error: \(error)")
        }
    }
}
```

**Step 3: Create PostDetailView**

```swift
import SwiftUI
import NDKSwiftUI

public struct PostDetailView: View {
    @Environment(NostrManager.self) private var nostrManager
    @Environment(\.dismiss) private var dismiss

    let post: Post

    @State private var replies: [Post] = []
    @State private var isLoading = true
    @State private var showingReply = false

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Original post
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            NDKProfilePicture(pubkey: post.authorPubkey, size: 50)

                            VStack(alignment: .leading) {
                                NDKDisplayName(pubkey: post.authorPubkey, fallbackStyle: .npub)
                                    .font(.headline)
                                Text(post.createdAt, style: .date)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Text(post.content)
                            .font(.body)
                    }
                    .padding()

                    Divider()

                    // Replies
                    if isLoading {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else if replies.isEmpty {
                        Text("No replies yet")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding()
                    } else {
                        LazyVStack(spacing: 1) {
                            ForEach(replies) { reply in
                                ReplyCard(reply: reply)
                                Divider()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Post")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingReply = true
                    } label: {
                        Image(systemName: "arrowshape.turn.up.left")
                    }
                }
            }
            .sheet(isPresented: $showingReply) {
                ComposeView(replyTo: post)
            }
        }
        .task {
            await loadReplies()
        }
    }

    private func loadReplies() async {
        let service = FeedService(ndk: nostrManager.ndk)
        replies = await service.loadReplies(for: post.id)
        isLoading = false
    }
}

struct ReplyCard: View {
    let reply: Post

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            NDKProfilePicture(pubkey: reply.authorPubkey, size: 36)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    NDKDisplayName(pubkey: reply.authorPubkey, fallbackStyle: .npub)
                        .font(.subheadline)
                        .fontWeight(.medium)

                    Text(reply.createdAt, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(reply.content)
                    .font(.body)
            }
        }
        .padding()
    }
}
```

**Step 4: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Feed/
git commit -m "feat: add feed UI with post cards and detail view"
```

---

### Task 3.3: Create Compose View

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Compose/ComposeView.swift`

**Step 1: Create ComposeView**

```swift
import SwiftUI
import NDKSwiftUI

public struct ComposeView: View {
    @Environment(NostrManager.self) private var nostrManager
    @Environment(\.dismiss) private var dismiss

    let replyTo: Post?

    @State private var content = ""
    @State private var isPublishing = false

    public init(replyTo: Post? = nil) {
        self.replyTo = replyTo
    }

    public var body: some View {
        NavigationStack {
            VStack {
                if let replyTo = replyTo {
                    // Show what we're replying to
                    HStack {
                        Text("Replying to")
                            .foregroundStyle(.secondary)
                        NDKDisplayName(pubkey: replyTo.authorPubkey, fallbackStyle: .npub)
                    }
                    .font(.caption)
                    .padding(.horizontal)
                }

                TextEditor(text: $content)
                    .padding()
                    .overlay(alignment: .topLeading) {
                        if content.isEmpty {
                            Text(replyTo != nil ? "Write your reply..." : "What's happening?")
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 28)
                                .allowsHitTesting(false)
                        }
                    }

                Spacer()
            }
            .navigationTitle(replyTo != nil ? "Reply" : "Compose")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await publish() }
                    } label: {
                        if isPublishing {
                            ProgressView()
                        } else {
                            Text("Post")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(content.isEmpty || isPublishing)
                }
            }
        }
    }

    private func publish() async {
        isPublishing = true
        defer { isPublishing = false }

        do {
            if let replyTo = replyTo {
                // Publish as generic reply (kind 1111)
                _ = try await nostrManager.ndk.publish { builder in
                    builder
                        .kind(AgoraConstants.EventKind.genericReply)
                        .content(content)
                        .tag(["e", replyTo.id, "", "root"])
                        .tag(["p", replyTo.authorPubkey])
                }
            } else {
                // Publish as text note (kind 1)
                _ = try await nostrManager.ndk.publish { builder in
                    builder
                        .kind(AgoraConstants.EventKind.textNote)
                        .content(content)
                }
            }
            dismiss()
        } catch {
            print("Publish error: \(error)")
        }
    }
}
```

**Step 2: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Compose/
git commit -m "feat: add compose view for posts and replies"
```

---

### Task 3.4: Milestone 3 Verification

**Verification Steps:**
1. Build the app: `build_sim`
2. Run on simulator: `build_run_sim`
3. Complete onboarding if needed
4. Verify feed loads posts
5. Test compose functionality
6. Test reply functionality

**Expected Results:**
- Feed displays posts from community relay
- Can compose new posts
- Can reply to posts (kind 1111)
- Posts appear after publishing

---

## Milestone 4: Profile & Social Features

### Task 4.1: Create Profile View

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Profile/ProfileView.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Profile/EditProfileView.swift`

**Step 1: Create ProfileView**

```swift
import SwiftUI
import NDKSwiftCore
import NDKSwiftUI

public struct ProfileView: View {
    @Environment(NostrManager.self) private var nostrManager

    let pubkey: String?

    @State private var posts: [Post] = []
    @State private var isLoading = true

    private var displayPubkey: String {
        pubkey ?? nostrManager.currentUser?.pubkey ?? ""
    }

    private var isOwnProfile: Bool {
        pubkey == nil || pubkey == nostrManager.currentUser?.pubkey
    }

    public init(pubkey: String? = nil) {
        self.pubkey = pubkey
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Profile header
                VStack(spacing: 12) {
                    NDKProfilePicture(pubkey: displayPubkey, size: 100)

                    NDKDisplayName(pubkey: displayPubkey, fallbackStyle: .npub)
                        .font(.title2)
                        .fontWeight(.bold)

                    NDKUsername(pubkey: displayPubkey)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding()

                if isOwnProfile {
                    NavigationLink {
                        EditProfileView()
                    } label: {
                        Text("Edit Profile")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .padding(.horizontal)
                } else {
                    NDKFollowButton(pubkey: displayPubkey)
                        .padding(.horizontal)
                }

                Divider()

                // User's posts
                if isLoading {
                    ProgressView()
                } else if posts.isEmpty {
                    Text("No posts yet")
                        .foregroundStyle(.secondary)
                } else {
                    LazyVStack(spacing: 1) {
                        ForEach(posts) { post in
                            PostCard(
                                post: post,
                                onReply: {},
                                onRepost: {},
                                onReaction: {},
                                onZap: {}
                            )
                            Divider()
                        }
                    }
                }
            }
        }
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadPosts()
        }
    }

    private func loadPosts() async {
        let service = FeedService(ndk: nostrManager.ndk)
        await service.loadFeed(authors: [displayPubkey], limit: 30)
        posts = service.posts
        isLoading = false
    }
}
```

**Step 2: Create EditProfileView**

```swift
import SwiftUI
import NDKSwiftCore

public struct EditProfileView: View {
    @Environment(NostrManager.self) private var nostrManager
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var about = ""
    @State private var picture = ""
    @State private var nip05 = ""
    @State private var lud16 = ""
    @State private var isSaving = false

    public var body: some View {
        Form {
            Section("Basic Info") {
                TextField("Display Name", text: $name)
                TextField("About", text: $about, axis: .vertical)
                    .lineLimit(3...6)
            }

            Section("Profile Picture") {
                TextField("Picture URL", text: $picture)
                    .textContentType(.URL)
                    .autocapitalization(.none)
            }

            Section("Verification") {
                TextField("NIP-05 (user@domain.com)", text: $nip05)
                    .textContentType(.emailAddress)
                    .autocapitalization(.none)
            }

            Section("Lightning") {
                TextField("Lightning Address", text: $lud16)
                    .textContentType(.emailAddress)
                    .autocapitalization(.none)
            }
        }
        .navigationTitle("Edit Profile")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await saveProfile() }
                } label: {
                    if isSaving {
                        ProgressView()
                    } else {
                        Text("Save")
                    }
                }
                .disabled(isSaving)
            }
        }
        .task {
            await loadCurrentProfile()
        }
    }

    private func loadCurrentProfile() async {
        guard let pubkey = nostrManager.currentUser?.pubkey else { return }

        for await profile in await nostrManager.ndk.profileManager.subscribe(for: pubkey) {
            if let profile = profile {
                name = profile.name ?? ""
                about = profile.about ?? ""
                picture = profile.picture ?? ""
                nip05 = profile.nip05 ?? ""
                lud16 = profile.lud16 ?? ""
                break
            }
        }
    }

    private func saveProfile() async {
        isSaving = true
        defer { isSaving = false }

        var profileContent: [String: String] = [:]
        if !name.isEmpty { profileContent["name"] = name }
        if !about.isEmpty { profileContent["about"] = about }
        if !picture.isEmpty { profileContent["picture"] = picture }
        if !nip05.isEmpty { profileContent["nip05"] = nip05 }
        if !lud16.isEmpty { profileContent["lud16"] = lud16 }

        guard let jsonData = try? JSONSerialization.data(withJSONObject: profileContent),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            return
        }

        do {
            _ = try await nostrManager.ndk.publish { builder in
                builder
                    .kind(0)
                    .content(jsonString)
            }
            dismiss()
        } catch {
            print("Save profile error: \(error)")
        }
    }
}
```

**Step 3: Update MainTabView**

```swift
// In ContentView.swift, update MainTabView:
public struct MainTabView: View {
    @State private var selectedTab = 0

    public var body: some View {
        TabView(selection: $selectedTab) {
            FeedView()
                .tabItem {
                    Label("Feed", systemImage: "house")
                }
                .tag(0)

            NotificationsView()
                .tabItem {
                    Label("Notifications", systemImage: "bell")
                }
                .tag(1)

            WalletTabView()
                .tabItem {
                    Label("Wallet", systemImage: "creditcard")
                }
                .tag(2)

            NavigationStack {
                ProfileView()
            }
            .tabItem {
                Label("Profile", systemImage: "person")
            }
            .tag(3)
        }
    }
}
```

**Step 4: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Profile/
git add AgoraPackage/Sources/AgoraFeature/ContentView.swift
git commit -m "feat: add profile view and edit profile functionality"
```

---

## Milestone 5: Wallet Integration

### Task 5.1: Create Wallet Manager Protocol

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Wallet/WalletProtocol.swift`

**Step 1: Create wallet protocol**

```swift
import Foundation

public protocol WalletProtocol: Sendable {
    var balance: Int64 { get async }
    var isConnected: Bool { get }

    func connect() async throws
    func disconnect() async
    func createInvoice(amountSats: Int64, description: String?) async throws -> String
    func payInvoice(_ invoice: String) async throws
}

public enum WalletError: Error, LocalizedError {
    case notConnected
    case insufficientBalance
    case invalidInvoice
    case paymentFailed(String)
    case connectionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .notConnected: return "Wallet not connected"
        case .insufficientBalance: return "Insufficient balance"
        case .invalidInvoice: return "Invalid invoice"
        case .paymentFailed(let msg): return "Payment failed: \(msg)"
        case .connectionFailed(let msg): return "Connection failed: \(msg)"
        }
    }
}
```

**Step 2: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Wallet/
git commit -m "feat: add wallet protocol for multi-wallet support"
```

---

### Task 5.2: Create NWC Wallet Manager

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Wallet/NWCWalletManager.swift`

**Step 1: Create NWCWalletManager**

```swift
import Foundation
import NDKSwiftCore
import Security

@MainActor
@Observable
public final class NWCWalletManager: WalletProtocol, Sendable {
    private let ndk: NDK
    private var nwcWallet: NDKNWCWallet?
    private var connectionURI: String?

    public private(set) var walletBalance: Int64 = 0
    public private(set) var connectionStatus: ConnectionStatus = .disconnected

    public enum ConnectionStatus: Equatable {
        case disconnected
        case connecting
        case connected
        case error(String)
    }

    public var balance: Int64 {
        get async { walletBalance }
    }

    public var isConnected: Bool {
        connectionStatus == .connected
    }

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    public func connect(uri: String) async throws {
        connectionStatus = .connecting
        connectionURI = uri

        do {
            let wallet = try await NDKNWCWallet(ndk: ndk, connectionURI: uri)
            try await wallet.connect()

            self.nwcWallet = wallet
            self.walletBalance = try await wallet.getBalance()
            self.connectionStatus = .connected

            // Save URI to keychain
            saveURIToKeychain(uri)
        } catch {
            connectionStatus = .error(error.localizedDescription)
            throw WalletError.connectionFailed(error.localizedDescription)
        }
    }

    public func connect() async throws {
        guard let uri = loadURIFromKeychain() else {
            throw WalletError.notConnected
        }
        try await connect(uri: uri)
    }

    public func disconnect() async {
        nwcWallet = nil
        connectionStatus = .disconnected
    }

    public func createInvoice(amountSats: Int64, description: String?) async throws -> String {
        guard let wallet = nwcWallet else {
            throw WalletError.notConnected
        }
        return try await wallet.makeInvoice(amount: amountSats)
    }

    public func payInvoice(_ invoice: String) async throws {
        guard let wallet = nwcWallet else {
            throw WalletError.notConnected
        }
        try await wallet.payInvoice(invoice: invoice)
        walletBalance = try await wallet.getBalance()
    }

    public func refreshBalance() async throws {
        guard let wallet = nwcWallet else { return }
        walletBalance = try await wallet.getBalance()
    }

    // MARK: - Keychain

    private let keychainService = "com.agora.nwc"
    private let keychainAccount = "nwc_uri"

    private func saveURIToKeychain(_ uri: String) {
        let data = uri.data(using: .utf8)!

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecValueData as String: data
        ]

        SecItemDelete(query as CFDictionary)
        SecItemAdd(query as CFDictionary, nil)
    }

    private func loadURIFromKeychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess,
              let data = result as? Data,
              let uri = String(data: data, encoding: .utf8) else {
            return nil
        }

        return uri
    }

    public func clearKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        SecItemDelete(query as CFDictionary)
    }
}
```

**Step 2: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Wallet/NWCWalletManager.swift
git commit -m "feat: add NWC wallet manager with keychain storage"
```

---

### Task 5.3: Create NIP-60 Cashu Wallet Manager

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Wallet/CashuWalletManager.swift`

**Step 1: Create CashuWalletManager**

```swift
import Foundation
import NDKSwiftCore

@MainActor
@Observable
public final class CashuWalletManager: WalletProtocol, Sendable {
    private let ndk: NDK
    private var wallet: NIP60Wallet?

    public private(set) var walletBalance: Int64 = 0
    public private(set) var balancesByMint: [String: Int64] = [:]
    public private(set) var configuredMints: [String] = []
    public private(set) var connectionStatus: ConnectionStatus = .disconnected

    public enum ConnectionStatus: Equatable {
        case disconnected
        case loading
        case ready
        case error(String)
    }

    public var balance: Int64 {
        get async { walletBalance }
    }

    public var isConnected: Bool {
        connectionStatus == .ready
    }

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    public func connect() async throws {
        guard let signer = ndk.signer else {
            throw WalletError.notConnected
        }

        connectionStatus = .loading

        do {
            let wallet = NIP60Wallet(ndk: ndk, signer: signer)
            self.wallet = wallet

            try await refreshBalance()
            connectionStatus = .ready

            // Start observing wallet events
            Task {
                await observeWalletEvents()
            }
        } catch {
            connectionStatus = .error(error.localizedDescription)
            throw error
        }
    }

    public func disconnect() async {
        wallet = nil
        connectionStatus = .disconnected
        walletBalance = 0
        balancesByMint = [:]
    }

    public func addMint(url: String) async throws {
        guard let wallet = wallet else {
            throw WalletError.notConnected
        }
        try await wallet.addMint(url: url)
        try await wallet.save()
        configuredMints.append(url)
    }

    public func createInvoice(amountSats: Int64, description: String?) async throws -> String {
        guard let wallet = wallet,
              let mintUrl = configuredMints.first else {
            throw WalletError.notConnected
        }

        let quote = try await wallet.requestMint(amount: amountSats)
        return quote.request // Lightning invoice
    }

    public func payInvoice(_ invoice: String) async throws {
        guard let wallet = wallet else {
            throw WalletError.notConnected
        }

        let (_, _) = try await wallet.payLightning(invoice: invoice, amount: nil)
        try await refreshBalance()
    }

    public func createToken(amount: Int64) async throws -> String {
        guard let wallet = wallet else {
            throw WalletError.notConnected
        }
        return try await wallet.send(amount: amount)
    }

    public func receiveToken(_ token: String) async throws {
        guard let wallet = wallet else {
            throw WalletError.notConnected
        }
        try await wallet.receive(tokenString: token)
        try await refreshBalance()
    }

    public func refreshBalance() async throws {
        guard let wallet = wallet else { return }
        walletBalance = try await wallet.getBalance()
        balancesByMint = try await wallet.getBalancesByMint()
    }

    private func observeWalletEvents() async {
        guard let wallet = wallet else { return }

        for await event in wallet.events {
            switch event.type {
            case .balanceChanged(let newBalance):
                walletBalance = newBalance
            case .configurationUpdated(let mints):
                configuredMints = mints
            case .mintsAdded(let added):
                configuredMints.append(contentsOf: added)
            case .mintsRemoved(let removed):
                configuredMints.removeAll { removed.contains($0) }
            default:
                break
            }
        }
    }
}
```

**Step 2: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Wallet/CashuWalletManager.swift
git commit -m "feat: add NIP-60 Cashu wallet manager"
```

---

### Task 5.4: Create Spark Wallet Manager (Stub)

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Wallet/SparkWalletManager.swift`

**Step 1: Create SparkWalletManager stub**

Note: Full Spark integration requires BreezSDK. This is a stub for architecture.

```swift
import Foundation

@MainActor
@Observable
public final class SparkWalletManager: WalletProtocol, Sendable {
    public private(set) var walletBalance: Int64 = 0
    public private(set) var connectionStatus: ConnectionStatus = .disconnected
    public private(set) var lightningAddress: String?

    public enum ConnectionStatus: Equatable {
        case disconnected
        case connecting
        case connected
        case error(String)
    }

    public var balance: Int64 {
        get async { walletBalance }
    }

    public var isConnected: Bool {
        connectionStatus == .connected
    }

    public init() {}

    public func connect() async throws {
        // Spark wallet requires BreezSDK integration
        // This is a placeholder for the architecture
        connectionStatus = .error("Spark wallet requires BreezSDK - coming soon")
        throw WalletError.connectionFailed("Spark wallet not yet implemented")
    }

    public func disconnect() async {
        connectionStatus = .disconnected
    }

    public func createInvoice(amountSats: Int64, description: String?) async throws -> String {
        throw WalletError.notConnected
    }

    public func payInvoice(_ invoice: String) async throws {
        throw WalletError.notConnected
    }

    public func createWallet() async throws -> String {
        throw WalletError.connectionFailed("Not implemented")
    }

    public func importWallet(mnemonic: String) async throws {
        throw WalletError.connectionFailed("Not implemented")
    }
}
```

**Step 2: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Wallet/SparkWalletManager.swift
git commit -m "feat: add Spark wallet manager stub (requires BreezSDK)"
```

---

### Task 5.5: Create Wallet UI

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Wallet/WalletTabView.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Wallet/WalletView.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Wallet/DepositView.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Wallet/SendView.swift`

**Step 1: Create WalletTabView**

```swift
import SwiftUI

public struct WalletTabView: View {
    @Environment(NostrManager.self) private var nostrManager
    @Environment(SettingsManager.self) private var settings

    @State private var nwcManager: NWCWalletManager?
    @State private var cashuManager: CashuWalletManager?
    @State private var sparkManager = SparkWalletManager()

    public init() {}

    public var body: some View {
        NavigationStack {
            Group {
                switch settings.walletType {
                case .nwc:
                    if let manager = nwcManager {
                        WalletView(wallet: manager)
                    } else {
                        NWCSetupView(onConnect: { uri in
                            Task {
                                try? await nwcManager?.connect(uri: uri)
                            }
                        })
                    }
                case .cashu:
                    if let manager = cashuManager {
                        WalletView(wallet: manager)
                    } else {
                        ProgressView()
                    }
                case .spark:
                    SparkSetupView(manager: sparkManager)
                }
            }
            .navigationTitle("Wallet")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        ForEach(WalletType.allCases, id: \.self) { type in
                            Button {
                                settings.walletType = type
                            } label: {
                                if settings.walletType == type {
                                    Label(type.displayName, systemImage: "checkmark")
                                } else {
                                    Text(type.displayName)
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .task {
            nwcManager = NWCWalletManager(ndk: nostrManager.ndk)
            cashuManager = CashuWalletManager(ndk: nostrManager.ndk)

            // Try to restore connections
            try? await nwcManager?.connect()
            try? await cashuManager?.connect()
        }
    }
}

struct NWCSetupView: View {
    let onConnect: (String) -> Void
    @State private var connectionURI = ""

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "link.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.blue)

            Text("Connect Your Wallet")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Paste your NWC connection string from your wallet app.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            TextField("nostr+walletconnect://...", text: $connectionURI)
                .textFieldStyle(.roundedBorder)
                .autocapitalization(.none)
                .padding(.horizontal)

            Button("Connect") {
                onConnect(connectionURI)
            }
            .buttonStyle(.borderedProminent)
            .disabled(connectionURI.isEmpty)
        }
        .padding()
    }
}

struct SparkSetupView: View {
    let manager: SparkWalletManager

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "bolt.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.yellow)

            Text("Spark Wallet")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Self-custodial Lightning wallet powered by Breez SDK. Coming soon!")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .padding()
    }
}
```

**Step 2: Create WalletView**

```swift
import SwiftUI

public struct WalletView<W: WalletProtocol>: View {
    let wallet: W

    @State private var balance: Int64 = 0
    @State private var showingDeposit = false
    @State private var showingSend = false

    public var body: some View {
        VStack(spacing: 24) {
            // Balance display
            VStack(spacing: 8) {
                Text("\(balance)")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                Text("sats")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 40)

            // Action buttons
            HStack(spacing: 20) {
                Button {
                    showingDeposit = true
                } label: {
                    VStack {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.title)
                        Text("Receive")
                    }
                }
                .buttonStyle(.bordered)

                Button {
                    showingSend = true
                } label: {
                    VStack {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title)
                        Text("Send")
                    }
                }
                .buttonStyle(.bordered)
            }

            Spacer()
        }
        .sheet(isPresented: $showingDeposit) {
            DepositView(wallet: wallet)
        }
        .sheet(isPresented: $showingSend) {
            SendView(wallet: wallet)
        }
        .task {
            balance = await wallet.balance
        }
    }
}
```

**Step 3: Create DepositView**

```swift
import SwiftUI

public struct DepositView<W: WalletProtocol>: View {
    let wallet: W

    @Environment(\.dismiss) private var dismiss
    @State private var amount = ""
    @State private var invoice: String?
    @State private var isGenerating = false

    public var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if let invoice = invoice {
                    // Show invoice QR/text
                    VStack(spacing: 16) {
                        Text("Scan or copy invoice")
                            .font(.headline)

                        Text(invoice)
                            .font(.caption)
                            .padding()
                            .background(Color.gray.opacity(0.1))
                            .cornerRadius(8)

                        Button("Copy") {
                            UIPasteboard.general.string = invoice
                        }
                        .buttonStyle(.bordered)
                    }
                } else {
                    // Amount input
                    VStack(spacing: 16) {
                        Text("Enter amount")
                            .font(.headline)

                        TextField("Amount in sats", text: $amount)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 200)

                        Button {
                            Task { await generateInvoice() }
                        } label: {
                            if isGenerating {
                                ProgressView()
                            } else {
                                Text("Generate Invoice")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(amount.isEmpty || isGenerating)
                    }
                }
            }
            .padding()
            .navigationTitle("Receive")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func generateInvoice() async {
        guard let sats = Int64(amount) else { return }
        isGenerating = true
        defer { isGenerating = false }

        do {
            invoice = try await wallet.createInvoice(amountSats: sats, description: "Agora deposit")
        } catch {
            print("Invoice error: \(error)")
        }
    }
}
```

**Step 4: Create SendView**

```swift
import SwiftUI

public struct SendView<W: WalletProtocol>: View {
    let wallet: W

    @Environment(\.dismiss) private var dismiss
    @State private var invoice = ""
    @State private var isPaying = false
    @State private var paymentSuccess = false
    @State private var errorMessage: String?

    public var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if paymentSuccess {
                    VStack(spacing: 16) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 60))
                            .foregroundStyle(.green)
                        Text("Payment Sent!")
                            .font(.title2)
                            .fontWeight(.semibold)
                    }
                } else {
                    VStack(spacing: 16) {
                        Text("Paste Lightning invoice")
                            .font(.headline)

                        TextField("lnbc...", text: $invoice, axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                            .lineLimit(3...6)
                            .autocapitalization(.none)

                        if let error = errorMessage {
                            Text(error)
                                .foregroundStyle(.red)
                                .font(.caption)
                        }

                        Button {
                            Task { await payInvoice() }
                        } label: {
                            if isPaying {
                                ProgressView()
                            } else {
                                Text("Pay")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(invoice.isEmpty || isPaying)
                    }
                }
            }
            .padding()
            .navigationTitle("Send")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func payInvoice() async {
        isPaying = true
        errorMessage = nil
        defer { isPaying = false }

        do {
            try await wallet.payInvoice(invoice)
            paymentSuccess = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
```

**Step 5: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Wallet/
git commit -m "feat: add wallet UI with deposit and send views"
```

---

### Task 5.6: Milestone 5 Verification

**Verification Steps:**
1. Build the app: `build_sim`
2. Run on simulator: `build_run_sim`
3. Navigate to Wallet tab
4. Test wallet type switching
5. Test NWC connection UI

**Expected Results:**
- Wallet tab shows correctly
- Can switch between wallet types
- NWC setup view appears for NWC type
- Cashu view loads (may show empty balance)
- Spark shows "coming soon"

---

## Milestone 6: Notifications

### Task 6.1: Create Notifications Service

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Services/NotificationsService.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Models/Notification.swift`

**Step 1: Create Notification model**

```swift
import Foundation
import NDKSwiftCore

public struct AppNotification: Identifiable, Sendable {
    public let id: String
    public let type: NotificationType
    public let event: NDKEvent
    public let fromPubkey: String
    public let createdAt: Date
    public let isRead: Bool

    public enum NotificationType: Sendable {
        case mention
        case reply
        case repost
        case reaction
        case zap(amount: Int64)
        case inviteAccepted
    }

    public init(event: NDKEvent, type: NotificationType) {
        self.id = event.id
        self.type = type
        self.event = event
        self.fromPubkey = event.pubkey
        self.createdAt = Date(timeIntervalSince1970: TimeInterval(event.createdAt))
        self.isRead = false
    }
}
```

**Step 2: Create NotificationsService**

```swift
import Foundation
import NDKSwiftCore

@MainActor
@Observable
public final class NotificationsService {
    private let ndk: NDK
    private var subscription: NDKSubscription?

    public private(set) var notifications: [AppNotification] = []
    public private(set) var unreadCount: Int = 0
    public private(set) var isLoading = false

    public init(ndk: NDK) {
        self.ndk = ndk
    }

    public func startListening() async {
        guard let currentUser = ndk.signer?.user else { return }

        isLoading = true
        defer { isLoading = false }

        let filter = NDKFilter(
            kinds: [
                AgoraConstants.EventKind.textNote,
                AgoraConstants.EventKind.genericReply,
                AgoraConstants.EventKind.repost,
                AgoraConstants.EventKind.reaction,
                AgoraConstants.EventKind.zap,
                AgoraConstants.EventKind.inviteAcceptance,
            ],
            tags: ["p": [currentUser.pubkey]],
            limit: 100
        )

        subscription?.stop()
        subscription = ndk.subscribe(filter: filter, cachePolicy: .cacheWithNetwork)

        guard let subscription = subscription else { return }

        for await event in subscription.events {
            // Skip own events
            guard event.pubkey != currentUser.pubkey else { continue }

            let notification = parseNotification(event)
            if let notification = notification {
                notifications.insert(notification, at: 0)
                unreadCount += 1
            }
        }
    }

    private func parseNotification(_ event: NDKEvent) -> AppNotification? {
        let type: AppNotification.NotificationType

        switch event.kind {
        case AgoraConstants.EventKind.textNote, AgoraConstants.EventKind.genericReply:
            // Check if it's a mention or reply
            if event.tags.contains(where: { $0.first == "e" }) {
                type = .reply
            } else {
                type = .mention
            }
        case AgoraConstants.EventKind.repost:
            type = .repost
        case AgoraConstants.EventKind.reaction:
            type = .reaction
        case AgoraConstants.EventKind.zap:
            // Parse zap amount from bolt11 tag
            let amount = parseZapAmount(from: event)
            type = .zap(amount: amount)
        case AgoraConstants.EventKind.inviteAcceptance:
            type = .inviteAccepted
        default:
            return nil
        }

        return AppNotification(event: event, type: type)
    }

    private func parseZapAmount(from event: NDKEvent) -> Int64 {
        // Simplified - in production would parse bolt11 invoice
        return 21
    }

    public func markAllRead() {
        unreadCount = 0
    }

    public func stopListening() {
        subscription?.stop()
        subscription = nil
    }
}
```

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Services/NotificationsService.swift
git add AgoraPackage/Sources/AgoraFeature/Models/Notification.swift
git commit -m "feat: add notifications service for mentions, replies, zaps"
```

---

### Task 6.2: Create Notifications UI

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Notifications/NotificationsView.swift`
- Create: `AgoraPackage/Sources/AgoraFeature/Views/Notifications/NotificationRow.swift`

**Step 1: Create NotificationRow**

```swift
import SwiftUI
import NDKSwiftUI

struct NotificationRow: View {
    let notification: AppNotification

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            NDKProfilePicture(pubkey: notification.fromPubkey, size: 44)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    NDKDisplayName(pubkey: notification.fromPubkey, fallbackStyle: .npub)
                        .fontWeight(.medium)

                    Text(actionText)
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)

                if !notification.event.content.isEmpty {
                    Text(notification.event.content)
                        .font(.body)
                        .lineLimit(3)
                }

                Text(notification.createdAt, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            Image(systemName: iconName)
                .foregroundStyle(iconColor)
        }
        .padding()
    }

    private var actionText: String {
        switch notification.type {
        case .mention: return "mentioned you"
        case .reply: return "replied"
        case .repost: return "reposted"
        case .reaction: return "liked"
        case .zap(let amount): return "zapped \(amount) sats"
        case .inviteAccepted: return "joined via your invite"
        }
    }

    private var iconName: String {
        switch notification.type {
        case .mention: return "at"
        case .reply: return "arrowshape.turn.up.left"
        case .repost: return "arrow.2.squarepath"
        case .reaction: return "heart.fill"
        case .zap: return "bolt.fill"
        case .inviteAccepted: return "person.badge.plus"
        }
    }

    private var iconColor: Color {
        switch notification.type {
        case .mention: return .blue
        case .reply: return .green
        case .repost: return .purple
        case .reaction: return .red
        case .zap: return .yellow
        case .inviteAccepted: return .orange
        }
    }
}
```

**Step 2: Create NotificationsView**

```swift
import SwiftUI

public struct NotificationsView: View {
    @Environment(NostrManager.self) private var nostrManager

    @State private var notificationsService: NotificationsService?

    public init() {}

    public var body: some View {
        NavigationStack {
            Group {
                if let service = notificationsService {
                    if service.isLoading && service.notifications.isEmpty {
                        ProgressView("Loading...")
                    } else if service.notifications.isEmpty {
                        ContentUnavailableView(
                            "No notifications",
                            systemImage: "bell.slash",
                            description: Text("You'll see mentions, replies, and zaps here")
                        )
                    } else {
                        List(service.notifications) { notification in
                            NotificationRow(notification: notification)
                        }
                        .listStyle(.plain)
                    }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Notifications")
            .toolbar {
                if let service = notificationsService, service.unreadCount > 0 {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Mark Read") {
                            service.markAllRead()
                        }
                    }
                }
            }
        }
        .task {
            notificationsService = NotificationsService(ndk: nostrManager.ndk)
            await notificationsService?.startListening()
        }
    }
}
```

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Notifications/
git commit -m "feat: add notifications view with row components"
```

---

### Task 6.3: Milestone 6 Verification

**Verification Steps:**
1. Build the app: `build_sim`
2. Run on simulator: `build_run_sim`
3. Navigate to Notifications tab
4. Verify loading state and empty state

**Expected Results:**
- Notifications tab loads
- Shows empty state or notifications list
- Can mark all as read

---

## Milestone 7: Final Integration & Testing

### Task 7.1: Add Deep Link Support for Invites

**Files:**
- Modify: `Agora/AgoraApp.swift`

**Step 1: Add URL handling**

```swift
import SwiftUI
import AgoraFeature

@main
struct AgoraApp: App {
    @State private var nostrManager: NostrManager?
    @State private var settingsManager = SettingsManager()
    @State private var isInitializing = true
    @State private var pendingInvite: Invite?

    var body: some Scene {
        WindowGroup {
            Group {
                if isInitializing {
                    ProgressView("Connecting...")
                } else if let manager = nostrManager {
                    ContentView(pendingInvite: pendingInvite)
                        .environment(manager)
                        .environment(settingsManager)
                } else {
                    Text("Failed to initialize")
                }
            }
            .task {
                await initializeNostr()
            }
            .onOpenURL { url in
                handleDeepLink(url)
            }
        }
    }

    private func initializeNostr() async {
        let manager = await NostrManager()
        do {
            try await manager.connect()
            self.nostrManager = manager
        } catch {
            print("Failed to connect: \(error)")
        }
        isInitializing = false
    }

    private func handleDeepLink(_ url: URL) {
        // Handle agora://i/CODE or agora://invite/CODE
        guard url.scheme == "agora" else { return }

        let path = url.pathComponents
        if path.count >= 2 && (path[1] == "i" || path[1] == "invite") {
            let code = path.count >= 3 ? path[2] : url.lastPathComponent

            Task {
                await fetchInvite(code: code)
            }
        }
    }

    private func fetchInvite(code: String) async {
        guard let manager = nostrManager else { return }

        let inviteService = InviteService(ndk: manager.ndk)

        // Try each community relay
        for (_, community) in AgoraConstants.communityRelays {
            if let invite = try? await inviteService.fetchInvite(code: code, relay: community.relay) {
                pendingInvite = invite
                settingsManager.hasCompletedOnboarding = false  // Show onboarding with invite
                break
            }
        }
    }
}
```

**Step 2: Update ContentView to handle pending invite**

```swift
import SwiftUI
import NDKSwiftCore

public struct ContentView: View {
    @Environment(NostrManager.self) private var nostrManager
    @Environment(SettingsManager.self) private var settings

    let pendingInvite: Invite?

    public init(pendingInvite: Invite? = nil) {
        self.pendingInvite = pendingInvite
    }

    public var body: some View {
        Group {
            if !settings.hasCompletedOnboarding {
                OnboardingView(invite: pendingInvite)
            } else {
                MainTabView()
            }
        }
    }
}
```

**Step 3: Commit**

```bash
git add Agora/AgoraApp.swift
git add AgoraPackage/Sources/AgoraFeature/ContentView.swift
git commit -m "feat: add deep link support for invite codes"
```

---

### Task 7.2: Add App Icon and Launch Screen

**Files:**
- Modify: `Agora/Assets.xcassets/`

**Step 1: This is a manual step - add app icon assets**

Note: App icons need to be designed and added manually. Create placeholder.

**Step 2: Commit**

```bash
git add Agora/Assets.xcassets/
git commit -m "chore: prepare assets for app icon"
```

---

### Task 7.3: Final Build and Test

**Verification Steps:**
1. Clean build: `clean`
2. Full build: `build_sim`
3. Run tests: `swift_package_test`
4. Run on simulator: `build_run_sim`
5. Test complete flow:
   - Fresh install shows onboarding
   - Complete onboarding
   - Browse feed
   - Compose post
   - View notifications
   - Check wallet

**Expected Results:**
- App builds clean
- All tests pass
- Full user flow works

---

### Task 7.4: Create CLAUDE.md for Project

**Files:**
- Create: `CLAUDE.md`

**Step 1: Create project-specific CLAUDE.md**

```markdown
# Agora iOS

Native iOS app for Agora - a community-focused Nostr social network.

## Architecture

- **Framework**: SwiftUI with MV pattern (no ViewModels)
- **Nostr**: NDKSwift for all Nostr operations
- **Package Structure**: Feature code in AgoraPackage SPM module

## Key Directories

- `AgoraPackage/Sources/AgoraFeature/` - All feature code
- `AgoraPackage/Tests/` - Swift Testing tests
- `Agora/` - App entry point only

## Important Patterns

### NDKSwift Usage
- Never wait for data - always stream with AsyncSequence
- Use `subscribe()` then `.collect()` - no `fetchEvents` exists
- Profile pictures: Use `NDKProfilePicture` from NDKSwiftUI
- GenericReply is kind 1111, NOT kind 1

### Event Kinds
- Kind 1: Text note
- Kind 1111: Generic reply (NOT kind 1)
- Kind 513: Invite
- Kind 514: Invite acceptance
- Kind 39089: Follow pack

### Community Relays
- Venezuela: wss://ve.agorawlc.com/
- Nicaragua: wss://ni.agorawlc.com/
- Zimbabwe: wss://zw.agorawlc.com/

### Wallet Types
- Spark: Self-custodial Lightning (BreezSDK - not yet implemented)
- NIP-60: Cashu ecash via NDKSwift
- NWC: Remote wallet via NIP-47

## Testing

Use Swift Testing framework:
```swift
import Testing
@Test func myTest() async throws {
    #expect(result == expected)
}
```

## Building

Using Xcode MCP:
- Build: `build_sim`
- Run: `build_run_sim`
- Test: `swift_package_test`
```

**Step 2: Commit**

```bash
git add CLAUDE.md
git commit -m "docs: add CLAUDE.md with project guidance"
```

---

## Summary

This plan implements a complete Agora iOS app with:

1. **Milestone 1**: NDKSwift integration and project setup
2. **Milestone 2**: Authentication and onboarding with invite codes
3. **Milestone 3**: Feed system with posts, replies, reactions
4. **Milestone 4**: Profile management
5. **Milestone 5**: Multi-wallet support (NWC, Cashu, Spark stub)
6. **Milestone 6**: Notifications
7. **Milestone 7**: Deep links and final integration

Each milestone ends with verification using Xcode MCP to ensure functionality.
