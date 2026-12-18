import AccessibilitySnapshotParser
import BroadwayCore
import BroadwayUI
import SwiftUI
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
@Suite(.serialized)
struct CalendarContentViewTests {
    @Test func monthTapZoomsDirectlyAndInspectDaysRetargetsOneCard() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let inspection = CalendarInspection()
        let initial = inspection.liftTrigger
        let july = CalendarDay(year: report.selectedYear, month: 7, day: 1)
        let host = UIHostingController(rootView: NavigationStack {
            CalendarContentView(
                report: report,
                showsEstimateCard: false,
                inspection: inspection,
                initialMode: .overview,
            )
        }
        .whereTooltipContainer()
        .whereBroadwayRoot())
        try await show(host) { host in
            try await waitForCalendar("July tile") {
                isEnabled("Show Months", in: host.view)
                    && isVisible("July", in: host.view, expanded: false)
            }
            try activate(#require(element("July", in: host.view)))
            try await waitForCalendar("visible July rows") {
                isVisible("July", in: host.view, expanded: true)
                    && isEnabled("Show Year", in: host.view)
                    && inspection.firstDayToInspect(in: july) != nil
            }
            #expect(inspection.target == nil)
            let month = try #require(element("July", in: host.view))
            let first = try #require(inspection.firstDayToInspect(in: july))
            try perform("Inspect days", on: month)
            try await waitForCalendar("first visible day") {
                inspection.target?.selection == first
                    && element(
                        WhereFormat.calendarInspectionDay(first, calendar: report.calendar),
                        in: host.view,
                    ) != nil
            }
            let rect = try #require(inspection.target?.rect)
            let point = CGPoint(x: rect.midX, y: rect.midY)
            #expect(inspection.day(at: point) == first)
            let firstHeading = WhereFormat.calendarInspectionDay(first, calendar: report.calendar)
            try perform("Next day", on: #require(element(firstHeading, in: host.view)))
            let next = first.adding(days: 1)
            try await waitForCalendar("next date and one action") {
                element(
                    WhereFormat.calendarInspectionDay(next, calendar: report.calendar),
                    in: host.view,
                ) != nil
                    && HostedAccessibility.objects(in: host.view).count {
                        $0.accessibilityLabel == "Close" && $0.accessibilityTraits.contains(.button)
                    } == 1
            }
            let nextHeading = WhereFormat.calendarInspectionDay(next, calendar: report.calendar)
            try perform("Previous day", on: #require(element(nextHeading, in: host.view)))
            try await waitForCalendar("previous day") {
                inspection.target?.selection == first && element(firstHeading, in: host.view) != nil
            }
            #expect(inspection.liftTrigger == initial)
            try activate(#require(element("Close", in: host.view)))
            try await waitForCalendar("dismissal") {
                inspection.target == nil && element("Close", in: host.view) == nil
            }
        }
    }

    @Test(arguments: [false, true])
    func liftInAMonthGapPinsTheLastDayUntilDeactivation(reduceMotion: Bool) async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let inspection = CalendarInspection()
        let july = CalendarDay(year: report.selectedYear, month: 7, day: 1)
        let june = july.adding(days: -1)
        func calendar(active: Bool) -> some View {
            NavigationStack {
                CalendarContentView(
                    report: report,
                    showsEstimateCard: false,
                    inspection: inspection,
                )
                .environment(\.calendarActive, active)
                .bTraitOverrides { _, overrides in
                    overrides
                        .accessibility = BAccessibility(isReduceMotionEnabled: reduceMotion)
                }
            }
            .whereTooltipContainer()
            .whereBroadwayRoot()
        }
        let host = UIHostingController(rootView: calendar(active: true))
        try await show(host) { host in
            host.view.frame.size = CGSize(width: 402, height: 834)
            host.view.layoutIfNeeded()
            try await waitForCalendar("visible June and July dates") {
                isVisible("June", in: host.view, expanded: true)
                    && isVisible("July", in: host.view, expanded: true)
                    && inspection.firstDayToInspect(in: july) == july
            }
            inspection.inspect(june)
            let first = try #require(inspection.target?.rect)
            var expected = inspection.liftTrigger
            inspection.inspect(june, point: CGPoint(x: first.midX, y: first.midY))
            inspection.lift()
            expected.fire()
            try await waitForCalendar("pinned June date") {
                element(
                    WhereFormat.calendarInspectionDay(june, calendar: report.calendar),
                    in: host.view,
                ) != nil
            }
            #expect(inspection.liftTrigger == expected)

            // Pinning the first date can finish the initial scroll. Start the
            // next gesture with the day positions in the current viewport.
            inspection.inspect(july)
            let end = try #require(inspection.target?.rect)
            let endPoint = CGPoint(x: end.midX, y: end.midY)
            inspection.inspect(june)
            let start = try #require(inspection.target?.rect)
            let startPoint = CGPoint(x: start.midX, y: start.midY)
            let gap = CGPoint(x: end.midX, y: (start.maxY + end.minY) / 2)
            try #require(inspection.day(at: startPoint) == june)
            try #require(inspection.day(at: endPoint) == july)
            try #require(inspection.day(at: gap) == nil)

            inspection.inspect(june, point: startPoint)
            for point in [endPoint, startPoint, endPoint, gap] {
                inspection.drag(to: point)
            }
            #expect(inspection.liftTrigger == expected)
            #expect(inspection.target?.selection == july)
            #expect(inspection.target?.point == endPoint)
            inspection.lift()
            expected.fire()
            try await waitForCalendar("pinned July date") {
                element(
                    WhereFormat.calendarInspectionDay(july, calendar: report.calendar),
                    in: host.view,
                ) != nil
            }
            #expect(inspection.isPinnedByLift)
            #expect(inspection.target?.rect == end)
            #expect(inspection.target?.point == nil)
            #expect(inspection.liftTrigger == expected)

            host.rootView = calendar(active: false)
            try await waitForCalendar("inactive calendar dismisses the tooltip") {
                inspection.target == nil && element("Close", in: host.view) == nil
            }
            host.rootView = calendar(active: true)
            try await selectMonth("July", in: host.view)
            inspection.lift()
            #expect(inspection.target == nil)
            #expect(!inspection.isPinnedByLift)
            #expect(inspection.liftTrigger == expected)
        }
    }

    @Test func openDayRefreshesItsCountAndPresentsTheLatestItems() async throws {
        let fixture = CalendarInspectionFixture()
        let report = fixture.report
        let day = fixture.day
        let items = try #require(report.evidenceByDay[day])
        report.setEvidenceByDay([day: Array(items.prefix(1))])
        let inspection = CalendarInspection(initialSelection: day)
        let host = UIHostingController(rootView: NavigationStack {
            CalendarContentView(report: report, showsEstimateCard: false, inspection: inspection)
        }
        .whereTooltipContainer()
        .whereBroadwayRoot())
        try await show(host) { host in
            try await waitForCalendar("single item") {
                element(WhereFormat.calendarAttachmentAction(count: 1), in: host.view) != nil
            }
            // The badge stays the same, but the action must open a list instead of one item.
            report.setEvidenceByDay([day: items])
            let label = WhereFormat.calendarAttachmentAction(count: 2)
            try await waitForCalendar("second item") { element(label, in: host.view) != nil }
            try activate(#require(element(label, in: host.view)))
            try await waitForCalendar("both saved items") {
                guard let sheet = host.presentedViewController?.view else { return false }
                return inspection.target == nil && items.allSatisfy { item in
                    let row = WhereFormat.evidenceRowAccessibility(
                        kind: item.kind,
                        date: item.capturedAt,
                        calendar: report.services.evidence.calendar,
                    )
                    return element(row, in: sheet) != nil
                }
            }
            host.dismiss(animated: false)
        }
    }

    @Test func unavailableMonthStaysInOverviewUntilPlanningMakesItAvailable() async throws {
        let report = PreviewSupport.plannedStayYearReportModel(
            showsEstimatedTimeAndPlanning: false,
        )
        let inspection = CalendarInspection()
        let presentation = CalendarPresentationState(mode: .overview)
        let august = CalendarDay(year: report.selectedYear, month: 8, day: 1)
        let host = UIHostingController(rootView: NavigationStack {
            CalendarContentView(
                report: report,
                presentationState: presentation,
                inspection: inspection,
            )
        }
        .whereTooltipContainer()
        .whereBroadwayRoot())
        try await show(host) { host in
            try await waitForCalendar("August tile") {
                isVisible("August", in: host.view, expanded: false) && presentation.year != nil
            }
            #expect(!presentation.isAvailable(.month(august)))
            try activate(#require(element("August", in: host.view)))
            try await waitForCalendar("rejected expansion") {
                presentation.rejectedTarget == .month(august)
            }
            #expect(presentation.mode == .overview)
            #expect(inspection.target == nil)

            try await report.setEstimatedTimeAndPlanningEnabled(true)
            try await waitForCalendar("August plan becomes available") {
                presentation.isAvailable(.month(august))
            }
            try activate(#require(element("August", in: host.view)))
            try await waitForCalendar("August detail") {
                isEnabled("Show Year", in: host.view)
                    && isVisible("August", in: host.view, expanded: true)
            }
            #expect(inspection.target == nil)
        }
    }

    @Test(arguments: [false, true], [CGFloat(402), 1210])
    func zoomReturnsToTheSelectedMonthAndEstimate(
        reduceMotion: Bool,
        viewportWidth: CGFloat,
    ) async throws {
        let frames = CalendarFrameProbe()
        let root = NavigationStack {
            CalendarContentView(
                report: PreviewSupport.plannedStayYearReportModel(
                    plannedThroughDay: CalendarDay(year: PreviewSupport.year, month: 11, day: 15),
                ),
                initialMode: .overview,
            )
            .bTraitOverrides { _, overrides in
                overrides.accessibility = BAccessibility(isReduceMotionEnabled: reduceMotion)
            }
            .overlayPreferenceValue(CalendarZoomFrames.self) { anchors in
                Color.clear
                    .onGeometryChange(for: CalendarZoomTransitionState.Measurement?.self) { proxy in
                        CalendarZoomFrames.measure(
                            anchors[.detail] ?? [:],
                            in: proxy,
                            mode: .detail,
                            scrollOffset: .zero,
                        )
                    } action: { frames.measurement = $0 }
                    .allowsHitTesting(false)
            }
        }
        .whereTooltipContainer().whereBroadwayRoot()

        let host = UIHostingController(rootView: root)
        host.safeAreaRegions = []
        try await show(host) { host in
            host.view.frame.size = CGSize(width: viewportWidth, height: 834)
            host.view.layoutIfNeeded()
            host.view.window?.layer.speed = 1
            try await waitForCalendar("overview to load") {
                element("November", in: host.view) != nil && isEnabled("Show Months", in: host.view)
            }
            for iteration in 0 ..< 6 {
                try activate(#require(element("November", in: host.view)))
                if !reduceMotion {
                    try await waitForCalendar("month transition to start") {
                        element("Show Year", in: host.view)?.accessibilityTraits
                            .contains(.notEnabled) == true
                    }
                }
                try await waitForCalendar("November to expand on iteration \(iteration)") {
                    isEnabled("Show Year", in: host.view)
                        && isVisible("November", in: host.view, expanded: true)
                }
                let monthFrame = try #require(element("November", in: host.view)?
                    .accessibilityFrame)
                let viewport = host.view.convert(host.view.bounds, to: nil)
                #expect(monthFrame.width <= 600)
                #expect(abs(monthFrame.midX - viewport.midX) < 1)
                let november = CalendarPresentationState.Target.month(CalendarDay(
                    year: PreviewSupport.year,
                    month: 11,
                    day: 1,
                ))
                try await waitForCalendar("zoom measurement matches the visible column") {
                    guard let measured = frames.measurement?.frames[november] else { return false }
                    return abs(measured.width - monthFrame.width) < 1
                }
                let measured = try #require(frames.measurement?.frames[november])
                #expect(abs(measured.minX + viewport.minX - monthFrame.minX) < 1)
                if iteration == 2 {
                    // Keep the same calendar mounted while changing the gutter width.
                    host.view.frame.size.width = viewportWidth == 402 ? 1210 : 402
                    host.view.layoutIfNeeded()
                    try await waitForCalendar("selected month after resizing") {
                        isVisible("November", in: host.view, expanded: true)
                    }
                }
                try activate(#require(element("Show Year", in: host.view)))
                if !reduceMotion {
                    try await waitForCalendar("overview transition to start") {
                        element("Show Months", in: host.view)?.accessibilityTraits
                            .contains(.notEnabled) == true
                    }
                }
                try await waitForCalendar("year overview to return") {
                    isEnabled("Show Months", in: host.view)
                        && isVisible("November", in: host.view, expanded: false)
                }
            }
            try activate(#require(element("Estimated Time", in: host.view)))
            try await waitForCalendar("estimate to expand") {
                isEnabled("Show Year", in: host.view)
                    && element("Estimated Time", in: host.view)?.accessibilityFrame
                    .intersects(host.view.convert(host.view.bounds, to: nil)) == true
            }
        }
    }

    @MainActor
    private final class CalendarFrameProbe {
        var measurement: CalendarZoomTransitionState.Measurement?
    }

    private func element(_ prefix: String, in view: UIView) -> NSObject? {
        HostedAccessibility.objects(in: view)
            .first { $0.accessibilityLabel?.hasPrefix(prefix) == true }
    }

    private func isEnabled(_ label: String, in view: UIView) -> Bool {
        guard let element = element(label, in: view) else { return false }
        return !element.accessibilityTraits.contains(.notEnabled)
    }

    private func isVisible(_ label: String, in view: UIView, expanded: Bool) -> Bool {
        guard let frame = element(label, in: view)?.accessibilityFrame else { return false }
        let columnWidth = min(
            view.bounds.width,
            WhereStylesheet.default.contentRoot.regularMaximumWidth,
        )
        return frame.intersects(view.convert(view.bounds, to: nil))
            &&
            (expanded ? frame.width > columnWidth / 2 : frame.width < columnWidth / 2)
    }

    private func perform(_ name: String, on element: NSObject) throws {
        let action = try #require(element.accessibilityCustomActions?.first { $0.name == name })
        if let handler = action.actionHandler {
            try #require(handler(action))
        } else {
            // SwiftUI can expose its action via the target/selector bridge.
            let target = try #require(action.target as? NSObject)
            _ = target.perform(action.selector, with: action)
        }
    }

    private func activate(_ element: NSObject) throws {
        if let control = element as? UIControl {
            control.sendActions(for: .touchUpInside)
        } else {
            try #require(element.accessibilityActivate())
        }
    }

    private func selectMonth(_ month: String, in view: UIView) async throws {
        try activate(#require(element("Show Year", in: view)))
        try await waitForCalendar("overview before selecting month") {
            isEnabled("Show Months", in: view) && isVisible(month, in: view, expanded: false)
        }
        try activate(#require(element(month, in: view)))
        try await waitForCalendar("selected month in detail") {
            isEnabled("Show Year", in: view) && isVisible(
                month,
                in: view,
                expanded: true,
            )
        }
    }

    private func waitForCalendar(_ condition: String, _ predicate: () -> Bool) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(10))
        while !predicate() {
            try Task.checkCancellation()
            guard clock.now < deadline
            else { throw TestHostError("Timed out waiting for \(condition)") }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test func yearToolbarReturnsToJanuaryWithLaterPlans() async throws {
        let base = PreviewSupport.plannedStayYearReportModel()
        let january = CalendarDay(year: base.selectedYear, month: 1, day: 1)
            .startOfDay(in: base.calendar)
        let report = YearReportModel(
            services: base.services,
            details: YearReportDetails(
                primaryRegions: [.newYork],
                report: YearReport(year: base.selectedYear, days: [], totals: [:]),
                primaryRegionLocations: [:],
            ),
            selectedYear: base.selectedYear,
            preferences: base.preferences,
            now: { january },
        )
        report.forecasts.setPlanning(base.forecasts.planning)
        let host = UIHostingController(rootView: YearView(report: report)
            .whereTooltipContainer().whereBroadwayRoot().bScrollRestorationScope())
        try await show(host) { host in
            // The initial month normally aligns to the bottom. January cannot move
            // down that far, and the planned stay keeps later months below it.
            host.view.window?.layer.speed = 1
            try await waitForCalendar("January detail") {
                isEnabled("Show Year", in: host.view)
                    && isVisible("January", in: host.view, expanded: true)
            }
            try activate(#require(element("Show Year", in: host.view)))
            try await waitForCalendar("overview") {
                isEnabled("Show Months", in: host.view)
                    && isVisible("January", in: host.view, expanded: false)
            }
            try activate(#require(element("Show Months", in: host.view)))
            try await waitForCalendar("interactive January after zooming back in") {
                isEnabled("Show Year", in: host.view)
                    && isVisible("January", in: host.view, expanded: true)
            }
        }
    }

    @Test func switchingToTimelineDuringZoomKeepsBothModesInteractive() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let host = UIHostingController(rootView: YearView(report: report)
            .bTraitOverrides { _, overrides in
                overrides.accessibility = BAccessibility(isReduceMotionEnabled: false)
            }
            .whereTooltipContainer().whereBroadwayRoot().bScrollRestorationScope())
        try await show(host) { host in
            host.view.window?.layer.speed = 1
            @MainActor func segment(_ mode: YearMode) -> NSObject? {
                let viewport = host.view.convert(host.view.bounds, to: nil)
                return HostedAccessibility.objects(in: host.view).first {
                    $0.accessibilityLabel == mode.title && $0.accessibilityTraits.contains(.button)
                        && $0.accessibilityFrame.intersects(viewport)
                }
            }

            try await waitForCalendar("initial calendar") {
                isEnabled("Show Year", in: host.view)
                    && HostedAccessibility.isVisible("Estimated Time", in: host.view)
            }
            try activate(#require(element("Show Year", in: host.view)))
            try await waitForCalendar("zoom to disable the toolbar button") {
                element("Show Months", in: host.view)?.accessibilityTraits
                    .contains(.notEnabled) == true
            }
            try activate(#require(segment(.timeline)))
            try await waitForCalendar("timeline to replace the zooming calendar") {
                segment(.timeline)?.accessibilityTraits.contains(.selected) == true
                    && element("Show Months", in: host.view) == nil
                    && HostedAccessibility.isVisible("Estimated Time", in: host.view)
            }
            try activate(#require(segment(.calendar)))
            try await waitForCalendar("interactive year overview") {
                isEnabled("Show Months", in: host.view)
                    && isVisible("July", in: host.view, expanded: false)
            }
            try activate(#require(element("Show Months", in: host.view)))
            try await waitForCalendar("interactive month detail") {
                isEnabled("Show Year", in: host.view)
                    && HostedAccessibility.isVisible("Estimated Time", in: host.view)
            }
        }
    }

    @Test func overviewDoesNotReplaceTheForecastAnchor() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let host =
            UIHostingController(rootView: NavigationStack { CalendarContentView(report: report) }
                .whereTooltipContainer().whereBroadwayRoot().bScrollRestorationScope())
        try await show(host) { controller in
            controller.view.window?.layer.speed = 1
            try await waitForCalendar("initial forecast") {
                guard let frame = element("Planned stays", in: host.view)?.accessibilityFrame
                else { return false }
                let bottom = host.view.convert(host.view.safeAreaLayoutGuide.layoutFrame, to: nil)
                    .maxY
                    - WhereStylesheet.default.locationForecast.padding
                return abs(frame.maxY - bottom) < 1
            }
            let initialBottom = try #require(element("Planned stays", in: host.view)?
                .accessibilityFrame.maxY)
            try activate(#require(element("Show Year", in: host.view)))
            try await waitForCalendar("overview transition starts") {
                element("Show Months", in: host.view)?.accessibilityTraits
                    .contains(.notEnabled) == true
            }
            try await waitForCalendar("overview") {
                isEnabled("Show Months", in: host.view) && isVisible(
                    "July",
                    in: host.view,
                    expanded: false,
                )
            }
            try activate(#require(element("Show Months", in: host.view)))
            try await waitForCalendar("detail transition starts") {
                element("Show Year", in: host.view)?.accessibilityTraits
                    .contains(.notEnabled) == true
            }
            do {
                try await waitForCalendar("forecast after overview") {
                    isEnabled("Show Year", in: host.view) && element("Planned stays", in: host.view)
                        .map { abs($0.accessibilityFrame.maxY - initialBottom) < 1 } == true
                }
            } catch {
                throw TestHostError(
                    "\(error); expectedBottom=\(initialBottom), frame=\(String(describing: element("Planned stays", in: host.view)?.accessibilityFrame)), enabled=\(isEnabled("Show Year", in: host.view))",
                )
            }
        }
    }

    @Test func selectedLocationsCalendarKeepsItsOverviewAcrossDuoPoses() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            LocationsView(report: report, initialRegion: .california)
                .whereTooltipContainer()
        }.bScrollRestorationScope())
        host.safeAreaRegions = []
        try await show(host) { controller in
            try await AdaptivePaneTestSupport.resize(
                controller,
                state: state,
                to: .innerLandscape,
            )
            try await waitForCalendar("California detail calendar") { isEnabled(
                "Show Year",
                in: host.view,
            ) }
            try activate(#require(element("Show Year", in: host.view)))
            try await waitForCalendar("California overview") { isEnabled(
                "Show Months",
                in: host.view,
            ) }
            try await AdaptivePaneTestSupport.resize(controller, state: state, to: .tabletop)
            try await waitForCalendar("portrait tabletop keeps the year overview") { isEnabled(
                "Show Months",
                in: host.view,
            ) && isVisible(
                "July",
                in: host.view,
                expanded: false,
            ) }
            try await AdaptivePaneTestSupport.resize(
                controller,
                state: state,
                to: .innerLandscape,
            )
            try await waitForCalendar("California overview after folding") { isEnabled(
                "Show Months",
                in: host.view,
            ) }
            #expect(report.preferences.calendarOverview(forKey: .region(.california)) == true)
            #expect(report.preferences.calendarOverview(forKey: .year) == nil)
        }
    }

    @Test func changingRegionsResetsTheAnchorButKeepsEachZoomPreference() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        report.preferences.setCalendarOverview(true, forKey: .region(.california))
        report.preferences.setCalendarOverview(false, forKey: .region(.newYork))
        let navigation = LocationsView.Navigation(report: report)
        navigation.select(region: .california)
        let state = AdaptivePaneHostState()
        let host = UIHostingController(rootView: AdaptivePaneHostedSurface(state: state) {
            LocationsView(report: report, initialNavigation: navigation)
                .whereTooltipContainer()
        }.bScrollRestorationScope())
        host.safeAreaRegions = []
        try await show(host) { controller in
            try await AdaptivePaneTestSupport.resize(
                controller,
                state: state,
                to: .innerLandscape,
            )
            try await waitForCalendar("California overview") { isEnabled(
                "Show Months",
                in: host.view,
            ) }
            try activate(#require(element("March", in: host.view)))
            try await waitForCalendar("California March") {
                isEnabled("Show Year", in: host.view) && isVisible(
                    "March",
                    in: host.view,
                    expanded: true,
                )
            }
            try activate(#require(element("Show Year", in: host.view)))
            try await waitForCalendar("saved California overview") { isEnabled(
                "Show Months",
                in: host.view,
            ) }
            navigation.select(region: .newYork)
            try await waitForCalendar("New York detail") {
                isEnabled("Show Year", in: host.view) && isVisible(
                    "July",
                    in: host.view,
                    expanded: true,
                )
            }
            navigation.select(region: .california)
            try await waitForCalendar("restored California overview preference") { isEnabled(
                "Show Months",
                in: host.view,
            ) }
            try activate(#require(element("Show Months", in: host.view)))
            try await waitForCalendar("fresh California context") { isEnabled(
                "Show Year",
                in: host.view,
            ) && isVisible("July", in: host.view, expanded: true) && !isVisible(
                "March",
                in: host.view,
                expanded: true,
            ) }
        }
    }

    @Test func hidingTheEstimateCardReplacesItsRetainedAnchorWithoutDisablingPlanning(
    ) async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let store = BScrollRestorationStore()
        let first = UIHostingController(rootView: CalendarContentView(report: report)
            .whereTooltipContainer().whereBroadwayRoot().bScrollRestorationScope(store))
        try await show(first) { host in
            try await waitForCalendar("initial estimate card") {
                element("Planned stays", in: host.view)?.accessibilityFrame
                    .intersects(host.view.convert(host.view.bounds, to: nil)) == true
            }
        }
        let second = UIHostingController(rootView: NavigationStack {
            CalendarContentView(report: report, showsEstimateCard: false)
        }.whereTooltipContainer().whereBroadwayRoot().bScrollRestorationScope(store))
        try await show(second) { host in
            host.view.window?.layer.speed = 1
            try await waitForCalendar("month fallback with estimate card hidden") {
                isVisible("July", in: host.view, expanded: true)
            }
            #expect(element("Estimated Time", in: host.view) == nil)
            #expect(report.showsEstimatedTimeAndPlanning)
            try activate(#require(element("Show Year", in: host.view)))
            try await waitForCalendar("overview without an estimate card") {
                isEnabled("Show Months", in: host.view)
                    && isVisible("July", in: host.view, expanded: false)
            }
            #expect(element("Estimated Time", in: host.view) == nil)
            #expect(report.showsEstimatedTimeAndPlanning)
        }
    }

    @Test func removingTheForecastFallsBackToTheInitialMonth() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let host = UIHostingController(rootView: CalendarContentView(report: report)
            .whereTooltipContainer().whereBroadwayRoot().bScrollRestorationScope())
        try await show(host) { _ in
            try await waitForCalendar("initial forecast") {
                element("Planned stays", in: host.view) != nil
            }
            try await report.setEstimatedTimeAndPlanningEnabled(false)
            try await waitForCalendar("fallback after forecast removal") { element(
                "Planned stays",
                in: host.view,
            ) == nil && isVisible("July", in: host.view, expanded: true) }
        }
    }

    @Test func delayedCalendarDataUsesTheInitialPosition() async throws {
        let store = try TestStore()
        let report = PlanningTestSupport.report(store: store)
        await store.enableFirstSamplesGate()
        let load = Task { await report.refresh() }
        await store.awaitFirstSamplesCall()
        let host = UIHostingController(rootView: CalendarContentView(
            report: report,
        ).whereTooltipContainer().whereBroadwayRoot().bScrollRestorationScope())
        do {
            try await show(host) { _ in
                #expect(element("September", in: host.view) == nil)
                await store.releaseFirstSamplesCall()
                await load.value
                try await waitForCalendar("initial calendar after delayed data") {
                    isVisible(
                        "September",
                        in: host.view,
                        expanded: true,
                    )
                }
            }
        } catch {
            await store.releaseFirstSamplesCall()
            await load.value
            throw error
        }
    }

    @Test func mountedCalendarPositionsAfterTheNewYearsMonthsArrive() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let host =
            UIHostingController(rootView: NavigationStack { CalendarContentView(report: report) }
                .whereTooltipContainer().whereBroadwayRoot().bScrollRestorationScope())
        try await show(host) { _ in
            host.view.window?.layer.speed = 1
            try await waitForCalendar("initial forecast") {
                element("Planned stays", in: host.view) != nil
            }
            try await selectMonth("February", in: host.view)
            try await waitForCalendar("February before year change") { isVisible(
                "February",
                in: host.view,
                expanded: true,
            ) }
            await report.select(year: report.selectedYear - 1)
            try await waitForCalendar("December after year change") { isVisible(
                "December",
                in: host.view,
                expanded: true,
            ) }
        }
    }

    @Test func aRemountedCalendarPreservesTheInitialEstimateAlignment() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let store = BScrollRestorationStore()
        let first = UIHostingController(rootView: CalendarContentView(report: report)
            .whereTooltipContainer().whereBroadwayRoot().bScrollRestorationScope(store))
        var initialBottom: CGFloat?
        try await show(first) { _ in
            try await waitForCalendar("initial estimate to reach the viewport bottom") {
                guard let frame = element("Planned stays", in: first.view)?.accessibilityFrame
                else { return false }
                let bottom = first.view.convert(first.view.safeAreaLayoutGuide.layoutFrame, to: nil)
                    .maxY
                    - WhereStylesheet.default.locationForecast.padding
                return abs(frame.maxY - bottom) < 1
            }
            initialBottom = element("Planned stays", in: first.view)?.accessibilityFrame.maxY
        }
        let expectedBottom = try #require(initialBottom)
        let second = UIHostingController(rootView: CalendarContentView(report: report)
            .whereTooltipContainer().whereBroadwayRoot().bScrollRestorationScope(store))
        try await show(second) { _ in
            try await waitForCalendar("remounted estimate to retain its bottom alignment") {
                guard let bottom = element("Planned stays", in: second.view)?.accessibilityFrame
                    .maxY else { return false }
                return abs(bottom - expectedBottom) <= 1
            }
        }
    }

    @Test func aRemountedCalendarUsesItsRenderedMonthAnchor() async throws {
        let report = PreviewSupport.loadedYearReportModel()
        let store = BScrollRestorationStore()
        let first =
            UIHostingController(rootView: NavigationStack { CalendarContentView(report: report) }
                .whereTooltipContainer().whereBroadwayRoot().bScrollRestorationScope(store))
        try await show(first) { _ in
            first.view.window?.layer.speed = 1
            try await waitForCalendar("initial forecast") { element(
                "Planned stays",
                in: first.view,
            ) != nil }
            try await selectMonth("February", in: first.view)
            try await waitForCalendar("rendered February anchor") { isVisible(
                "February",
                in: first.view,
                expanded: true,
            ) }
        }
        // Only the retained native position can restore February in a replacement view.
        let second = UIHostingController(rootView: CalendarContentView(report: report)
            .whereTooltipContainer().whereBroadwayRoot().bScrollRestorationScope(store))
        try await show(second) { _ in
            try await waitForCalendar("restored February anchor") { isVisible(
                "February",
                in: second.view,
                expanded: true,
            ) }
        }
    }
}
