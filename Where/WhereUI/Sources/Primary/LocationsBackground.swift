import BroadwayUI
import RegionKit
import SwiftUI

/// Stationary, noninteractive paper texture for the selected year's visited regions.
struct LocationsBackground: View {
    let regions: [Region]
    var paper: WhereStylesheet.LocationsBackgroundStyle.Paper = .locations

    @Environment(\.stylesheet.locationsBackground) private var style

    var body: some View {
        ZStack {
            style.color(for: paper)
            if let wall = style.wall(for: paper) {
                RegionSilhouetteGrid(regions: style.showsInk ? regions : [], wall: wall)
            } else if style.showsInk {
                SecurityPrintRosette(
                    tint: style.ink,
                    wobble: style.rosette.wobble,
                    lineWidth: style.rosette.lineWidth,
                    primaryRingSpacing: style.rosette.primaryRingSpacing,
                    secondaryRingSpacing: style.rosette.secondaryRingSpacing,
                    primaryOpacity: style.rosetteOpacity,
                    secondaryOpacity: style.rosetteOpacity,
                )

                RegionSilhouetteGrid(regions: regions)
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Apply to the sheet's root content inside its navigation stack.
    /// Grouped paper keeps the edges of light-mode rows visible against the print.
    func visitedRegionsSheetBackground(_ report: YearReportModel) -> some View {
        scrollContentBackground(.hidden)
            .visitedRegionsBackground(report, paper: .grouped)
    }

    func visitedRegionsBackground(
        _ report: YearReportModel,
        paper: WhereStylesheet.LocationsBackgroundStyle.Paper = .standard,
    ) -> some View {
        background {
            LocationsBackground(
                regions: LocationsBackgroundArtwork.regions(in: report.ranking),
                paper: paper,
            )
            .ignoresSafeArea()
        }
    }
}

#if DEBUG
    import SnapshotKit

    @MainActor
    func regionSheetSnapshot(
        name: String,
        configurations: [SnapshotConfiguration],
        onReadyToMeasure: (@MainActor () async -> Void)? = nil,
        @ViewBuilder content: @escaping @MainActor () -> some View,
    ) -> SnapshotCase {
        whereSnapshot(
            name: name,
            configurations: configurations,
            onReadyToMeasure: onReadyToMeasure,
            prepareForCapture: {
                // The itinerary fixtures use a subset of the sample year's recorded days.
                let regions = PreviewSupport.sampleReport().totals.keys.filter { $0 != .other }
                await PreviewSupport.snapshotArtworkCache.prewarm(regions, at: [.small])
            },
            content: content,
        )
    }

    extension LocationsBackground: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            artworkSnapshot(name: "Empty", regions: [])
            artworkSnapshot(name: "One", regions: [.california])
            artworkSnapshot(name: "Several", regions: [.california, .newYork, .ontario, .other])
            artworkSnapshot(name: "Many", regions: Array(Region.allCases.prefix(40)))
            artworkSnapshot(
                name: "ReduceTransparency",
                regions: [.ontario, .other],
                reduceTransparency: true,
            )
        }

        private static func artworkSnapshot(
            name: String,
            regions: [Region],
            reduceTransparency: Bool = false,
        ) -> SnapshotCase {
            whereSnapshot(
                name: name,
                configurations: .phoneLightDark,
                measurementReadiness: .immediate,
                prepareForCapture: {
                    await PreviewSupport.snapshotArtworkCache.prewarm(regions, at: [.small])
                },
            ) {
                LocationsBackground(regions: regions)
                    .bTraitOverrides { traits, overrides in
                        var accessibility = traits.accessibility
                        accessibility.isReduceTransparencyEnabled = reduceTransparency
                        overrides.accessibility = accessibility
                    }
            }
        }
    }

    #Preview {
        LocationsBackground.snapshotPreviews
    }
#endif
