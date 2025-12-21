# iOS 26 Liquid Glass Adoption Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Adopt iOS 26 Liquid Glass design language across the Agora iOS app, transforming navigation elements and floating UI to use proper glass effects.

**Architecture:** Apply `.glassEffect()` modifiers to navigation-layer elements (tab bars, toolbars, floating buttons, sheets) while keeping main content unchanged. iOS 26 introduces native glass styling that replaces the older `.ultraThinMaterial` approach.

**Tech Stack:** SwiftUI, iOS 26+ APIs with `@available` checks

**Key Principle from Apple Guidelines:**
- Glass is for navigation layer only, not main content
- Elements should "float on top" of content
- Use `.tabBarMinimizeBehavior()` for scrollable tab bar shrinking
- Use `GlassEffectContainer` for morphing groups of elements
- Apply `.glassEffect()` with optional `.tint()` and `.interactive()`
- Use `.buttonStyle(.glass)` and `.buttonStyle(.glassProminent)` for floating buttons
- Remove backgrounds before applying glassEffect

---

## Task 1: Create Shared Glass Extensions File

**Files:**
- Create: `AgoraPackage/Sources/AgoraFeature/Extensions/View+GlassEffects.swift`

**Step 1: Create consolidated glass-related extensions**

```swift
import SwiftUI

// MARK: - Glass Effect Modifiers

extension View {
    /// Applies glass effect background with iOS 26 availability check
    @ViewBuilder
    func glassBackground() -> some View {
        if #available(iOS 26.0, *) {
            self.background(.clear).glassEffect()
        } else {
            self.background(.ultraThinMaterial)
        }
    }

    /// Applies interactive glass effect for selected states
    @ViewBuilder
    func interactiveGlassBackground() -> some View {
        if #available(iOS 26.0, *) {
            self.background(.clear).glassEffect(.regular.interactive)
        } else {
            self.background(.ultraThinMaterial)
        }
    }

    /// Applies glass button style for toolbar buttons
    @ViewBuilder
    func glassToolbarButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self
        }
    }

    /// Applies prominent glass button style for primary actions
    @ViewBuilder
    func prominentGlassButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
    }

    /// Applies glass sheet presentation background
    @ViewBuilder
    func glassSheetBackground() -> some View {
        if #available(iOS 26.0, *) {
            self.presentationBackground(.glassEffect)
        } else {
            self
        }
    }

    /// Applies tab bar minimize behavior for scrollable content
    @ViewBuilder
    func glassTabBarBehavior() -> some View {
        if #available(iOS 26.0, *) {
            self.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}

// MARK: - Glass Container

/// Wrapper for GlassEffectContainer with availability check
struct GlassContainer<Content: View>: View {
    let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer {
                content()
            }
        } else {
            content()
                .background(.ultraThinMaterial)
        }
    }
}
```

**Step 2: Verify build**

Run: Build the project
Expected: No errors

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Extensions/View+GlassEffects.swift
git commit -m "feat: create consolidated glass effect extensions for iOS 26"
```

---

## Task 2: Update MainTabView with Glass Effects and Minimize Behavior

**Files:**
- Modify: `AgoraPackage/Sources/AgoraFeature/ContentView.swift`

**Step 1: Add tab bar minimize behavior**

Add `.glassTabBarBehavior()` to the TabView:

```swift
TabView(selection: $selectedTab) {
    // ... tabs
}
.glassTabBarBehavior()
```

**Step 2: Verify build and test**

- Tab bar shrinks when scrolling down (iOS 26+)
- Tab bar expands when scrolling up
- On older iOS, behavior unchanged

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/ContentView.swift
git commit -m "feat: add glass tab bar minimize behavior for iOS 26"
```

---

## Task 3: Update FloatingTabBar to Use Liquid Glass

**Files:**
- Modify: `AgoraPackage/Sources/AgoraFeature/Views/Feed/FloatingTabBar.swift`

**Step 1: Replace ultraThinMaterial with GlassContainer**

Update the view body to wrap content in GlassContainer:

```swift
var body: some View {
    GlassContainer {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(T.allCases)) { item in
                    tabButton(for: item)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }
}
```

**Step 2: Update selected background**

