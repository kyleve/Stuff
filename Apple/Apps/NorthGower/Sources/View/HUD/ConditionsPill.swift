import SFSafeSymbols
import SwiftUI

struct ConditionsPill: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let compact: Bool

    var body: some View {
        let time = session.instruments.conditions.time
        TimelineView(.everyMinute) { context in
            let reading = value(time: time, date: context.date)
            Button {
                session.perform(.conditions, date: .now)
            } label: {
                HStack(spacing: 6) {
                    Image(systemSymbol: time == .local ? .sunHorizon : time.symbol)
                    if !style.hud.compact {
                        reading
                            .font(style.hud.readout)
                            .fixedSize()
                    }
                }
                .padding(.horizontal, style.hud.compact ? 0 : compact ? 10 : 15)
            }
            .accessibilityLabel(Text(.conditionsOpen))
            .accessibilityValue(reading)
            .help(Text(.conditionsOpen))
        }
        .layoutPriority(1)
    }

    private func value(time: TimeOfDay, date: Date) -> Text {
        switch time {
            case .local: Text(verbatim: TimeOfDay.villageTime(date))
            case .day, .dusk, .night, .sunset: Text(time.name)
        }
    }
}

#if DEBUG
    #Preview {
        ConditionsPill(session: PreviewDrive.session(), compact: true)
            .buttonStyle(InstrumentStyle()).gameRoot()
    }
#endif
