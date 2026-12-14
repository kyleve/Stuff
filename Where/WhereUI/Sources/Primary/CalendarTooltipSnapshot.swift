#if DEBUG
    import BroadwayUI
    import RegionKit
    import SnapshotKit
    import SwiftUI
    import WhereCore

    /// The production host draws over live calendar bands. A bounded viewport
    /// exercises the scrolling fallback at AX5 and both directions of the tip.
    struct CalendarTooltipSnapshot: View, SnapshotProviding {
        enum Scale: CaseIterable {
            case day
            case month
        }

        let scale: Scale
        private let report: YearReportModel
        private let months: [CalendarMonth]
        private let selected: CalendarMonth
        private let day: CalendarDay
        @Environment(\.stylesheet) private var stylesheet
        @AccessibilityFocusState private var focusedTarget: CalendarPresentationState.Target?
        @State private var target: BTooltipTarget<CalendarDay>?

        init(scale: Scale) {
            self.scale = scale
            let report = PreviewSupport.interruptedStayYearReportModel()
            self.report = report
            guard let flight = report.completedFlights.first, let year = report.report else {
                preconditionFailure("Travel inspection requires a completed flight")
            }
            let day = CalendarDay(from: flight.startedAt, in: report.calendar)
            self.day = day
            report.setEvidenceByDay([day: [
                Evidence(
                    kind: .planeTicket,
                    capturedAt: flight.startedAt,
                    note: nil,
                    contentType: .pdf,
                ),
                Evidence(
                    kind: .email,
                    capturedAt: flight.startedAt,
                    note: nil,
                    contentType: .plainText,
                ),
            ]])
            do {
                let months = try year.calendarMonths(
                    calendar: report.calendar,
                    referenceDate: report.referenceDate,
                    evidenceDays: report.evidenceDayKeys,
                    flightDays: report.flightDayKeys,
                )
                guard let selected = months.first(where: { $0.month == day.month }) else {
                    preconditionFailure("No month contains the selected day")
                }
                self.months = months
                self.selected = selected
            } catch {
                preconditionFailure("Invalid calendar fixture: \(error)")
            }
            _target = State(initialValue: BTooltipTarget(selection: day))
        }

        var body: some View {
            Group {
                switch scale {
                    case .day:
                        MonthGridView(month: selected, focusedRegion: nil, report: report)
                            .overlayPreferenceValue(CalendarDayFrames.self) { frames in
                                if let anchor = frames[day] {
                                    highlighted(anchor)
                                }
                            }
                    case .month:
                        overview
                }
            }
            .padding()
            .frame(maxWidth: .infinity)
            .frame(height: 670, alignment: scale == .day ? .top : .bottom)
            .clipped()
            .background(.background)
            .whereTooltipContainer()
        }

        private func highlighted(_ anchor: Anchor<CGRect>) -> some View {
            GeometryReader { proxy in
                let rect = proxy[anchor]
                let radius = switch scale {
                    case .day: stylesheet.calendar.regionBand.cornerRadius
                    case .month: stylesheet.calendar.overview.cornerRadius
                }
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(.tint)
                    .frame(width: rect.width, height: rect.height)
                    .tooltip(target: $target) { day in
                        switch scale {
                            case .day:
                                CalendarDayTooltip(
                                    day: day,
                                    month: selected,
                                    report: report,
                                    focusedRegion: nil,
                                    previous: nil,
                                    next: nil,
                                    openAttachments: { _ in },
                                    close: { target = nil },
                                )
                            case .month:
                                CalendarMonthTooltip(
                                    month: selected,
                                    report: report,
                                    focusedRegion: nil,
                                    isAvailable: true,
                                    showMonth: {},
                                    openAttachments: { _ in },
                                    close: { target = nil },
                                )
                        }
                    }
                    .position(x: rect.midX, y: rect.midY)
            }
        }

        private var overview: some View {
            CalendarOverviewGrid(
                months: Array(months.prefix(selected.month)),
                availableMonths: months,
                estimateMonth: nil,
                report: report,
                focusedRegion: nil,
                forecasts: [],
                presentation: CalendarPresentationState(mode: .overview),
                focusedTarget: $focusedTarget,
                onInspect: { _ in },
                onExpand: { _ in },
            )
            .overlayPreferenceValue(CalendarZoomFrames.self) { frames in
                if let anchor = frames[.overview]?[.tile(.month(selected.firstCalendarDay))] {
                    highlighted(anchor)
                }
            }
        }

        static var snapshots: [SnapshotCase] {
            for scale in Scale.allCases {
                for reduced in [false, true] {
                    let name = scale == .day ? "Day" : "Month"
                    whereThemeSnapshot(
                        name: name + (reduced ? "ReduceTransparency" : ""),
                        configurations: reduced ? .componentLightDark : .componentLightDark +
                            [.init(dynamicType: .accessibility5)],
                        measurementReadiness: .immediate,
                    ) {
                        CalendarTooltipSnapshot(scale: scale)
                            .bTraitOverrides { traits, overrides in
                                var accessibility = traits.accessibility
                                accessibility.isReduceTransparencyEnabled = reduced
                                overrides.accessibility = accessibility
                            }
                    }
                }
            }
        }
    }

    #Preview {
        CalendarTooltipSnapshot.snapshotPreviews
    }
#endif