```swift
@ViewBuilder
private var selectedBackground: some View {
    if #available(iOS 26.0, *) {
        Capsule()
            .fill(Color.accentColor)
            .glassEffect(.regular.interactive)
            .matchedGeometryEffect(id: "tab", in: namespace)
    } else {
        Capsule()
            .fill(Color.accentColor)
            .matchedGeometryEffect(id: "tab", in: namespace)
    }
}
```

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Feed/FloatingTabBar.swift
git commit -m "feat: upgrade FloatingTabBar to Liquid Glass on iOS 26"
```

---

## Task 4: Update FeedView Compose Button with Glass Style

**Files:**
- Modify: `AgoraPackage/Sources/AgoraFeature/Views/Feed/FeedView.swift`

**Step 1: Update the compose button**

```swift
private var composeButton: some View {
    Button {
        showingCompose = true
    } label: {
        Image(systemName: "square.and.pencil")
    }
    .glassToolbarButton()
}
```

**Step 2: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Feed/FeedView.swift
git commit -m "feat: apply glass style to FeedView compose button on iOS 26"
```

---

## Task 5: Update MarketplaceView Category Chips with Glass Effects

**Files:**
- Modify: `AgoraPackage/Sources/AgoraFeature/Views/Marketplace/MarketplaceView.swift`

**Step 1: Update CategoryChip background**

```swift
@ViewBuilder
private var chipBackground: some View {
    if #available(iOS 26.0, *) {
        if isSelected {
            Capsule()
                .fill(Color.blue)
                .glassEffect(.regular.interactive)
        } else {
            Capsule()
                .fill(.clear)
                .glassEffect()
        }
    } else {
        if isSelected {
            Color.blue
        } else {
            Color(.secondarySystemBackground)
        }
    }
}
```

**Step 2: Update toolbar button**

