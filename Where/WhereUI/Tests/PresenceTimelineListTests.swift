import AccessibilitySnapshotParser
import BroadwayCore
import BroadwayUI
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
@Suite(.serialized)
struct PresenceTimelineListTests {
    @Test func readingUsesTheUnobscuredViewportAndHalfOpenCardBounds() {
        let reading = TimelineReading()
        let today = PlanningModelTestSupport.today
        let calendar = PlanningModelTestSupport.calendar
        let start = today.startOfDay(in: calendar)
        let first = RegionStint(region: .california, start: start, end: start, dayCount: 1)
        let second = RegionStint(region: .newYork, start: start, end: start, dayCount: 1)
        let upper = CGRect(x: 0, y: 130, width: 300, height: 60)
        let lower = CGRect(x: 0, y: 198, width: 300, height: 60)
        var geometry = ScrollGeometry(
            contentOffset: CGPoint(x: 0, y: 40),
            contentSize: CGSize(width: 300, height: 600),
            contentInsets: EdgeInsets(top: 20, leading: 0, bottom: 40, trailing: 0),
            containerSize: CGSize(width: 300, height: 200),
        )
        reading.updateMidpoint(TimelineReading.midpoint(in: geometry))
        #expect(reading.current == nil)
        reading.updateCards([.init(stay: first, bounds: upper), .init(stay: second, bounds: lower)])
        #expect(reading.current == first)
        reading.updateMidpoint(upper.maxY)
        #expect(reading.current == nil)
        reading.updateMidpoint(lower.minY - 1)
        #expect(reading.current == nil)
        reading.updateMidpoint(lower.minY)
        #expect(reading.current == second)

        // A flush join gives the lower row the exact boundary. Plans and
        // estimates have no recorded bounds at all.
        reading.updateCards([
            .init(stay: first, bounds: upper.offsetBy(dx: 0, dy: 8)),
            .init(stay: second, bounds: lower),
        ])
        #expect(reading.current == second)
        reading.updateCards([.init(stay: first, bounds: upper.offsetBy(dx: 0, dy: 8))])
        #expect(reading.current == nil)

        reading.updateMidpoint(upper.midY)
        let extended = RegionStint(
            region: first.region,
            start: first.start,
            end: today.adding(days: 1).startOfDay(in: calendar),
            dayCount: 2,
        )
        #expect(extended.id == first.id)
        reading.updateCards([.init(stay: extended, bounds: upper)])
        #expect(reading.current == extended)
        geometry.containerSize.height = 60
        reading.updateMidpoint(TimelineReading.midpoint(in: geometry))
        #expect(reading.current == nil)
        reading.updateMidpoint(upper.midY)
        reading.updateCards([])
        #expect(reading.current == nil)
        reading.reset()
        reading.updateCards([.init(stay: first, bounds: upper)])
        #expect(reading.current == nil)
    }

