import SwiftUI

/// Keep the six-tile margins of a station tablet. Native text can wrap
/// at narrow widths and scales with Dynamic Type without losing a character.
struct SubwayName: View {
    let name: String
    let style: WhereStylesheet.Mosaic
    let field: Color
    let ink: Color

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if !style.usesNativeName, let line = SubwayInscription(name) {
                inscription(line)
                if let pair = line.balanced() {
                    inscription(pair)
                }
            }
            Text(name)
                .font(.title.bold())
                .multilineTextAlignment(.center)
                .foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding()
                .frame(maxWidth: .infinity)
                .background(SubwayField(style: style, field: field, ink: ink))
        }
        .accessibilityHidden(true)
    }

    private func inscription(_ line: SubwayInscription) -> some View {
        SubwayField(style: style, field: field, ink: ink, line: line)
            .frame(minWidth: line.tabletWidth * style.minimumPitch)
            .frame(height: (line.height + 10) * style.letterPitch)
    }
}

struct SubwayField: View {
    let style: WhereStylesheet.Mosaic
    let field: Color
    let ink: Color
    var line: SubwayInscription?

    var body: some View {
        Canvas(opaque: true) { context, size in
            let base = field.resolve(in: context.environment).cgColor
            let ivory = ink.resolve(in: context.environment).cgColor
            let pitch = line.map { min(style.letterPitch, size.width / $0.tabletWidth) }
                ?? style.letterPitch * 2
            context.withCGContext { graphics in
                SubwayMosaic(context: graphics).tablet(
                    size: size,
                    pitch: pitch,
                    field: base,
                    letters: ivory,
                    inscription: line,
                )
            }
        }
    }
}

#if DEBUG
    #Preview {
        RegionSummaryCard(regionDays: .init(region: .california, days: 148), year: 2026)
            .padding()
            .whereBroadwayRoot(theme: .subway)
    }
#endif
