import Foundation

/// Two plans sharing future days. An exact change of destination is a
/// travel day, even though both plans count the shared date.
public struct PlannedStayOverlap: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case travelDay(CalendarDay)
        case definite(ClosedRange<CalendarDay>)
        case possible
    }

    public let firstStayID: PlannedStay.ID
    public let secondStayID: PlannedStay.ID
    public let possibleRange: ClosedRange<CalendarDay>
    public let kind: Kind

    public var certainRange: ClosedRange<CalendarDay>? {
        switch kind {
            case let .travelDay(day): day ... day
            case let .definite(range): range
            case .possible: nil
        }
    }

    init(
        first: PlannedStay,
        second: PlannedStay,
        possibleRange: ClosedRange<CalendarDay>,
        certainRange: ClosedRange<CalendarDay>?,
    ) {
        firstStayID = first.id
        secondStayID = second.id
        self.possibleRange = possibleRange

        // Clipping a longer overlap to future dates can leave just one day.
        // Only a shared departure and arrival in the original plans qualify.
        if first.region != second.region, first.longestRange != second.longestRange,
           (first.departure.isExact && first.departure == second.arrival)
           || (second.departure.isExact && second.departure == first.arrival)
        {
            kind = .travelDay(possibleRange.lowerBound)
        } else if let certainRange {
            kind = .definite(certainRange)
        } else {
            kind = .possible
        }
    }
}
