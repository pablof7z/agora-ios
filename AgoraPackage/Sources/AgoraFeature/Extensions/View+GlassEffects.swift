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
            self.background(.clear).glassEffect(.regular.interactive())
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
            self.presentationBackground(.regularMaterial)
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

    /// Applies glass button style for wallet action buttons with tint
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
