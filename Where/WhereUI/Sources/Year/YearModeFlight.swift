import RegionKit
import SwiftUI
import WhereCore
import WherePresentation

/// The same dates at both ends. Calendar is always zero, Timeline always one,
/// so the return trip retraces the same path, including the fold into weeks.
struct YearModeFlight {
    struct Mark {
        let day: CalendarDay
        let region: Region
        let tint: Color
        let overview: CGRect
        let ribbon: CGRect

        func frame(at progress: CGFloat, bandMidY: CGFloat, spread: CGFloat) -> CGRect {
            // Expand every lane around the same center to keep shared days joined.
            CGRect(
                x: overview.minX + (ribbon.minX - overview.minX) * progress,
                y: overview.minY * (1 - progress) + bandMidY * progress
                    + (ribbon.minY - bandMidY) * spread,
                width: overview.width + (ribbon.width - overview.width) * progress,
                height: overview.height * (1 - progress) + ribbon.height * spread,
            )
        }
    }

    let marks: [Mark]
    let bandBounds: CGRect

    init?(departure: YearModeTransition.Departure, destination: YearModeTransition.Endpoint) {
        let months: YearOverviewFrames.Value
        let band: YearRibbonBandFrame
        switch (departure.source, destination) {
            case let (.overview(frames), .ribbon(frame)),
                 let (.ribbon(frame), .overview(frames)):
                months = frames
                band = frame
            case (.overview, .overview), (.ribbon, .ribbon): return nil
        }
        let input = departure.input
        guard band.year == input.report.year, !band.bounds.isEmpty,
              departure.viewport.contains(band.bounds) else { return nil }

        let calendar = input.calendar
        let daysInYear = calendar.dayCount(ofYear: band.year)
        var marks: [Mark] = []
        for record in input.report.days where record.day.year == band.year {
            let day = record.day
            let first = CalendarDay(year: band.year, month: day.month, day: 1)
            guard let month = months[first], departure.viewport.contains(month.tile),
                  let cell = month.cell(day: day.day) else { continue }
            let date = day.startOfDay(in: calendar)
            guard let ordinal = calendar.ordinality(of: .day, in: .year, for: date)
            else { continue }
            let regions = Region.inCanonicalOrder(record.regions)
            for (lane, region) in regions.enumerated() {
                let segment = YearRibbonLayout.segmentRect(
                    ordinal: ordinal,
                    daysInYear: daysInYear,
                    size: band.bounds.size,
                    lane: lane,
                    laneCount: regions.count,
                )
                let ribbon = segment.offsetBy(dx: band.bounds.minX, dy: band.bounds.minY)
                let height = cell.height / CGFloat(regions.count)
                let overview = CGRect(
                    x: cell.minX,
                    y: cell.minY + CGFloat(lane) * height,
                    width: cell.width,
                    height: height,
                )
                marks.append(Mark(
                    day: day,
                    region: region,
                    tint: input.styles.style(for: region).tint,
                    overview: overview,
                    ribbon: ribbon,
                ))
            }
        }
        guard !marks.isEmpty else { return nil }
        self.marks = marks
        bandBounds = band.bounds
    }
}
