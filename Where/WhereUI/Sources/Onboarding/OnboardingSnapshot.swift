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
        prepareForCapture: (@MainActor () async -> Void)? = nil,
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
                await prepareForCapture?()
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

#endif
