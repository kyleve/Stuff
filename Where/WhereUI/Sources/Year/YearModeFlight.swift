import RegionKit
import SwiftUI
import WhereCore
import WherePresentation

/// The same recorded columns in two coordinate systems. Resolve ordinals, lane
/// order and tints once so the canvas only interpolates rectangles.
struct YearModeFlight {
    struct Mark {
        let day: CalendarDay
        let region: Region
        let tint: Color
        let source: CGRect
        let destination: CGRect

        func frame(at progress: CGFloat) -> CGRect {
            CGRect(
                x: source.minX + (destination.minX - source.minX) * progress,
                y: source.minY + (destination.minY - source.minY) * progress,
                width: source.width + (destination.width - source.width) * progress,
                height: source.height + (destination.height - source.height) * progress,
            )
        }
    }

    let marks: [Mark]

    init?(departure: YearModeTransition.Departure, destination: YearModeTransition.Endpoint) {
        let months: [CalendarDay: CGRect]
        let band: YearRibbonBandFrame
        let toTimeline: Bool
        switch (departure.source, destination) {
            case let (.overview(frames), .ribbon(frame)):
                months = frames
                band = frame
                toTimeline = true
            case let (.ribbon(frame), .overview(frames)):
                months = frames
                band = frame
                toTimeline = false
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
            guard let tile = months[first], departure.viewport.contains(tile),
                  tile.width > 0, tile.height >= band.bounds.height else { continue }
            let date = day.startOfDay(in: calendar)
            guard let ordinal = calendar.ordinality(of: .day, in: .year, for: date),
                  let count = calendar.range(of: .day, in: .month, for: date)?.count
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
                // Keep empty dates at full width, including those before the first trip.
                let width = tile.width / CGFloat(count)
                let overview = CGRect(
                    x: tile.minX + CGFloat(day.day - 1) * width,
                    y: tile.midY - band.bounds.height / 2 + segment.minY,
                    width: width,
                    height: segment.height,
                )
                marks.append(Mark(
                    day: day,
                    region: region,
                    tint: input.styles.style(for: region).tint,
                    source: toTimeline ? overview : ribbon,
                    destination: toTimeline ? ribbon : overview,
                ))
            }
        }
        guard !marks.isEmpty else { return nil }
        self.marks = marks
    }
}
