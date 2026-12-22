import SFSafeSymbols
import SwiftUI

/// A station name tablet with the live day count, annual estimate and region
/// map below the name. The frame travels with the card during calendar zooms.
struct SubwayRegionCard: View {
    let header: RegionCardHeader
    let constellation: WhereStylesheet.CardStyles.Constellation
    let style: WhereStylesheet.Mosaic
    let tint: Color
    let figures: RegionCardFigures
    let progress: RegionCardProgress

    @Environment(\.stylesheet.spacing) private var spacing

    var body: some View {
        VStack(spacing: 0) {
            SubwayName(name: header.name, style: style, ink: figures.contentTint)
            VStack(spacing: spacing.small) {
                if let caption = header.caption {
                    Text(caption).font(.caption.bold())
                }
                if let places = header.places {
                    Label(places, systemSymbol: .mappinAndEllipse).font(.caption)
                }
                SubwayCardTotals(
                    header: header,
                    constellation: constellation,
                    style: style,
                    figures: figures,
                )
                Color.clear
                    .frame(height: progress.barHeight)
                    .anchorPreference(key: SubwayCardArtwork.self, value: .bounds) {
                        SubwayCardArtwork(track: $0)
                    }
            }
            .foregroundStyle(figures.contentTint)
            .padding(.horizontal, spacing.large)
            .padding(.vertical, spacing.medium)
        }
        .backgroundPreferenceValue(SubwayCardArtwork.self) { artwork in
            SubwayField(
                style: style,
                field: style.field.color(tint: tint),
                ink: figures.contentTint,
                artwork: artwork,
                progress: progress,
            )
        }
        .padding(style.borderWidth)
        .background {
            SubwayFrame(width: style.borderWidth, color: style.border.apply(to: tint))
        }
    }
}

private struct SubwayFrame: View {
    let width: CGFloat
    let color: Color

    var body: some View {
        Canvas { context, size in
            let border = color.resolve(in: context.environment).cgColor
            context.withCGContext { graphics in
                SubwayMosaic(context: graphics).surround(
                    size: size,
                    thickness: width,
                    color: border,
                )
            }
        }
    }
}

#if DEBUG
    #Preview {
        RegionSummaryCard(regionDays: .init(region: .newYork, days: 96), year: 2026)
            .padding()
            .whereBroadwayRoot(theme: .subway)
    }
#endif
