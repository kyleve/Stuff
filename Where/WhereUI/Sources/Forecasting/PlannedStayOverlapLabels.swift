import Foundation
import SFSafeSymbols
import SwiftUI
import WhereCore

/// Both the itinerary and the editor show one label per travel date and
/// retain any separate warnings about other plans.
struct PlannedStayOverlapLabels: View {
    let overlaps: [PlannedStayOverlap]
    let calendar: Calendar

    var body: some View {
        ForEach(overlaps.travelDays, id: \.self) { day in
            Label(WhereFormat.travelDay(day, calendar: calendar), systemSymbol: .airplane)
        }
        if overlaps.hasDefiniteOverlap {
            Label(
                String(localized: .plannedStaysDefiniteOverlap),
                systemSymbol: .rectangleOnRectangle,
            )
        }
        if overlaps.hasPossibleOverlap {
            Label(String(localized: .plannedStaysPossibleOverlap), systemSymbol: .rectangleDashed)
        }
    }
}

extension [PlannedStayOverlap] {
    func forStay(_ id: PlannedStay.ID) -> Self {
        filter { $0.firstStayID == id || $0.secondStayID == id }
    }

    var travelDays: [CalendarDay] {
        let dates = compactMap { overlap -> CalendarDay? in
            switch overlap.kind {
                case let .travelDay(day): day
                case .definite, .possible: nil
            }
        }
        return Set(dates).sorted()
    }

    var hasDefiniteOverlap: Bool {
        contains {
            switch $0.kind {
                case .definite: true
                case .travelDay, .possible: false
            }
        }
    }

    var hasPossibleOverlap: Bool {
        contains {
            switch $0.kind {
                case .possible: true
                case .travelDay, .definite: false
            }
        }
    }
}

extension WhereFormat {
    fileprivate static func travelDay(_ day: CalendarDay, calendar: Calendar) -> String {
        let date = plannedStayWindow(.init(exact: day), calendar: calendar)
        return String(localized: .plannedStaysTravelDay(date))
    }
}

#if DEBUG
    #Preview {
        let report = PlannedStaysView.sharedDayReport()
        Form {
            PlannedStayOverlapLabels(
                overlaps: report.forecasts.planning.overlaps(asOf: report.forecasts.today),
                calendar: report.calendar,
            )
        }
        .whereBroadwayRoot()
    }
#endif
