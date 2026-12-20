import SwiftUI

/// Shared by reflective and paper cards, including the compact Elsewhere row.
struct PassportRegionCard: View {
    let header: RegionCardHeader
    let cardStyles: WhereStylesheet.CardStyles
    let securityPrintTint: Color
    let figures: RegionCardFigures
    let progress: RegionCardProgress
    @Environment(\.stylesheet.spacing) private var spacing

    var body: some View {
        let card = figures.card
        VStack(alignment: .leading, spacing: card.contentSpacing) {
            HStack(alignment: .top, spacing: spacing.large) {
                RegionCardLabels(
                    name: header.name,
                    caption: header.caption,
                    places: header.places,
                    card: card,
                    contentTint: figures.contentTint,
                    nameOpacity: cardStyles.nameOpacity,
                )

                Spacer(minLength: 0)

                if let year = header.year {
                    EntryStamp(
                        title: header.name.uppercased(),
                        year: year,
                        symbol: header.symbol,
                        tint: figures.foregroundPrintTint,
                        style: card.entryStamp,
                        regionPath: header.paths?.stamp ?? Path(),
                        regionShape: card.regionShape,
                    )
                }
            }

            figures
            if card.showsProgress {
                progress
            }
        }
        .padding(card.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RegionCardSecurityPrint(
                card: card,
                cardStyles: cardStyles,
                tint: securityPrintTint,
                symbol: header.symbol,
                regionPaths: header.paths,
                showsRecordedPoints: header.showsRecordedPoints,
            )
        }
    }
}

#if DEBUG
    #Preview { RegionSummaryCard.snapshotPreviews }
#endif
