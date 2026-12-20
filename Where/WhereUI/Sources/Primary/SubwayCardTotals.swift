import SFSafeSymbols
import SwiftUI

/// A long estimate and a large year can each fit but exceed the card width
/// together. Offer the complete width to the figures before wrapping a range.
struct SubwayCardTotals: View {
    let header: RegionCardHeader
    let constellation: WhereStylesheet.CardStyles.Constellation
    let style: WhereStylesheet.Mosaic
    let figures: RegionCardFigures
    @Environment(\.stylesheet.spacing) private var spacing

    var body: some View {
        if let year = header.year {
            let mark = SubwayYearMark(
                year: year,
                symbol: header.symbol,
                paths: header.paths,
                showsRecordedPoints: header.showsRecordedPoints,
                constellation: constellation,
                style: style,
                ink: figures.contentTint,
            )
            ViewThatFits(in: .horizontal) {
                HStack(spacing: spacing.medium) {
                    figures.frame(maxWidth: .infinity, alignment: .leading)
                    mark
                }
                VStack(spacing: spacing.large) {
                    figures
                    mark
                }
            }
        } else {
            figures.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct SubwayYearMark: View {
    let year: Int
    let symbol: SFSymbol
    let paths: RegionArtworkPaths?
    let showsRecordedPoints: Bool
    let constellation: WhereStylesheet.CardStyles.Constellation
    let style: WhereStylesheet.Mosaic
    let ink: Color

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if let paths, !paths.watermark.isEmpty {
                    SubwayRegionMap(
                        paths: paths,
                        showsRecordedPoints: showsRecordedPoints,
                        constellation: constellation,
                        style: style,
                        ink: ink,
                    )
                } else {
                    Image(systemSymbol: symbol).font(.title2)
                }
            }
            .frame(width: style.mapSize.width, height: style.mapSize.height)
            Text(verbatim: String(year)).font(.caption.bold()).monospacedDigit()
        }
        .accessibilityHidden(true)
    }
}

/// Keep the recorded positions precise while the field draws the coast in tiles.
private struct SubwayRegionMap: View {
    let paths: RegionArtworkPaths
    let showsRecordedPoints: Bool
    let constellation: WhereStylesheet.CardStyles.Constellation
    let style: WhereStylesheet.Mosaic
    let ink: Color

    var body: some View {
        RegionLocationConstellation(
            path: paths.watermark,
            points: showsRecordedPoints ? paths.constellation : [],
            tint: ink,
            artworkStyle: style.silhouette,
            style: constellation,
        )
        .anchorPreference(key: SubwayCardArtwork.self, value: .bounds) {
            SubwayCardArtwork(map: .init(path: paths.watermark, bounds: $0))
        }
    }
}

#if DEBUG
    #Preview { RegionSummaryCard.snapshotPreviews }
#endif
