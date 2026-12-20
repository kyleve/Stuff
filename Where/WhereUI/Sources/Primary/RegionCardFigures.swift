import SwiftUI
import WhereCore

/// Both card layouts show the same recorded count and optional estimate.
struct RegionCardFigures: View {
    let days: Int
    let estimatedDays: DayBounds?
    let contentTint: Color
    let foregroundPrintTint: Color
    let card: WhereStylesheet.CardStyle
    let estimateSticker: WhereStylesheet.CardStyles.EstimateSticker
    let dayCount: WhereStylesheet.CardStyles.DayCountStyle

    var body: some View {
        if let estimatedDays {
            LocationCardEstimateSticker(
                recordedDays: days,
                estimatedDays: estimatedDays,
                regionTint: contentTint,
                securityPrintTint: foregroundPrintTint,
                card: card,
                style: estimateSticker,
                transition: dayCount,
            )
        } else {
            LocationCardDayCount(
                days: days,
                tint: contentTint,
                card: card,
                transition: dayCount.transition(days: days),
            )
        }
    }
}

#if DEBUG
    #Preview { RegionSummaryCard.snapshotPreviews }
#endif
