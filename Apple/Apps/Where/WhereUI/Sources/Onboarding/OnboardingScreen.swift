import SFSafeSymbols
import SnapshotKit
import SwiftUI

/// Setup steps fill the viewport when they fit and keep their actions pinned when they scroll.
struct OnboardingScreen<Content: View, Actions: View>: View {
    let title: String
    let detail: String
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        GeometryReader { viewport in
            VStack(spacing: stylesheet.spacing.xxxLarge) {
                Spacer(minLength: 0)
                OnboardingHeader(title: title, detail: detail)
                content
            }
            .padding(stylesheet.spacing.xxxLarge)
            .frame(maxWidth: .infinity, minHeight: viewport.size.height)
            .whereScreenRoot(padding: .none)
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .scrollEdgeEffectHidden()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter { actions }
        }
    }
}

struct OnboardingSymbol: View {
    let symbol: SFSymbol
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        Image(systemSymbol: symbol)
            .font(stylesheet.typography.onboardingIcon)
            .foregroundStyle(Color.accentColor)
            .padding(stylesheet.onboarding.padding)
            .background {
                if stylesheet.onboarding.usesOpaqueSurfaces {
                    Circle().fill(stylesheet.onboarding.controlBackgroundColor)
                } else {
                    Circle().fill(.regularMaterial)
                }
            }
            .accessibilityHidden(true)
    }
}

#if DEBUG
    #Preview { OnboardingThemeSelectionView.snapshotPreviews }
#endif
