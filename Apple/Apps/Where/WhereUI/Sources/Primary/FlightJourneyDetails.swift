import SFSafeSymbols
import SwiftUI
import WhereCore

struct FlightJourneyDetails: View {
    let flight: FlightHistory.Journey
    let calendar: Calendar
    var showsObservationTimes = false
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.timeline.flight.labelSpacing) {
            if showsObservationTimes {
                Label(String(localized: .calendarTooltipObserved), systemSymbol: .airplane)
                    .font(.subheadline.weight(.medium))
            } else {
                Text(.historyFlight).font(.subheadline.bold())
            }
            FlightJourneyObservations(
                flight: flight,
                calendar: calendar,
                // Dates alone would make two periods on the same day look identical.
                showsTimes: showsObservationTimes || flight.periods.count > 1,
            )
            .font(showsObservationTimes ? .footnote : .caption)
            .foregroundStyle(showsObservationTimes ? .primary : .secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct FlightJourneyObservations: View {
    let flight: FlightHistory.Journey
    let calendar: Calendar
    let showsTimes: Bool

    var body: some View {
        ForEach(flight.periods, id: \.self) { period in
            Text(showsTimes
                ? WhereFormat.calendarFlightPeriod(period, calendar: calendar)
                : DateRangeFormatting.abbreviated(
                    start: period.start,
                    end: period.end,
                    calendar: calendar,
                ))
        }
        if flight.arrival.isTimingUncertain {
            Text(.flightStatusUncertainTitle)
            Text(String(localized: .flightStatusGroundObserved(
                WhereFormat.calendarFlightTime(flight.arrival.firstGroundAt, calendar: calendar),
            )))
        }
    }
}

#if DEBUG
    #Preview {
        PresenceTimelineList(report: PreviewSupport.flightYearReportModel(state: .completed))
            .whereBroadwayRoot()
    }
#endif
