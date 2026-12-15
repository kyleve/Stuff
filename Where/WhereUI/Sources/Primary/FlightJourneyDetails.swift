import SFSafeSymbols
import SwiftUI
import WhereCore

struct FlightJourneyDetails: View {
    let flight: FlightAssessment
    let arrival: FlightAssessment.Arrival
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
                arrival: arrival,
                calendar: calendar,
                showsTimes: showsObservationTimes,
            )
            .font(showsObservationTimes ? .footnote : .caption)
            .foregroundStyle(showsObservationTimes ? .primary : .secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct FlightJourneyObservations: View {
    let flight: FlightAssessment
    let arrival: FlightAssessment.Arrival
    let calendar: Calendar
    let showsTimes: Bool

    var body: some View {
        ForEach(Array(flight.supportedPeriods.enumerated()), id: \.offset) { _, period in
            Text(showsTimes
                ? WhereFormat.calendarFlightPeriod(period, calendar: calendar)
                : DateRangeFormatting.abbreviated(
                    start: period.start,
                    end: period.end,
                    calendar: calendar,
                ))
        }
        if arrival.isTimingUncertain {
            Text(.flightStatusUncertainTitle)
            Text(String(localized: .flightStatusGroundObserved(
                WhereFormat.calendarFlightTime(arrival.firstGroundAt, calendar: calendar),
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
