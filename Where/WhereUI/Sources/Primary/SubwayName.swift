import SwiftUI

/// Keep the six-tile margins of a station tablet. Native text can wrap
/// at narrow widths and scales with Dynamic Type without losing a character.
struct SubwayName: View {
    let name: String
    let style: WhereStylesheet.Mosaic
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
        }
        .accessibilityHidden(true)
    }

    private func inscription(_ line: SubwayInscription) -> some View {
        Color.clear
            .frame(minWidth: line.tabletWidth * style.minimumPitch)
            .frame(height: line.titleHeight(at: style.letterPitch))
            .preference(key: Selection.self, value: line)
    }

    /// Only the name chooses how to wrap. The card paints the selected cuts and
    /// the tiles behind the totals in a single pass. Native text needs no cuts.
    struct Selection: PreferenceKey {
        static var defaultValue: SubwayInscription? {
            nil
        }

        static func reduce(value: inout SubwayInscription?, nextValue: () -> SubwayInscription?) {
            value = value ?? nextValue()
        }
    }
}

struct SubwayField: View {
    let style: WhereStylesheet.Mosaic
    let field: Color
    let ink: Color
    let line: SubwayInscription?

    var body: some View {
        Canvas(opaque: true) { context, size in
            let base = field.resolve(in: context.environment).cgColor
            let ivory = ink.resolve(in: context.environment).cgColor
            context.withCGContext { graphics in
                SubwayMosaic(context: graphics).tablet(
                    size: size,
                    letterPitch: style.letterPitch,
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
