import AccessibilitySnapshotParser
import BroadwayCore
import BroadwayUI
import RegionKit
import SnapshotKit
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
import WherePresentation
@_spi(Testing) @testable import WhereUI

extension YearModeFlight {
    fileprivate var marks: [Mark] {
        months.flatMap(\.marks)
    }
}

@MainActor
@Suite(.serialized)
struct YearViewTests {
    private func grid(
        _ tile: CGRect,
        leadingBlanks: Int,
        dayCount: Int = 31,
        direction: LayoutDirection = .leftToRight,
    ) -> YearOverviewMonth {
        YearOverviewMonth(
            tile: tile,
            dayCount: dayCount,
            leadingBlanks: leadingBlanks,
            columns: 7,
            padding: 2,
            spacing: 1,
            dayHeight: 10,
            direction: direction,
        )
    }

    @Test func lastWeekMirrorsColumnsWithoutMovingTheRow() throws {
        let tile = CGRect(x: 20, y: 120, width: 150, height: 100)
        let left = grid(tile, leadingBlanks: 6)
        let right = grid(tile, leadingBlanks: 6, direction: .rightToLeft)
        let a = try #require(left.cell(day: 31))
        let b = try #require(right.cell(day: 31))
        #expect(a.minY == b.minY)
        #expect(a.maxY == tile.maxY - left.padding)
        #expect(a.midX < b.midX)
        #expect(a.midX + b.midX == 2 * tile.midX)
    }

