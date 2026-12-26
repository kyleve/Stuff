import SnapshotKit
import SwiftUI
import WhereCore

/// The scrolling content shared by the bounded intro pager and full-content captures.
struct OnboardingIntroPage: View {
    let page: OnboardingPage
    let privacy: DiagnosticReportingConfiguration
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(spacing: stylesheet.onboarding.contentSpacing) {
            OnboardingHeader(title: page.title, detail: page.description)
            OnboardingIllustration(page: page.id, privacy: privacy)
        }
        .padding(.vertical, stylesheet.onboarding.padding)
        .padding(.horizontal, stylesheet.spacing.xxxLarge)
        .whereScreenRoot(padding: .none)
        .scrollBounceBehavior(.basedOnSize)
        .scrollEdgeEffectHidden()
    }
}

#if DEBUG
    extension OnboardingIntroPage: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            OnboardingPage.all.map { page in
                // The bounded pager can hide the end of a page at AX5. Capture the
                // full scroll extent once per illustration; component suites own themes.
                onboardingSnapshot(
                    name: String(describing: page.id),
                    configurations: [
                        SnapshotConfiguration(
                            dynamicType: .accessibility5,
                            device: .iPhoneFullContent,
                        ),
                    ],
                ) {
                    OnboardingIntroPage(page: page, privacy: .defaults(isDebugBuild: false))
                        .background(OnboardingBackground())
                }
            }
        }
    }

    #Preview { OnboardingIntroPage.snapshotPreviews }
#endif
