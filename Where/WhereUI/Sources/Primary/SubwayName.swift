import SwiftUI

/// Keep the six-tile margins of a station tablet. Native text can wrap
/// at narrow widths and scales with Dynamic Type without losing a character.
struct SubwayName: View {
    let name: String
    let style: WhereStylesheet.Mosaic
    let ink: Color

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if !style.usesNativeText, let line = SubwayInscription(name) {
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
            .preference(key: SubwayCardArtwork.self, value: .init(name: line))
    }
}

#if DEBUG
    #Preview {
        RegionSummaryCard(regionDays: .init(region: .california, days: 148), year: 2026)
            .padding()
            .whereBroadwayRoot(theme: .subway)
    }
#endif
