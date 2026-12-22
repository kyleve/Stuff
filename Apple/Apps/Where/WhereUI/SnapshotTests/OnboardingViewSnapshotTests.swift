import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct OnboardingViewSnapshotTests {
    @Test func onboarding() async {
        // A cold Canadian coastline projection can exceed the 2.5s capture budget.
        await PreviewSupport
            .prewarmOnboardingBackground(for: PreviewSupport.canadianOnboardingLocale)
        await assertSnapshots(of: OnboardingView.self, captureMode: .afterMeasurement)
    }
}
