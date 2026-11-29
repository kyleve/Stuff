#if DEBUG
    import RegionKit
    import SwiftUI

    /// A tiled security print using the display boundaries bundled with RegionKit.
    struct OnboardingRegionPrintPrototype: View {
        @Environment(\.locale) private var locale

        private static let states = RegionCatalog.shared.nodes.filter {
            $0.parentID == .unitedStates && $0.kind == .state
        }.compactMap(\.region)

        private static let provincesAndTerritories = RegionCatalog.shared.nodes.filter {
            $0.parentID == .canada && ($0.kind == .province || $0.kind == .territory)
        }.compactMap(\.region)

        static func regions(for locale: Locale) -> [Region] {
            locale.region == .canada ? provincesAndTerritories : states
        }

        var body: some View {
            RegionSilhouetteGrid(regions: Self.regions(for: locale))
        }
    }

    #Preview("Region outlines") {
        OnboardingRegionPrintPrototype()
            .whereBroadwayRoot()
    }
#endif
