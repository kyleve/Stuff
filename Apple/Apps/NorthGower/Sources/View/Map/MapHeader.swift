import SwiftUI

struct MapHeader: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let compact: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                if !compact {
                    Text(.gameProvince).textCase(.uppercase).tracking(1.2)
                        .font(style.eyebrow).foregroundStyle(style.orange)
                }
                Text(.gameTitle).textCase(.uppercase)
                    .font(compact ? style.hud.smallBadgeFont : style.title)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 5)
            let distance = Text(
                Measurement(
                    value: Double(session.instruments.kilometres),
                    unit: UnitLength.kilometers,
                ),
                format: .measurement(
                    width: .abbreviated,
                    usage: .asProvided,
                    numberFormatStyle: .number.precision(.fractionLength(2)),
                ),
            )
            distance.font(style.hud.readout)
                .accessibilityLabel(Text(.mapTrip))
                .accessibilityValue(distance)
        }
    }
}

#if DEBUG
    #Preview {
        MapHeader(session: PreviewDrive.session(), compact: false).frame(width: 355).gameRoot()
    }
#endif
