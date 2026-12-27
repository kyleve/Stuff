import Foundation
import RegionKit
import Testing
@_spi(Testing) import WhereCore
import WherePresentation
@testable import WhereUI

@MainActor
struct LocationForecastModelTests {
    private var emptyReportWithSavedRegions: YearReportDetails {
        YearReportDetails(
            primaryRegions: [.california, .newYork],
            report: YearReport(year: 2026, days: [], totals: [:]),
            primaryRegionLocations: [:],
        )
    }

    @Test func omitsHomeWhenExplicitStaysLeaveNoEstimatedHomeDays() async throws {
        let store = try TestStore()
        let model = PlanningModelTestSupport.model(store: store)
        let stay = try PlannedStay(
            id: .init(rawValue: UUID()),
            region: .newYork,
            arrival: .init(exact: PlanningModelTestSupport.today),
            departure: .init(exact: .lastDay(ofYear: 2026)),
        )
        try await model.create(stay: stay)
        try await model.setHomeRegion(.california)
        await model.refresh()
        let details = emptyReportWithSavedRegions
        #expect(model.primaryRegionForecasts(in: details).map(\.region) == [.newYork])
    }

    @Test func loadsExplicitDestinationsAndHomeWithoutChangingRecordedRanking() async throws {
        let store = try TestStore()
        let model = PlanningModelTestSupport.model(store: store)
        let stay = try PlanningModelTestSupport.stay(region: .newYork)
        try await model.create(stay: stay)
        try await model.setHomeRegion(.california)
        await model.refresh()
        let details = emptyReportWithSavedRegions

        #expect(Set(model.primaryRegionForecasts(in: details).map(\.region)) == [
            .newYork,
            .california,
        ])
        #expect(RegionRanking(report: details.report).primary.isEmpty)
        #expect(model.loadFailure == nil)
    }

    @Test func writesWaitForTheSharedReadPathAndPreserveOtherTrips() async throws {
        let store = try TestStore()
        let model = PlanningModelTestSupport.model(store: store)
        await model.refresh()
        let first = try PlanningModelTestSupport.stay(region: .newYork)
        let second = try PlanningModelTestSupport.stay(region: .california)
        try await model.create(stay: first)
        try await model.create(stay: second)
        #expect(model.planning.stays.isEmpty)

        await model.refresh()
        #expect(Set(model.planning.stays.map(\.id)) == [first.id, second.id])
        try await model.delete(stayID: first.id)
        #expect(model.planning.stays.count == 2)
        await model.refresh()
        #expect(model.planning.stays == [second])
    }

    @Test func failedWritePreservesTheLoadedItinerary() async throws {
        let store = try TestStore()
        let model = PlanningModelTestSupport.model(store: store)
        let stay = try PlanningModelTestSupport.stay(region: .newYork)
        try await model.create(stay: stay)
        await model.refresh()
        await store.failPlannedStays()

        await #expect(throws: PlannedStaySaveFailure.self) {
            try await model.delete(stayID: stay.id)
        }
        #expect(model.planning.stays == [stay])
    }

    @Test func failedReadKeepsLastGoodValuesAndSurfacesFailure() async throws {
        let store = try TestStore()
        let model = PlanningModelTestSupport.model(store: store)
        let stay = try PlanningModelTestSupport.stay(region: .newYork)
        try await model.create(stay: stay)
        await model.refresh()
        await store.failPlanningReads()
        await model.refresh()

        #expect(model.hasLoaded)
        #expect(model.loadFailure is PlannedStaySaveFailure)
        #expect(model.planning.stays == [stay])
    }

    @Test func firstReadFailureDoesNotPublishAnEmptyForecastAsSuccess() async throws {
        let store = try TestStore()
        await store.failPlanningReads()
        let model = PlanningModelTestSupport.model(store: store)
        await model.refresh()

        #expect(!model.hasLoaded)
        #expect(model.loadFailure is PlannedStaySaveFailure)
        #expect(model.primaryRegionForecast(for: .newYork, in: emptyReportWithSavedRegions) == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func cancellingTheNewestInitialRefreshStillPublishesItsSnapshot() async throws {
        let store = try TestStore()
        let model = PlanningModelTestSupport.model(store: store)
        let firstStay = try PlanningModelTestSupport.stay(region: .newYork)
        let secondStay = try PlanningModelTestSupport.stay(region: .california)
        try await model.create(stay: firstStay)
        let firstGate = TestStore.OperationGate()
        let secondGate = TestStore.OperationGate()

        await store.gateNextPlanningRead(with: firstGate)
        let firstRefresh = Task { await model.refresh() }
        await firstGate.waitUntilReached()
        do {
            try await model.create(stay: secondStay)
        } catch {
            await firstGate.release()
            await firstRefresh.value
            throw error
        }
        await store.gateNextPlanningRead(with: secondGate)
        let secondRefresh = Task { await model.refresh() }
        await secondGate.waitUntilReached()

        secondRefresh.cancel()
        await secondGate.release()
        await secondRefresh.value
        let publishedSnapshot = model.planning
        let hasLoaded = model.hasLoaded
        let isLoading = model.isLoading
        await firstGate.release()
        await firstRefresh.value

        #expect(hasLoaded)
        #expect(isLoading == false)
        #expect(Set(publishedSnapshot.stays.map(\.id)) == [firstStay.id, secondStay.id])
        #expect(model.planning == publishedSnapshot)
        #expect(model.loadFailure == nil)
        #expect(model.isLoading == false)
    }

    @Test(.timeLimit(.minutes(1)))
    func cancellingTheNewestFailedRefreshRetainsLastGoodSnapshotAndShowsFailure() async throws {
        let store = try TestStore()
        let model = PlanningModelTestSupport.model(store: store)
        let firstStay = try PlanningModelTestSupport.stay(region: .newYork)
        let secondStay = try PlanningModelTestSupport.stay(region: .california)
        try await model.create(stay: firstStay)
        await model.refresh()
        let lastGoodSnapshot = model.planning
        try await model.create(stay: secondStay)
        let firstGate = TestStore.OperationGate()
        let secondGate = TestStore.OperationGate()

        await store.gateNextPlanningRead(with: firstGate)
        let firstRefresh = Task { await model.refresh() }
        await firstGate.waitUntilReached()
        await store.failPlanningReads()
        await store.gateNextPlanningRead(with: secondGate)
        let secondRefresh = Task { await model.refresh() }
        await secondGate.waitUntilReached()

        secondRefresh.cancel()
        await secondGate.release()
        await secondRefresh.value
        let failure = model.loadFailure as? PlannedStaySaveFailure
        let isLoading = model.isLoading
        await firstGate.release()
        await firstRefresh.value

        #expect(failure != nil)
        #expect(isLoading == false)
        #expect(model.hasLoaded)
        #expect(model.planning == lastGoodSnapshot)
        #expect(model.loadFailure as? PlannedStaySaveFailure == failure)
        #expect(model.isLoading == false)
    }

    @Test(.timeLimit(.minutes(1)))
    func anOlderReadFailureCannotReplaceTheNewestSuccessfulSnapshot() async throws {
        let store = try TestStore()
        let model = PlanningModelTestSupport.model(store: store)
        let stay = try PlanningModelTestSupport.stay(region: .newYork)
        try await model.create(stay: stay)
        await store.failPlanningReads()
        let gate = TestStore.OperationGate()
        await store.gateNextPlanningRead(with: gate)
        let failingRefresh = Task { await model.refresh() }
        await gate.waitUntilReached()

        await store.allowPlanningReads()
        await model.refresh()
        let latestSnapshot = model.planning
        await gate.release()
        await failingRefresh.value

        #expect(latestSnapshot.stays == [stay])
        #expect(model.planning == latestSnapshot)
        #expect(model.hasLoaded)
        #expect(!model.isLoading)
        #expect(model.loadFailure == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func anAlreadyCancelledRefreshDoesNotSupersedeTheActiveRead() async throws {
        let store = try TestStore()
        let model = PlanningModelTestSupport.model(store: store)
        let stay = try PlanningModelTestSupport.stay(region: .newYork)
        try await model.create(stay: stay)
        let gate = TestStore.OperationGate()
        await store.gateNextPlanningRead(with: gate)
        let activeRefresh = Task { await model.refresh() }
        await gate.waitUntilReached()

        let cancelledRefresh = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            await model.refresh()
        }
        await cancelledRefresh.value
        await gate.release()
        await activeRefresh.value

        #expect(model.hasLoaded)
        #expect(model.planning.stays == [stay])
        #expect(model.isLoading == false)
        #expect(model.loadFailure == nil)
    }

    @Test func projectsOnlyTheFutureSliceAcrossYearBoundaries() async throws {
        let store = try TestStore()
        let model = PlanningModelTestSupport.model(store: store)
        let stay = try PlannedStay(
            id: .init(rawValue: UUID()),
            region: .newYork,
            arrival: .init(exact: .init(year: 2026, month: 7, day: 15)),
            departure: .init(exact: .init(year: 2027, month: 1, day: 5)),
        )
        try await model.create(stay: stay)
        await model.refresh()

        let projection = YearPlanning(planning: model.planning, year: 2026, today: model.today)
        #expect(projection.presence(on: PlanningModelTestSupport.today)?.possibleRegions
            .isEmpty == true)
        #expect(projection.range.upperBound == stay.departure.latest)
        #expect(model.plannedIntervals(intersecting: 2025).isEmpty)
        #expect(model.plannedIntervals(intersecting: 2026).first?.start == PlanningModelTestSupport
            .today.adding(days: 1))
        #expect(model.plannedIntervals(intersecting: 2027).first?.dayCount == DayBounds(exact: 5))
    }
}
