import RegionKit
import SwiftUI
import WhereCore
import WherePresentation

/// The same dates at both ends. Calendar is always zero, Timeline always one,
/// so the return trip retraces the same path through each month's folded strip.
struct YearModeFlight {
    struct Mark {
        let day: CalendarDay
        let region: Region
        let tint: Color
        let overview: CGRect
        let folded: CGRect
        let ribbon: CGRect

        func frame(
            at pose: WhereStylesheet.YearModePickerStyle.Motion.MonthPose,
            band: CGRect,
        ) -> CGRect {
            if pose.fold == 0 {
                return overview
            }
            if pose.horizontal == 1 {
                guard pose.compression != 0 else { return ribbon }
                // Scale all lanes about the same center so shared days stay joined.
                let scale = max(0, 1 - pose.compression / band.height)
                return CGRect(
                    x: ribbon.minX,
                    y: band.midY + (ribbon.minY - band.midY) * scale,
                    width: ribbon.width,
                    height: ribbon.height * scale,
                )
            }

            func mix(
                _ start: CGFloat,
                _ strip: CGFloat,
                _ end: CGFloat,
                _ progress: CGFloat,
            ) -> CGFloat {
                let local = start + (strip - start) * pose.fold
                return local + (end - local) * progress
            }
            return CGRect(
                x: mix(overview.minX, folded.minX, ribbon.minX, pose.horizontal),
                y: mix(overview.minY, folded.minY, ribbon.minY, pose.vertical) + pose.offsetY,
                width: mix(overview.width, folded.width, ribbon.width, pose.horizontal),
                height: mix(overview.height, folded.height, ribbon.height, pose.vertical),
            )
        }
    }

    struct Month {
        let number: Int
        let marks: [Mark]
    }

    let months: [Month]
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
        var marks: [Int: [Mark]] = [:]
        for record in input.report.days where record.day.year == band.year {
            let day = record.day
            let first = CalendarDay(year: band.year, month: day.month, day: 1)
            guard let month = months[first], departure.viewport.contains(month.tile),
                  let cell = month.cell(day: day.day) else { continue }
            let date = day.startOfDay(in: calendar)
            guard let ordinal = calendar.ordinality(of: .day, in: .year, for: date)
            else { continue }
            let strip = input.motion.foldedBand(in: month.grid)
            let regions = Region.inCanonicalOrder(record.regions)
            for (lane, region) in regions.enumerated() {
                func segment(in bounds: CGRect, day: Int, count: Int) -> CGRect {
                    YearRibbonLayout.segmentRect(
                        ordinal: day,
                        daysInYear: count,
                        size: bounds.size,
                        lane: lane,
                        laneCount: regions.count,
                    ).offsetBy(dx: bounds.minX, dy: bounds.minY)
                }
                marks[day.month, default: []].append(Mark(
                    day: day,
                    region: region,
                    tint: input.styles.style(for: region).tint,
                    overview: segment(in: cell, day: 1, count: 1),
                    folded: segment(in: strip, day: day.day, count: month.dayCount),
                    ribbon: segment(in: band.bounds, day: ordinal, count: daysInYear),
                ))
            }
        }
        guard !marks.isEmpty else { return nil }
        self.months = marks.map { Month(number: $0.key, marks: $0.value) }
            .sorted { $0.number < $1.number }
        bandBounds = band.bounds
    }
}
