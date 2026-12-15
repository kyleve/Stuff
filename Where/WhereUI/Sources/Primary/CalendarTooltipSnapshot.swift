#if DEBUG
    import BroadwayUI
    import SnapshotKit
    import SwiftUI
    import WhereCore

    /// The production host draws over live calendar bands. A bounded viewport
    /// exercises the scrolling fallback at AX5.
    struct CalendarTooltipSnapshot: View, SnapshotProviding {
        private let fixture: CalendarInspectionFixture
        private let month: CalendarMonth
        @State private var target: BTooltipTarget<CalendarDay>?

        init() {
            let fixture = CalendarInspectionFixture()
            self.fixture = fixture
            let report = fixture.report
            guard let year = report.report else {
                preconditionFailure("Travel inspection requires a loaded report")
            }
            do {
                let months = try year.calendarMonths(
                    calendar: report.calendar,
                    referenceDate: report.referenceDate,
                    evidenceDays: report.evidenceDayKeys,
                    flightDays: report.flightDayKeys,
                )
                guard let month = months.first(where: { $0.month == fixture.day.month }) else {
                    preconditionFailure("No month contains the selected day")
                }
                self.month = month
            } catch {
                preconditionFailure("Invalid calendar fixture: \(error)")
            }
            _target = State(initialValue: BTooltipTarget(selection: fixture.day))
        }

        var body: some View {
            MonthGridView(month: month, focusedRegion: nil, report: fixture.report)
                .overlayPreferenceValue(CalendarDayFrames.self) { frames in
                    if let anchor = frames[fixture.day] {
                        HighlightedDay(
                            anchor: anchor,
                            month: month,
                            report: fixture.report,
                            target: $target,
                        )
                    }
                }
                .padding()
                .frame(maxWidth: .infinity)
                .frame(height: 670, alignment: .top)
                .clipped()
                .background(.background)
                .whereTooltipContainer()
        }

        static var snapshots: [SnapshotCase] {
            for reduced in [false, true] {
                whereThemeSnapshot(
                    name: reduced ? "DayReduceTransparency" : "Day",
                    configurations: reduced ? .componentLightDark : .componentLightDark +
                        [.init(dynamicType: .accessibility5)],
                    measurementReadiness: .immediate,
                ) {
                    CalendarTooltipSnapshot()
                        .bTraitOverrides { traits, overrides in
                            var accessibility = traits.accessibility
                            accessibility.isReduceTransparencyEnabled = reduced
                            overrides.accessibility = accessibility
                        }
                }
            }
        }
    }

    private struct HighlightedDay: View {
        let anchor: Anchor<CGRect>
        let month: CalendarMonth
        let report: YearReportModel
        @Binding var target: BTooltipTarget<CalendarDay>?
        @Environment(\.stylesheet) private var stylesheet

        var body: some View {
            GeometryReader { proxy in
                let rect = proxy[anchor]
                RoundedRectangle(cornerRadius: stylesheet.calendar.regionBand.cornerRadius)
                    .strokeBorder(.tint)
                    .frame(width: rect.width, height: rect.height)
                    .tooltip(target: $target) { day in
                        CalendarDayTooltip(
                            day: day,
                            month: month,
                            report: report,
                            focusedRegion: nil,
                            previous: nil,
                            next: nil,
                            openAttachments: { _ in },
                            close: { target = nil },
                        )
                    }
                    .position(x: rect.midX, y: rect.midY)
            }
        }
    }

    #Preview {
        CalendarTooltipSnapshot.snapshotPreviews
    }
#endif
