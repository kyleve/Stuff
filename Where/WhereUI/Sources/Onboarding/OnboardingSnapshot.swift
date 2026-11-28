#if DEBUG
    import BroadwayUI
    import SnapshotKit
    import SwiftUI
    import WhereCore

    /// Primes the same injected artwork cache the live view consumes before capture.
    @MainActor
    func onboardingSnapshot(
        name: String,
        configurations: [SnapshotConfiguration],
        theme: WhereTheme = .standard,
        reduceTransparency: Bool = false,
        measurementReadiness: SnapshotMeasurementReadiness = .sameAsCapture,
        @ViewBuilder content: @escaping @MainActor () -> some View,
    ) -> SnapshotCase {
        whereSnapshot(
            name: name,
            configurations: configurations,
            theme: theme,
            measurementReadiness: measurementReadiness,
            prepareForCapture: {
                await PreviewSupport.loadCardArtwork(
                    for: OnboardingSampleHistory.regions,
                    cache: PreviewSupport.snapshotArtworkCache,
                )
            },
        ) {
            content()
                .bTraitOverrides { traits, overrides in
                    var accessibility = traits.accessibility
                    accessibility.isReduceTransparencyEnabled = reduceTransparency
                    overrides.accessibility = accessibility
                }
        }
    }

    @MainActor
    func onboardingThemeSnapshot(
        name: String,
        configurations: [SnapshotConfiguration],
        @ViewBuilder content: @escaping @MainActor () -> some View,
    ) -> SnapshotCase {
        whereThemeSnapshot(
            name: name,
            configurations: configurations,
            prepareForCapture: {
                await PreviewSupport.loadCardArtwork(
                    for: OnboardingSampleHistory.regions,
                    cache: PreviewSupport.snapshotArtworkCache,
                )
            },
        ) {
            content()
        }
    }
#endif
