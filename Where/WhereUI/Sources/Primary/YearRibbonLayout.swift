import Foundation
import WhereCore

/// Maps a calendar day and region lane to its exact proportional rectangle in
/// the year ribbon, preserving unrecorded days as visible gaps.
enum YearRibbonLayout {
    static func stayRect(
        _ stay: RegionStint,
        year: Int,
        calendar: Calendar,
        size: CGSize,
    ) -> CGRect? {
        guard size.width > 0, size.height > 0,
              calendar.component(.year, from: stay.start) == year,
              calendar.component(.year, from: stay.end) == year,
              let first = calendar.ordinality(of: .day, in: .year, for: stay.start),
              let last = calendar.ordinality(of: .day, in: .year, for: stay.end),
              first <= last else { return nil }
        let days = calendar.dayCount(ofYear: year)
        func column(_ ordinal: Int) -> CGRect {
            segmentRect(ordinal: ordinal, daysInYear: days, size: size, lane: 0, laneCount: 1)
        }
        return column(first).union(column(last))
    }

    static func segmentRect(
        ordinal: Int,
        daysInYear: Int,
        size: CGSize,
        lane: Int,
        laneCount: Int,
    ) -> CGRect {
        let dayWidth = size.width / CGFloat(daysInYear)
        let laneHeight = size.height / CGFloat(laneCount)
        return CGRect(
            x: CGFloat(ordinal - 1) * dayWidth,
            y: CGFloat(lane) * laneHeight,
            width: dayWidth,
            height: laneHeight,
        )
    }
}
