import SFSafeSymbols
import SwiftUI

struct MapShortcut: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let atlas: StreetAtlas
    let diameter: CGFloat
    let vertical: Bool

    var body: some View {
        let info = session.instruments
        let stack = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 7)) :
            AnyLayout(HStackLayout(
                alignment: .bottom,
                spacing: 16,
            ))
        Button {
            session.perform(.map, date: .now)
        } label: {
            stack {
                Radar(atlas: atlas, pose: info.pose, diameter: diameter)
                StreetLabel(instruments: info, vertical: vertical)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(.controlMap))
        .accessibilityValue(Text(verbatim: info.street))
        .help(Text(.controlMap))
    }
}

private struct StreetLabel: View {
    @Environment(\.gameStyle) private var style
    let instruments: Instruments
    let vertical: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if !vertical {
                HStack(spacing: 5) {
                    Image(systemSymbol: .mappinAndEllipse).foregroundStyle(style.orange)
                    Text(.gamePlace).textCase(.uppercase).tracking(1.3)
                    Text(verbatim: "·")
                    Text(
                        Measurement(value: Double(instruments.altitude), unit: UnitLength.meters),
                        format: .measurement(
                            width: .abbreviated,
                            usage: .asProvided,
                            numberFormatStyle: .number.precision(.fractionLength(1)),
                        ),
                    )
                }.font(style.eyebrow)
            }
            Text(verbatim: instruments.street)
                .font(vertical ? .footnote.bold() : .title3.bold())
                .lineLimit(2)
                .minimumScaleFactor(0.75)
                .multilineTextAlignment(.leading)
        }
        .padding(.bottom, vertical ? 0 : 16)
        .shadow(color: .black, radius: 2, y: 1)
        .shadow(color: .black.opacity(0.53), radius: 6)
    }
}

#if DEBUG
    #Preview { MapShortcut(
        session: PreviewDrive.session(),
        atlas: PreviewDrive.atlas,
        diameter: 132,
        vertical: false,
    ).gameRoot() }
#endif