    @Test func recordedDaysTravelInBothDirectionsWithoutClosingGaps() throws {
        let first = CalendarDay(year: 2026, month: 8, day: 1)
        let shared = first.adding(days: 14)
        let input = YearModeTransition.Input(
            report: YearReport(year: 2026, days: [
                DayPresence(day: shared.adding(days: -1), regions: [.california]),
                DayPresence(day: shared, regions: [.newYork, .california]),
                DayPresence(day: shared.adding(days: 3), regions: [.newYork]),
            ], totals: [.california: 2, .newYork: 2]),
            calendar: Calendar(identifier: .gregorian),
            styles: .default,
            motion: WhereStylesheet.default.yearModePicker.motion,
        )
        let viewport = CGRect(x: 8, y: 20, width: 400, height: 500)
        let tile = CGRect(x: 20, y: 120, width: 150, height: 100)
        let overview = YearModeTransition.Endpoint.overview([first: grid(tile, leadingBlanks: 6)])
        let ribbon = YearModeTransition.Endpoint.ribbon(YearRibbonBandFrame(
            year: 2026,
            bounds: CGRect(x: 16, y: 32, width: 365, height: 10),
        ))
        let there = try #require(YearModeFlight(
            departure: .init(input: input, source: overview, viewport: viewport),
            destination: ribbon,
        ))
        let back = try #require(YearModeFlight(
            departure: .init(input: input, source: ribbon, viewport: viewport),
            destination: overview,
        ))
        #expect(there.marks.map(\.overview) == back.marks.map(\.overview))
        #expect(there.marks.map(\.folded) == back.marks.map(\.folded))
        #expect(there.marks.map(\.ribbon) == back.marks.map(\.ribbon))
        let lanes = there.marks.filter { $0.day == shared }
        #expect(lanes.map(\.region) == Region.inCanonicalOrder([.california, .newYork]))
        #expect(lanes.map(\.tint) == lanes.map { input.styles.style(for: $0.region).tint })
        // Saturday is the last column. The next recorded day wraps to a new row.
        #expect(lanes.map(\.overview) == [
            CGRect(x: 148, y: 175, width: 20, height: 5),
            CGRect(x: 148, y: 180, width: 20, height: 5),
        ])
        #expect(there.marks.last?.overview == CGRect(x: 64, y: 186, width: 20, height: 10))
        #expect(lanes.map(\.ribbon) == [
            CGRect(x: 242, y: 32, width: 1, height: 5),
            CGRect(x: 242, y: 37, width: 1, height: 5),
        ])
        // August 16 has no visit. The plan for August 17 is absent from recorded presence.
        #expect(there.marks.count == 4)
        #expect(there.marks.last?.ribbon.minX == 245)
        let next = try #require(there.marks.last)
        let saturday = try #require(lanes.first)
        #expect(tile.contains(saturday.folded))
        #expect(saturday.folded.minY == next.folded.minY)
        #expect(abs(next.folded.minX - saturday.folded.maxX - 2 * next.folded.width) < 0.001)
        let band = there.bandBounds
        let start = input.motion.pose(month: shared.month, at: 0)
        let end = input.motion.pose(month: shared.month, at: 1)
        for mark in there.marks {
            #expect(mark.frame(at: start, band: band) == mark.overview)
            #expect(mark.frame(at: end, band: band) == mark.ribbon)
        }

        try #require(lanes.count == 2)
        for step in 0 ... 100 {
            let pose = input.motion.pose(month: shared.month, at: Double(step) / 100)
            let top = lanes[0].frame(at: pose, band: band)
            let bottom = lanes[1].frame(at: pose, band: band)
            #expect(top.height > 0)
            #expect(abs(top.maxY - bottom.minY) < 0.001)
            #expect(top.minX == bottom.minX)
            #expect(top.maxX == bottom.maxX)
            if pose.compression != 0 {
                #expect(top.minX == saturday.ribbon.minX)
                #expect(top.width == saturday.ribbon.width)
                #expect(abs(top.union(bottom).midY - band.midY) < 0.001)
            }
        }
    }

    @Test func leapDayUsesTheWholeYearAndOnlyFullyVisibleTranslatedTiles() throws {
        let january = CalendarDay(year: 2028, month: 1, day: 1)
        let february = CalendarDay(year: 2028, month: 2, day: 1)
        let leapDay = february.adding(days: 28)
        let viewport = CGRect(x: 8, y: 40, width: 400, height: 350)
        let tiles = YearOverviewFrames.translated(
            [
                january: CGRect(x: 56, y: 128, width: 290, height: 100),
                february: CGRect(x: 56, y: 236, width: 290, height: 100),
            ],
            content: CGRect(x: 32, y: 120, width: 400, height: 900),
            viewport: viewport,
            offset: CGPoint(x: 0, y: 16),
        )
        #expect(tiles == [february: CGRect(x: 32, y: 140, width: 290, height: 100)])
        let input = YearModeTransition.Input(
            report: YearReport(year: 2028, days: [
                DayPresence(day: january, regions: [.california]),
                DayPresence(day: leapDay, regions: [.newYork]),
            ], totals: [.california: 1, .newYork: 1]),
            calendar: Calendar(identifier: .gregorian),
            styles: .default,
            motion: WhereStylesheet.default.yearModePicker.motion,
        )
        let frame = CGRect(x: 20, y: 64, width: 366, height: 10)
        let month = try grid(#require(tiles[february]), leadingBlanks: 2, dayCount: 29)
        let departure = YearModeTransition.Departure(
            input: input,
            source: .overview([february: month]),
            viewport: viewport,
        )
        let flight = try #require(YearModeFlight(
            departure: departure,
            destination: .ribbon(.init(year: 2028, bounds: frame)),
        ))
        #expect(flight.marks.map(\.day) == [leapDay])
        let folded = try #require(flight.marks.first?.folded)
        #expect(abs(folded.maxX - input.motion.foldedBand(in: month.grid).maxX) < 0.001)
        #expect(flight.marks.first?.overview == CGRect(x: 116, y: 217, width: 40, height: 10))
        #expect(flight.marks.first?.ribbon == CGRect(x: 79, y: 64, width: 1, height: 10))
        #expect(YearModeFlight(
            departure: departure,
            destination: .ribbon(.init(year: 2027, bounds: frame)),
        ) == nil)
    }

    @Test func lateMeasurementsAndCompletionsCannotReviveAnInterruptedSwitch() {
        let transition = YearModeTransition(mode: .calendar)
        let input = YearModeTransition.Input(
            report: PreviewSupport.sampleReport(),
            calendar: Calendar(identifier: .gregorian),
            styles: .default,
            motion: WhereStylesheet.default.yearModePicker.motion,
        )
        let year = input.report.year
        let first = CalendarDay(year: year, month: 1, day: 1)
        let january = grid(CGRect(x: 20, y: 100, width: 120, height: 100), leadingBlanks: 0)
        let months = YearModeTransition.Endpoint.overview([first: january])
        let band = YearModeTransition.Endpoint.ribbon(.init(
            year: year,
            bounds: CGRect(x: 20, y: 36, width: 320, height: 18),
        ))
        transition.measureBounds(CGRect(x: 0, y: 0, width: 375, height: 540))
        transition.measurePicker(top: 475)
        transition.measure(months, in: transition.opening)
        let missing = YearModeTransition.Opening(mode: .timeline)
        transition.select(missing, input: input)
        transition.finish(missing)
        transition.measure(band, in: missing)
        #expect(transition.phase == nil)

        let reverse = YearModeTransition.Opening(mode: .calendar)
        transition.scroll(.animating, in: missing)
        transition.select(reverse, input: input)
        transition.measure(months, in: reverse)
        guard case .moving = transition.phase else {
            Issue.record("The current opening must use its own measured geometry")
            return
        }
        transition.measure(.overview([
            first: january,
            first.adding(days: 31): grid(
                CGRect(x: 150, y: 100, width: 120, height: 100),
                leadingBlanks: 3,
            ),
        ]), in: reverse)
        #expect(transition.flight?.marks.allSatisfy { $0.day.month == 1 } == true)
        let latest = YearModeTransition.Opening(mode: .timeline)
        transition.select(latest, input: input)
        transition.finish(reverse)
        transition.measure(band, in: missing)
        #expect(transition.endpoint == nil)
        guard case .fading = transition.phase else {
            Issue.record("A rapid reversal must leave just the live screens")
            return
        }
        transition.finish(latest)
        #expect(transition.opening == latest)
        #expect(transition.phase == nil)

        transition.measure(band, in: latest)
        let scrolling = YearModeTransition.Opening(mode: .calendar)
        transition.select(scrolling, input: input)
        transition.measure(months, in: scrolling)
        #expect(transition.flight != nil)
        transition.scroll(.interacting, in: scrolling)
        #expect(transition.flight == nil)
        #expect(transition.phase != nil)
        transition.finish(scrolling)
        transition.scroll(.idle, in: scrolling)
        transition.scroll(.animating, in: scrolling)
        let duringScroll = YearModeTransition.Opening(mode: .timeline)
        transition.select(duringScroll, input: input)
        transition.measure(band, in: duringScroll)
        #expect(transition.flight == nil)
    }

    @Test(arguments: [false, true])
    func mountedPickerRoundTrip(reduceMotion: Bool) async throws {
        try await exerciseMountedPicker(reduceMotion: reduceMotion, interrupt: false)
    }

    @Test func mountedOverviewAndRibbonInterruptImmediately() async throws {
        try await exerciseMountedPicker(reduceMotion: false, interrupt: true)
    }

    private func exerciseMountedPicker(reduceMotion: Bool, interrupt: Bool) async throws {
        let report = PreviewSupport.loadedYearReportModel()
        report.preferences.setCalendarOverview(true, forKey: .year)
        let transition = YearModeTransition(mode: .calendar)
        var drawnFrames: [Double] = []
        let root = YearView(report: report, transition: transition)
            .onPreferenceChange(YearModeDrawingProgress.self) { progress in
                if let progress {
                    drawnFrames.append(progress)
                }
            }
            .bTraitOverrides { _, overrides in
                overrides.accessibility = BAccessibility(isReduceMotionEnabled: reduceMotion)
            }
            .environment(\.scenePhase, .active)
            .whereTooltipContainer()
            .whereBroadwayRoot()
            .bScrollRestorationScope()
        try await show(UIHostingController(rootView: root)) { host in
            host.view.window?.layer.speed = 1
            @MainActor func select(_ mode: YearMode) throws {
                let control = try #require(button(mode, in: host.view))
                if let button = control as? UIControl {
                    button.sendActions(for: .touchUpInside)
                } else {
                    try #require(control.accessibilityActivate())
                }
            }
            @MainActor func moving() -> Bool {
                transition.flight != nil
            }
            @MainActor func fading() -> Bool {
                switch transition.phase {
                    case .fading: true
                    case .moving, .awaitingDestination, nil: false
                }
            }
            let first = CalendarDay(year: report.selectedYear, month: 1, day: 1)
            let january = WhereFormat.calendarMonthAndYear(
                first.startOfDay(in: report.calendar),
                calendar: report.calendar,
            )
            @MainActor func overviewIsReady() -> Bool {
                // With Reduce Motion, the live calendar still has to lay out.
                // Its flight-only preference is deliberately disabled.
                guard let viewport = transition.viewport, !viewport.isEmpty,
                      let picker = button(.calendar, in: host.view) else { return false }
                let bounds = host.view.convert(host.view.bounds, to: nil)
                return (reduceMotion || transition.endpoint?.mode == .calendar)
                    && HostedAccessibility.objects(in: host.view).contains {
                        $0.accessibilityLabel?.hasPrefix(january) == true
                            && !$0.accessibilityFrame.isEmpty
                            && bounds.contains($0.accessibilityFrame)
                            && $0.accessibilityFrame.maxY < picker.accessibilityFrame.minY
                    }
            }
            try await waitForHostedState("Measured overview", in: host.view, until: overviewIsReady)
            #expect(transition.phase == nil)
            if !interrupt {
                for mode in [YearMode.timeline, .calendar] {
                    drawnFrames.removeAll()
                    try select(mode)
                    if reduceMotion {
                        #expect(fading())
                    } else {
                        try await waitForHostedState(
                            "Shared days moving to \(mode)",
                            in: host.view,
                            until: moving,
                        )
                        #expect(transition.flight?.marks.contains { $0.day == first } == true)
                    }
                    try await waitForAsync { transition.phase == nil }
                    if reduceMotion {
                        #expect(drawnFrames.isEmpty)
                    } else {
                        #expect(drawnFrames.contains { $0 > 0 && $0 < 1 })
                    }
                    #expect(transition.opening.mode == mode)
                    #expect(button(mode, in: host.view)?.accessibilityTraits
                        .contains(.selected) == true)
                    switch mode {
                        case .calendar:
                            try await waitForHostedState(
                                "Restored overview",
                                in: host.view,
                                until: overviewIsReady,
                            )
                        case .timeline:
                            guard case let .ribbon(frame) = transition.endpoint else {
                                Issue.record("Timeline must expose the pinned combined ribbon")
                                return
                            }
                            #expect(!frame.bounds.isEmpty)
                            #expect(transition.viewport?.contains(frame.bounds) == true)
                    }
                }
                return
            }
            try select(.timeline)
            try await waitForHostedState("Drawing before reversal", in: host.view, until: moving)
            try select(.calendar)
            #expect(!moving())
            try await waitForAsync { transition.phase == nil }
            #expect(transition.opening.mode == .calendar)
            #expect(navigationControllers(in: host).count == 1)
            try await waitForHostedState("Remeasured overview after reversal", in: host.view) {
                transition.endpoint?.mode == .calendar
            }
            try select(.timeline)
            try await waitForHostedState("Drawing before resize", in: host.view, until: moving)
            host.view.frame.size.width -= 40
            host.view.layoutIfNeeded()
            try await waitForHostedState("Resize cancels the drawing", in: host.view, until: fading)
            #expect(transition.opening.mode == .timeline)
            #expect(button(.calendar, in: host.view) != nil)
            try await waitForAsync { transition.phase == nil }
            try select(.calendar)
            try await waitForHostedState("Drawing before forecast", in: host.view, until: moving)
            report.forecasts.setPlanning(PlanningSnapshot(stays: [], homeRegion: .california))
            try await waitForHostedState(
                "Forecast cancels the drawing",
                in: host.view,
                until: fading,
            )
            #expect(transition.opening.mode == .calendar)
            #expect(button(.timeline, in: host.view) != nil)
        }
    }

    @Test func bottomSelectorAndSelectedModeSurviveEveryFoldLayout() async throws {
        let world = try await WhereFlyoverWorld.build()
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            YearView(report: world.report)
        }.bScrollRestorationScope())
        host.safeAreaRegions = []
        try await show(host) { controller in
            controller.view.window?.layer.speed = 1
            var retainedMode = YearMode.calendar
            for pose in SnapshotConfiguration.DuoPose.allCases + [.outerPortrait] {
                try await AdaptivePaneTestSupport.resize(controller, state: state, to: pose)
                try await waitForAsync {
                    button(retainedMode, in: controller.view)?.accessibilityTraits
                        .contains(.selected) == true
                }
                for mode in [YearMode.calendar, .timeline] {
                    try await waitForAsync { self.button(mode, in: controller.view) != nil }
                    let button = try #require(self.button(mode, in: controller.view))
                    if let control = button as? UIControl {
                        control.sendActions(for: .touchUpInside)
                    } else {
                        try #require(button.accessibilityActivate())
                    }
                    try await waitForAsync {
                        self.button(mode, in: controller.view)?.accessibilityTraits
                            .contains(.selected) == true
                            && navigationControllers(in: controller)
                            .contains { $0.navigationBar.topItem?.title == mode.title }
                    }
                    #expect(navigationControllers(in: controller).count == 1)
                }
                retainedMode = .timeline
                // Timeline is selected before the next resize; the same view owns it.
                #expect(button(.timeline, in: controller.view)?.accessibilityTraits
                    .contains(.selected) == true)
            }
        }
    }

    private func button(_ mode: YearMode, in view: UIView) -> NSObject? {
        HostedAccessibility.objects(in: view).first {
            $0.accessibilityLabel == mode.title && $0.accessibilityTraits.contains(.button)
                && $0.accessibilityFrame.intersects(view.convert(view.bounds, to: nil))
        }
    }

    private func navigationControllers(in controller: UIViewController)
        -> [UINavigationController]
    {
        (controller as? UINavigationController).map { [$0] } ?? controller.children
            .flatMap { navigationControllers(in: $0) }
    }
}
