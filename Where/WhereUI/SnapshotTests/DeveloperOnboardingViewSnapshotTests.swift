import Foundation
import SnapshotKitTesting
import Testing
@testable import WhereUI

@MainActor
struct DeveloperOnboardingViewSnapshotTests {
    @Test func developerOnboarding() async {
        // A cold Canadian coastline projection can exceed the 2.5s capture budget.
        _ = await LocationsBackgroundArtwork.load(
            regions: OnboardingRegionPrintPrototype.regions(for: Locale(identifier: "en_CA")),
            cache: PreviewSupport.snapshotArtworkCache,
        )
        await assertSnapshots(of: DeveloperOnboardingView.self)
    }
}
