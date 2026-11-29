import RegionKit
import SwiftUI

/// Paper printed with the regions for the device's locale throughout first-run setup.
struct OnboardingBackground: View {
    @Environment(\.locale) private var locale
    @Environment(\.stylesheet.onboarding) private var style
    @State private var regions: [Region] = []

    var body: some View {
        ZStack {
            style.backgroundColor
            if style.showsArtwork {
                RegionSilhouetteGrid(regions: regions)
                    .onChange(of: locale, initial: true) {
                        regions = RegionCatalog.shared.subdivisions(for: locale)
                    }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#if DEBUG
    #Preview { OnboardingBackground().whereBroadwayRoot() }
#endif
