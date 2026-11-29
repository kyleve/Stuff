import RegionKit
import SwiftUI

/// Quiet passport print loaded through the same root-owned cache as Locations.
struct OnboardingBackground: View {
    var regions: [Region] = [.california, .newYork]
    @Environment(\.stylesheet) private var stylesheet
    #if DEBUG
        @Environment(\.previewsOnboardingRegionPrint) private var previewsRegionPrint
    #endif

    var body: some View {
        ZStack {
            stylesheet.onboarding.backgroundColor
            if stylesheet.onboarding.showsArtwork {
                #if DEBUG
                    if previewsRegionPrint {
                        OnboardingRegionPrintPrototype()
                    } else {
                        OnboardingPassportArtwork(regions: regions)
                    }
                #else
                    OnboardingPassportArtwork(regions: regions)
                #endif
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#if DEBUG
    extension EnvironmentValues {
        @Entry var previewsOnboardingRegionPrint = false
    }

    #Preview { OnboardingBackground().whereBroadwayRoot() }
#endif
