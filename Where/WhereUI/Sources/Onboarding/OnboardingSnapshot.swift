#if DEBUG
    import BroadwayUI
    import RegionKit
    import SnapshotKit
    import SwiftUI
    import WhereCore

    /// Primes the same injected artwork cache the live view consumes before capture.
    @MainActor
    func onboardingSnapshot(
        name: String,
        configurations: [SnapshotConfiguration],
        locale: Locale = Locale(identifier: "en_US"),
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
                if !reduceTransparency {
                    await PreviewSupport.prewarmOnboardingBackground(for: locale)
                }
            },
        ) {
            content()
                .environment(\.locale, locale)
                .bTraitOverrides { traits, overrides in
                    var accessibility = traits.accessibility
                    accessibility.isReduceTransparencyEnabled = reduceTransparency
                    overrides.accessibility = accessibility
                }
        }
    }

    extension PreviewSupport {
        static let canadianOnboardingLocale = Locale(identifier: "en_CA")

        static func prewarmOnboardingBackground(for locale: Locale) async {
            let regions = RegionCatalog.shared.subdivisions(for: locale)
            await snapshotArtworkCache.prewarm(regions, at: [.small])
        }
    }

#endif
