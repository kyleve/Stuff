import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

/// First-run choice between Where's two presentation identities.
struct OnboardingThemeSelectionView: View {
    let selection: WhereTheme
    let onSelect: (WhereTheme) -> Void
    let onContinue: () -> Void

    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: stylesheet.spacing.xxxLarge) {
                    Spacer(minLength: 0)

                    OnboardingHeader(
                        title: String(localized: .onboardingThemeTitle),
                        detail: String(localized: .onboardingThemeDescription),
                    )

                    WhereThemePicker(selection: selection, onSelect: onSelect)

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, stylesheet.spacing.xxxLarge)
                .padding(.vertical, stylesheet.spacing.xxxLarge)
                .frame(minHeight: geometry.size.height)
                .whereContentRoot()
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .scrollEdgeEffectHidden()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OnboardingFooter {
                OnboardingAction(title: .onboardingContinue, action: onContinue)
            }
        }
    }
}

#if DEBUG
    private struct OnboardingThemeSelectionSnapshotRoot: View {
        @State var selection: WhereTheme

        var body: some View {
            ZStack {
                OnboardingBackground()

                OnboardingThemeSelectionView(
                    selection: selection,
                    onSelect: { selection = $0 },
                    onContinue: {},
                )
            }
        }
    }

    extension OnboardingThemeSelectionView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            // Selection is supplied and specimen artwork preserves layout. Load it
            // before final settling, which still covers publication into mounted cards.
            let configurations = [SnapshotConfiguration]
                .fullContentPhoneLightDarkWithAX5AndAnnotations + [
                    SnapshotConfiguration(contrast: .increased, device: .iPhoneFullContent),
                    SnapshotConfiguration(device: .iPadFullContent),
                    SnapshotConfiguration(device: .iPadFullContent, snapshotType: .accessibility),
                    // Keep the wider-column wrapping and picker placement at AX5.
                    SnapshotConfiguration(dynamicType: .accessibility5, device: .iPadFullContent),
                ]
            return [
                onboardingSnapshot(
                    name: "Standard",
                    configurations: configurations,
                    measurementReadiness: .immediate,
                ) {
                    OnboardingThemeSelectionSnapshotRoot(selection: .standard)
                },
                onboardingSnapshot(
                    name: "Alternate",
                    configurations: .fullContentPhoneLightDark,
                    theme: .alternate,
                    measurementReadiness: .immediate,
                ) {
                    OnboardingThemeSelectionSnapshotRoot(selection: .alternate)
                },
            ]
        }
    }

    #Preview {
        OnboardingThemeSelectionView.snapshotPreviews
    }
#endif
