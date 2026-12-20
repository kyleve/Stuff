import SwiftUI

/// The primary card's recorded total, with its unit sharing the number's baseline.
struct LocationCardDayCount: View {
    let days: Int
    let tint: Color
    let card: WhereStylesheet.CardStyle
    let transition: ContentTransition

    @Environment(\.stylesheet) private var stylesheet
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: stylesheet.spacing.small) {
            if let mosaic = card.mosaic, !mosaic.usesNativeText,
               let digits = SubwayInscription(WhereFormat.dayNumber(days, locale: locale))
            {
                SubwayDigitSpace(days: days, digits: digits, pitch: mosaic.letterPitch)
            } else {
                Text(days, format: .number)
                    .font(card.heroNumberTypography.font)
                    .contentTransition(transition)
                    .foregroundStyle(tint)
            }
            Text(WhereFormat.dayUnit(days))
                .font(card.dayUnitTypography.font)
                .foregroundStyle(card.paper == nil && card.mosaic == nil
                    ? AnyShapeStyle(.secondary)
                    : AnyShapeStyle(tint))
        }
        // The rigid tile cuts cannot compress. Measure the whole count before
        // deciding whether its estimate and map can fit alongside it.
        .fixedSize(horizontal: card.mosaic?.usesNativeText == false, vertical: false)
    }
}

/// Reserve the natural size of the cuts. The field fits their baseline to
/// the nearest course, even when a long name reduces the tile size.
private struct SubwayDigitSpace: View {
    let days: Int
    let digits: SubwayInscription
    let pitch: CGFloat

    var body: some View {
        Color.clear
            .frame(width: digits.width * pitch, height: digits.height * pitch)
            .alignmentGuide(.firstTextBaseline) { $0.height }
            .anchorPreference(key: SubwayCardArtwork.self, value: .bounds) {
                SubwayCardArtwork(count: .init(days: days, digits: digits, bounds: $0))
            }
    }
}

#if DEBUG
    #Preview {
        LocationCardDayCount(
            days: 148,
            tint: .orange,
            card: WhereStylesheet.default.card.regular,
            transition: .numericText(value: 148),
        )
        .padding()
        .whereBroadwayRoot()
    }
#endif
