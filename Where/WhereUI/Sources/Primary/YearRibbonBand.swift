import RegionKit
import SwiftUI
import WhereCore
import WherePresentation

struct YearViewCoordinateSpace: Hashable {}

/// Only the pinned combined band publishes a destination. Its bounds exclude
/// the surrounding header, month labels and reading brackets.
struct YearRibbonBandFrame: PreferenceKey, Equatable {
    let year: Int
    let bounds: CGRect
    static let defaultValue: Self? = nil

    static func reduce(value: inout Self?, nextValue: () -> Self?) {
        if let next = nextValue() {
            value = next
        }
    }
}

/// One calendar-proportional ribbon track, either combining every region into
/// per-day lanes or isolating one region for a non-color presentation.
struct YearRibbonBand: View {
    let days: [DayPresence]
    let year: Int
    let calendar: Calendar
    let isolatedRegion: Region?

    @Environment(\.stylesheet) private var stylesheet
    @Environment(\.regionStyles) private var regionStyles
    @Environment(\.timelineReading) private var reading

    var body: some View {
        let timeline = stylesheet.timeline
        let ribbon = timeline.ribbon

        ZStack(alignment: .leading) {
            Capsule()
                .fill(ribbon.track)

            Canvas { context, size in
                let daysInYear = calendar.dayCount(ofYear: year)
                for day in days {
                    let date = day.startOfDay(in: calendar)
                    guard let ordinal = calendar.ordinality(
                        of: .day,
                        in: .year,
                        for: date,
                    ) else { continue }

                    let regions = displayedRegions(for: day)
                    for (lane, region) in regions.enumerated() {
                        let rect = YearRibbonLayout.segmentRect(
                            ordinal: ordinal,
                            daysInYear: daysInYear,
                            size: size,
                            lane: lane,
                            laneCount: regions.count,
                        )
                        context.fill(
                            Path(rect),
                            with: .color(regionStyles.style(for: region).tint),
                        )
                    }
                }
            }
            .modifier(YearModeInk())
        }
        .clipShape(.capsule)
        .overlay {
            Capsule()
                .stroke(
                    ribbon.border,
                    lineWidth: ribbon.borderWidth,
                )
        }
        .frame(maxWidth: .infinity)
        .frame(height: ribbon.height)
        .overlay {
            if isolatedRegion == nil, let reading {
                YearRibbonPosition(year: year, calendar: calendar, reading: reading)
            }
        }
    }

    private func displayedRegions(for day: DayPresence) -> [Region] {
        if let isolatedRegion {
            day.regions.contains(isolatedRegion) ? [isolatedRegion] : []
        } else {
            Region.inCanonicalOrder(day.regions)
        }
    }
}

private struct YearRibbonPosition: View {
    let year: Int
    let calendar: Calendar
    let reading: TimelineReading
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let style = stylesheet.timeline.reading
        GeometryReader { proxy in
            let bounds = proxy.frame(in: .named(YearViewCoordinateSpace()))
            TimelineReadingAccent(stay: reading.current) { stay in
                YearRibbonBrackets(stay: stay, year: year, calendar: calendar, style: style)
                    .fill(.primary)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .preference(key: YearRibbonBandFrame.self, value: .init(year: year, bounds: bounds))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Keep the tips inside the exact date span, including at the ends of the
/// year. On a short visit the two arms meet without widening a single day.
private struct YearRibbonBrackets: Shape {
    let stay: RegionStint
    let year: Int
    let calendar: Calendar
    let style: WhereStylesheet.TimelineStyle.Reading

    func path(in rect: CGRect) -> Path {
        guard let span = YearRibbonLayout.stayRect(
            stay,
            year: year,
            calendar: calendar,
            size: rect.size,
        ) else { return Path() }
        let arm = min(style.bracketLength, span.width / 2)
        let thickness = min(style.bracketThickness, span.width / 2)
        var path = Path()
        for edge in [span.minX, span.maxX] {
            let isLeading = edge == span.minX
            let x = isLeading ? edge : edge - thickness
            let armX = isLeading ? edge : edge - arm
            for above in [true, false] {
                let y = above ? -style.bracketGap - style.bracketHeight : span.maxY + style
                    .bracketGap
                let armY = above ? y : y + style.bracketHeight - style.bracketThickness
                path.addRect(CGRect(x: x, y: y, width: thickness, height: style.bracketHeight))
                path.addRect(CGRect(x: armX, y: armY, width: arm, height: style.bracketThickness))
            }
        }
        return path
    }
}

#if DEBUG
    #Preview {
        let report = PreviewSupport.sampleReport()
        YearRibbonBand(
            days: report.days,
            year: report.year,
            calendar: Calendar(identifier: .gregorian),
            isolatedRegion: nil,
        )
        .padding()
        .whereBroadwayRoot()
    }
#endif