```swift
.toolbar {
    ToolbarItem(placement: .primaryAction) {
        Button {
            showingCreateListing = true
        } label: {
            Image(systemName: "plus")
        }
        .glassToolbarButton()
    }
}
```

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Marketplace/MarketplaceView.swift
git commit -m "feat: apply glass effects to MarketplaceView chips and toolbar on iOS 26"
```

---

## Task 6: Update ListingCardView Sold Overlay with Glass Effect

**Files:**
- Modify: `AgoraPackage/Sources/AgoraFeature/Views/Marketplace/ListingCardView.swift`

**Step 1: Replace ultraThinMaterial with glass effect**

```swift
@ViewBuilder
private var soldOverlay: some View {
    if #available(iOS 26.0, *) {
        RoundedRectangle(cornerRadius: 12)
            .fill(.clear)
            .glassEffect()
            .overlay {
                Text("SOLD")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
    } else {
        RoundedRectangle(cornerRadius: 12)
            .fill(.ultraThinMaterial)
            .overlay {
                Text("SOLD")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
    }
}
```

**Step 2: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Marketplace/ListingCardView.swift
git commit -m "feat: upgrade ListingCardView sold overlay to glass effect on iOS 26"
```

---

## Task 7: Update WalletTabView Buttons with Glass Effects

**Files:**
- Modify: `AgoraPackage/Sources/AgoraFeature/Views/Wallet/WalletTabView.swift`

**Step 1: Add wallet button extension**

```swift
extension View {
    @ViewBuilder
    func walletActionButton(tint: Color) -> some View {
        if #available(iOS 26.0, *) {
            self
                .buttonStyle(.glass)
                .tint(tint)
        } else {
            self
                .buttonStyle(.bordered)
                .tint(tint)
        }
    }
}
```

**Step 2: Update SparkWalletView action buttons**

```swift
HStack(spacing: 20) {
    Button {
        showingReceive = true
    } label: {
        VStack {
            Image(systemName: "arrow.down.circle.fill")
                .font(.title)
            Text("Receive")
        }
    }
    .walletActionButton(tint: .green)

    Button {
        showingSend = true
    } label: {
        VStack {
            Image(systemName: "arrow.up.circle.fill")
                .font(.title)
            Text("Send")
        }
    }
    .walletActionButton(tint: .orange)
}
```

**Step 3: Update all setup buttons to use prominentGlassButton()**

**Step 4: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Wallet/WalletTabView.swift
git commit -m "feat: apply glass button styles to WalletTabView on iOS 26"
```

---

## Task 8: Update Sheet Presentations with Glass Background

**Files:**
- Modify: `AgoraPackage/Sources/AgoraFeature/Views/Compose/ComposeView.swift`
- Modify: `AgoraPackage/Sources/AgoraFeature/Views/Marketplace/CreateListingView.swift`
- Modify: `AgoraPackage/Sources/AgoraFeature/Views/Feed/AgoraSelectorSheet.swift`

**Step 1: Add .glassSheetBackground() to each NavigationStack**

ComposeView.swift:
```swift
NavigationStack {
    // content
}
.glassSheetBackground()
```

CreateListingView.swift:
```swift
NavigationStack {
    Form {
        // content
    }
}
.glassSheetBackground()
```

AgoraSelectorSheet.swift:
```swift
NavigationStack {
    // content
}
.presentationDetents([.medium])
.glassSheetBackground()
```

**Step 2: Update CreateListingView publishing overlay**

```swift
@ViewBuilder
private var publishingBackground: some View {
    if #available(iOS 26.0, *) {
        RoundedRectangle(cornerRadius: 12)
            .fill(.clear)
            .glassEffect()
    } else {
        Color(.systemBackground).opacity(0.9)
            .background(.regularMaterial)
    }
}
```

**Step 3: Commit**

```bash
git add AgoraPackage/Sources/AgoraFeature/Views/Compose/ComposeView.swift
git add AgoraPackage/Sources/AgoraFeature/Views/Marketplace/CreateListingView.swift
git add AgoraPackage/Sources/AgoraFeature/Views/Feed/AgoraSelectorSheet.swift
git commit -m "feat: add glass sheet backgrounds to all sheet presentations on iOS 26"
```

---

## Task 9: Build and Test Full Glass Implementation

**Step 1: Build the project**

Run: Build for iOS 26 simulator
Expected: Success with no errors

**Step 2: Manual testing checklist**

Test on iOS 26 simulator:
- [ ] Main tab bar has glass appearance
- [ ] Tab bar shrinks when scrolling down
- [ ] Tab bar expands when scrolling up
- [ ] FloatingTabBar in FeedView has glass effect
- [ ] Selected tab in FloatingTabBar has interactive glass
- [ ] Compose button has glass styling
- [ ] MarketplaceView category chips have glass background
- [ ] Create listing button has glass styling
- [ ] SOLD badge on ListingCardView has glass effect
- [ ] Wallet action buttons (Send/Receive) have glass styling
- [ ] Wallet setup buttons have prominent glass styling
- [ ] ComposeView sheet has glass background
- [ ] CreateListingView sheet has glass background
- [ ] AgoraSelectorSheet has glass background
- [ ] Publishing overlay has glass effect

Test on iOS 18 simulator (fallback):
- [ ] All features work with ultraThinMaterial fallback
- [ ] No crashes or visual glitches
- [ ] Buttons use standard borderedProminent style

**Step 3: Final commit**

```bash
git add -A
git commit -m "feat: complete iOS 26 Liquid Glass adoption across the app"
```

---

## Summary

| Task | Description |
|------|-------------|
| 1 | Create shared glass extensions file |
| 2 | Update MainTabView with minimize behavior |
| 3 | Update FloatingTabBar to use Liquid Glass |
| 4 | Update FeedView compose button |
| 5 | Update MarketplaceView category chips |
| 6 | Update ListingCardView sold overlay |
| 7 | Update WalletTabView buttons |
| 8 | Update sheet presentations (ComposeView, CreateListingView, AgoraSelectorSheet) |
| 9 | Build and test full implementation |

**Files Created:**
- `AgoraPackage/Sources/AgoraFeature/Extensions/View+GlassEffects.swift`

**Files Modified:**
- `AgoraPackage/Sources/AgoraFeature/ContentView.swift`
- `AgoraPackage/Sources/AgoraFeature/Views/Feed/FloatingTabBar.swift`
- `AgoraPackage/Sources/AgoraFeature/Views/Feed/FeedView.swift`
- `AgoraPackage/Sources/AgoraFeature/Views/Feed/AgoraSelectorSheet.swift`
- `AgoraPackage/Sources/AgoraFeature/Views/Marketplace/MarketplaceView.swift`
- `AgoraPackage/Sources/AgoraFeature/Views/Marketplace/ListingCardView.swift`
- `AgoraPackage/Sources/AgoraFeature/Views/Marketplace/CreateListingView.swift`
- `AgoraPackage/Sources/AgoraFeature/Views/Compose/ComposeView.swift`
- `AgoraPackage/Sources/AgoraFeature/Views/Wallet/WalletTabView.swift`