    @Test func pinnedReadingFollowsSplitVisitsAndClearsOverFlightsPlansAndEstimates() async throws {
        let model = PreviewSupport.interruptedStayYearReportModel()
        let report = try #require(model.report)
        let today = try #require(report.days.last?.day)
        let planned = PreviewSupport.plannedStay(
            region: .california,
            from: today.adding(days: 1),
            through: today.adding(days: 10),
        )
        let planning = PlanningSnapshot(stays: [planned], homeRegion: nil)
        model.forecasts.setPlanning(planning)
        let recorded = PresenceJourneyItem.items(
            stints: PresenceTimeline.stints(from: report, calendar: model.calendar),
            flights: model.completedFlights,
            year: report.year,
            calendar: model.calendar,
        )
        let items = PresenceTimelineRows.Item.ordered(
            recorded: recorded,
            planned: PlanningTimelineItem.items(
                planning: planning,
                year: report.year,
                today: today,
            ),
            estimateDay: today,
            calendar: model.calendar,
        )
        let stays = recorded.compactMap { item -> RegionStint? in
            guard case let .stay(stay) = item else { return nil }
            return stay
        }
        let visits = stays.filter { $0.region == .newYork }
        try #require(visits.count == 2)
        let california = try #require(stays.last { $0.region == .california })
        let flight = try #require(model.completedFlights.first)
        let planIndex = try #require(items.firstIndex { $0.id == .planned(.stay(planned.id)) })
        try #require(items[planIndex].continues(
            .recorded(.stay(california)),
            calendar: model.calendar,
        ))
        let reading = TimelineReading()
        let probe = ReadingProbe()
        func timeline(separatesRegions: Bool, rows: [PresenceTimelineRows.Item]) -> some View {
            @Bindable var bindings = probe
            return PresenceTimelineScroll(
                report: model,
                reading: reading,
                items: rows,
                forecasts: model.primaryRegionForecasts,
                awaitsForecast: false,
                position: $bindings.position,
                openPlanning: { _ in },
                positionTimeline: {},
            )
            .coordinateSpace(name: YearViewCoordinateSpace())
            .onPreferenceChange(YearRibbonBandFrame.self) { probe.band = $0 }
            .bTraitOverrides { _, overrides in
                overrides.accessibility = BAccessibility(
                    shouldDifferentiateWithoutColor: separatesRegions,
                )
            }
            .whereBroadwayRoot()
        }
        let host = UIHostingController(rootView: timeline(separatesRegions: false, rows: items))
        host.safeAreaRegions = []
        try await show(host) { host in
            // A short viewport lets even the one-day opening visit reach the line.
            host.view.frame.size = CGSize(width: 402, height: 220)
            host.view.layoutIfNeeded()
            try await waitForAsync { probe.band?.year == report.year }
            let band = try #require(probe.band)
            #expect(band.bounds.width > 0)
            #expect(band.bounds.height == WhereStylesheet.default.timeline.ribbon.height)
            #expect(abs(band.bounds.midX - host.view.bounds.midX) < 1)
            let scroll = try #require(AdaptivePaneTestSupport.descendants(
                of: host.view,
                matching: UIScrollView.self,
            ).first)
            let height = scroll.contentSize.height
            @MainActor func center(
                _ row: PresenceTimelineList.RowID,
                expecting stay: RegionStint?,
            ) async throws {
                probe.position.scrollTo(id: row, anchor: .center)
                try await waitForAsync { reading.current == stay }
                #expect(scroll.contentSize.height == height)
                #expect(probe.band == band)
            }
            try await center(.recorded(visits[0].id), expecting: visits[0])
            try await center(.recorded(visits[1].id), expecting: visits[1])
            try await center(.flight(flight.id), expecting: nil)
            try await center(.recorded(california.id), expecting: california)
            try await center(.planned(.stay(planned.id)), expecting: nil)
            try await center(.recorded(visits[1].id), expecting: visits[1])
            try await center(.estimate, expecting: nil)
            try await center(.recorded(california.id), expecting: california)
            // With only one card left, the same date must reappear after
            // repinning without a scroll command or relying on restoration.
            let single = [PresenceTimelineRows.Item.recorded(.stay(california))]
            host.rootView = timeline(separatesRegions: true, rows: single)
            try await waitForAsync { probe.band == nil && reading.current == nil }
            host.rootView = timeline(separatesRegions: false, rows: single)
            try await waitForAsync { probe.band == band && reading.current == california }
        }
    }

    @MainActor @Observable
    fileprivate final class ReadingProbe {
        var position = ScrollPosition(idType: PresenceTimelineList.RowID.self)
        var band: YearRibbonBandFrame?
    }

    @Test(arguments: [false, true])
    func estimateFollowsOnlyTheCurrentCardAndItsJoinedPlan(joins: Bool) throws {
        let today = PlanningModelTestSupport.today
        let calendar = PlanningModelTestSupport.calendar
        let current = RegionStint(
            region: .newYork,
            start: today.adding(days: -4).startOfDay(in: calendar),
            end: today.startOfDay(in: calendar),
            dayCount: 5,
        )
        let plan = try PlannedStay(
            id: .init(rawValue: UUID()),
            region: joins ? .newYork : .california,
            arrival: .init(exact: today.adding(days: 1)),
            departure: .init(exact: today.adding(days: 5)),
        )
        let later = try PlannedStay(
            id: .init(rawValue: UUID()),
            region: .newYork,
            arrival: .init(exact: today.adding(days: 12)),
            departure: .init(exact: today.adding(days: 18)),
        )
        let planned = PlanningTimelineItem.items(
            planning: .init(stays: [later, plan], homeRegion: nil),
            year: today.year,
            today: today,
        )
        let items = PresenceTimelineRows.Item.ordered(
            recorded: [.stay(current)],
            planned: planned,
            estimateDay: today,
            calendar: calendar,
        )
        let currentRow = PresenceTimelineList.RowID.recorded(current.id)
        let firstPlan = PresenceTimelineList.RowID.planned(.stay(plan.id))
        let laterPlan = PresenceTimelineList.RowID.planned(.stay(later.id))
        #expect(items.map(\.id) == (joins
                ? [currentRow, firstPlan, .estimate, laterPlan]
                : [currentRow, .estimate, firstPlan, laterPlan]))
    }

    @Test func aRemountedTimelineRestoresItsBrowsedRowWithoutSelectionState() async throws {
        let model = PreviewSupport.itineraryYearReportModel()
        let report = try #require(model.report)
        let items = PresenceJourneyItem.items(
            stints: PresenceTimeline.stints(from: report, calendar: model.calendar),
            flights: model.completedFlights,
            year: report.year,
            calendar: model.calendar,
        )
        let stint = try #require(items.compactMap { item -> RegionStint? in
            if case let .stay(stint) = item {
                return stint
            }
            return nil
        }.first)
        let target = PresenceTimelineList.RowID.recorded(stint.id)
        let label = WhereFormat.timelineRowAccessibility(
            region: stint.region.localizedName,
            range: DateRangeFormatting.abbreviated(
                start: stint.start,
                end: stint.end,
                calendar: model.calendar,
            ),
            days: stint.dayCount,
        )
        let store = BScrollRestorationStore()
        let capture = ScrollPositionCapture()

        let timeline = PresenceTimelineRestorationFixture(
            model: model,
            year: report.year,
            capture: capture,
            store: store,
        )

        func waitForTimeline(
            _ stage: String,
            in view: UIView,
            until condition: () -> Bool,
        ) async throws {
            do {
                try await waitForAsync { condition() }
            } catch {
                let scrolls = AdaptivePaneTestSupport.descendants(
                    of: view,
                    matching: UIScrollView.self,
                )
                let geometry = scrolls.map {
                    "offset=\($0.contentOffset), size=\($0.contentSize), bounds=\($0.bounds), insets=\($0.adjustedContentInset)"
                }
                throw TestHostError(
                    "Timeline \(stage): \(error); target=\(String(describing: capture.binding?.wrappedValue.viewID(type: PresenceTimelineList.RowID.self))); \(geometry)",
                )
            }
        }
        let first = UIHostingController(rootView: timeline)
        try await show(first) { _ in
            try await waitForTimeline("initial estimate", in: first.view) {
                capture.binding?.wrappedValue
                    .viewID(type: PresenceTimelineList.RowID.self) == .estimate
                    && HostedAccessibility.isVisible(
                        String(localized: .locationForecastTitle),
                        in: first.view,
                    )
            }
            capture.binding?.wrappedValue.scrollTo(id: target, anchor: .top)
            try await waitForTimeline("browsed row", in: first.view) {
                HostedAccessibility.isVisible(
                    label,
                    in: first.view,
                )
            }
            #expect(capture.binding?.wrappedValue
                .viewID(type: PresenceTimelineList.RowID.self) == target)
            let row = try #require(HostedAccessibility.objects(in: first.view).first {
                $0.accessibilityLabel == label
            })
            #expect(row.accessibilityTraits.contains(.button) == false)
            #expect(row.accessibilityTraits.contains(.selected) == false)
        }
        let second = UIHostingController(rootView: timeline)
        try await show(second) { _ in
            try await waitForTimeline("restored row", in: second.view) {
                capture.binding?.wrappedValue
                    .viewID(type: PresenceTimelineList.RowID.self) == target
                    && HostedAccessibility.isVisible(label, in: second.view)
            }
        }
    }
}

private struct PresenceTimelineRestorationFixture: View {
    let model: YearReportModel
    let year: Int
    let capture: ScrollPositionCapture
    let store: BScrollRestorationStore

    var body: some View {
        PresenceTimelineList(report: model)
            .overlay {
                ScrollPositionProbe(
                    PresenceTimelineList.self,
                    role: PresenceTimelineList.ScrollRole.timeline,
                    context: year,
                    idType: PresenceTimelineList.RowID.self,
                    capture: capture,
                )
            }
            .whereBroadwayRoot()
            .bScrollRestorationScope(store)
    }
}
