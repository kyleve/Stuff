import RegionKit
import SFSafeSymbols
import SwiftUI
import WhereCore

struct CalendarInspectionFacts: View {
    let facts: CalendarDayInspection
    let report: YearReportModel
    let focusedRegion: Region?
    let openAttachments: (CalendarDay) -> Void
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.spacing.medium) {
            CalendarInspectionLocations(facts: facts, focusedRegion: focusedRegion)
            ForEach(facts.flights) { flight in
                CalendarInspectionFlight(flight: flight, calendar: report.calendar)
            }
            if facts.attachmentCount > 0 {
                CalendarInspectionAttachmentAction(
                    facts: facts,
                    calendar: report.services.evidence.calendar,
                    openAttachments: openAttachments,
                )
            }
            CalendarInspectionStatus(
                report: report,
                focusedRegion: focusedRegion,
                hasAttachments: facts.attachmentCount > 0,
                hasFlights: !facts.flights.isEmpty,
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CalendarInspectionFlight: View {
    let flight: FlightAssessment
    let calendar: Calendar

    var body: some View {
        if let arrival = flight.progress.arrival {
            FlightJourneyDetails(
                flight: flight,
                arrival: arrival,
                calendar: calendar,
                showsObservationTimes: true,
            )
            .accessibilityElement(children: .combine)
        }
    }
}

private struct CalendarInspectionAttachmentAction: View {
    let facts: CalendarDayInspection
    let calendar: Calendar
    let openAttachments: (CalendarDay) -> Void

    var body: some View {
        let label = WhereFormat.calendarAttachmentAction(count: facts.attachmentCount)
        Button { openAttachments(facts.day) } label: {
            Label(label, systemSymbol: .paperclip)
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .accessibilityIdentifier("calendar.tooltip.attachments")
        .accessibilityLabel(WhereFormat.calendarBadgeAccessibility(
            badge: label,
            dates: WhereFormat.calendarInspectionDay(facts.day, calendar: calendar),
        ))
    }
}

#if DEBUG
    #Preview {
        let report = PreviewSupport.loadedYearReportModel()
        let month = PreviewSupport.calendarAccessibilityMonth(calendar: report.calendar)
        CalendarInspectionFacts(
            facts: CalendarDayInspection(cell: month.days[5], report: report, focusedRegion: nil),
            report: report,
            focusedRegion: nil,
            openAttachments: { _ in },
        )
        .whereBroadwayRoot()
    }
#endif
