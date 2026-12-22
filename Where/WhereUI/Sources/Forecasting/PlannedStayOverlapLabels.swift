import Foundation
import SFSafeSymbols
import SwiftUI
import WhereCore

/// Both the itinerary and the editor show one label per travel date and
/// retain any separate warnings about other plans.
struct PlannedStayOverlapLabels: View {
    let overlaps: [PlannedStayOverlap]
    let calendar: Calendar
    var move: PlannedStayEditorModel.Feedback.Move?

    var body: some View {
        let nudge = move.flatMap { move in
            overlaps.forStay(move.neighbor).travelDays.contains(move.day) ? move : nil
        }
        ForEach(overlaps.travelDays, id: \.self) { day in
            Label {
                Text(WhereFormat.travelDay(day, calendar: calendar))
            } icon: {
                if let nudge, nudge.day == day {
                    MovingTravelDayAirplane(move: nudge)
                } else {
                    Image(systemSymbol: .airplane)
                }
            }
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

private struct MovingTravelDayAirplane: View {
    let move: PlannedStayEditorModel.Feedback.Move
    @Environment(\.stylesheet.plannedStayMotion) private var motion

    var body: some View {
        // The row is keyed by date. If it mounts late, pick up this edit's motion
        // where it is, without replaying the whole nudge.
        TimelineView(.animation) { _ in
            let progress = min(1, move.started.duration(to: .now) / motion.nudge)
            let distance = motion.distance * sin(.pi * progress)
            let shift = move.direction == .later ? distance : -distance
            // Equal and opposite insets follow reading order and keep the same icon slot.
            Image(systemSymbol: .airplane)
                .padding(.leading, shift)
                .padding(.trailing, -shift)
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
