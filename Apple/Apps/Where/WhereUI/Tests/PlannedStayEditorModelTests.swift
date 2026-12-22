import Foundation
import RegionKit
import Testing
@_spi(Testing) import WhereCore
@testable import WhereUI

@MainActor
struct PlannedStayEditorModelTests {
    @Test func newDraftRequiresDestinationAndStartsWithExactDates() throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let model = PlannedStayEditorModel(report: report, mode: .new(initialRegion: nil))

        #expect(!model.canSave)
        if case .failure(.missingRegion) = model.draft {} else {
            Issue.record("Missing destination must have a typed validation failure")
        }
        #expect(model.validationMessage != nil)
        #expect(!model.arrival.isFlexible)
        #expect(!model.departure.isFlexible)
        #expect(model.duration == DayBounds(exact: 1))
        model.region = .newYork
        #expect(model.canSave)
        #expect(try model.draft.get().arrival.earliest == PlanningTestSupport.today)
    }

    @Test func newLastDayFollowsTheLatestArrivalUntilEdited() throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let today = PlanningTestSupport.today
        let model = PlannedStayEditorModel(report: report, mode: .new(initialRegion: .newYork))
        model.arrival.earliest = today.adding(days: 3).startOfDay(in: report.calendar)
        #expect(model.departure.earliest == model.arrival.earliest)
        model.arrival.isFlexible = true
        model.arrival.latest = today.adding(days: 5).startOfDay(in: report.calendar)
        #expect(model.departure.earliest == model.arrival.latest)
        #expect(model.duration == DayBounds(lower: 1, upper: 3))

        let chosen = today.adding(days: 10).startOfDay(in: report.calendar)
        model.departure.earliest = chosen
        model.arrival.latest = today.adding(days: 4).startOfDay(in: report.calendar)
        #expect(model.departure.earliest == chosen)
        #expect(model.duration == DayBounds(lower: 7, upper: 8))
        #expect(try model.draft.get().dayCount == model.duration)
    }

    @Test func flexibleArrivalMustFinishBeforeTheEarliestLastDay() throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let model = PlannedStayEditorModel(report: report, mode: .new(initialRegion: .newYork))
        model.departure.earliest = PlanningTestSupport.today.adding(days: 1)
            .startOfDay(in: report.calendar)
        model.arrival.isFlexible = true
        model.arrival.latest = PlanningTestSupport.today.adding(days: 3)
            .startOfDay(in: report.calendar)

        #expect(!model.canSave)
        #expect(model.duration == nil)
        if case let .failure(.invalidStay(error)) = model.draft {
            #expect(error as? PlannedStay.ValidationError == .arrivalAfterDeparture)
        } else {
            Issue.record("Invalid date ordering must retain its domain error")
        }
        #expect(model.validationMessage != nil)
        model.departure.earliest = model.arrival.latest
        #expect(model.canSave)
        let stay = try model.draft.get()
        #expect(stay.arrival.earliest == PlanningTestSupport.today)
        #expect(stay.arrival.latest == PlanningTestSupport.today.adding(days: 3))
        #expect(stay.shortestRange.lowerBound == stay.shortestRange.upperBound)
    }

    @Test func editingAStayRetainsItsIdentityAndOtherPlans() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let first = try PlanningTestSupport.stay(
            region: .newYork,
            from: PlanningTestSupport.today,
            through: PlanningTestSupport.today.adding(days: 7),
        )
        let second = try PlanningTestSupport.stay(
            region: .newYork,
            from: PlanningTestSupport.today.adding(days: 30),
            through: PlanningTestSupport.today.adding(days: 44),
        )
        try await report.forecasts.create(stay: first)
        try await report.forecasts.create(stay: second)
        let model = PlannedStayEditorModel(report: report, mode: .edit(first))
        model.departure.earliest = PlanningTestSupport.today.adding(days: 10)
            .startOfDay(in: report.calendar)

        #expect(await model.save(model.preview))
        let snapshot = try await report.services.plannedStays.snapshot()
        #expect(snapshot.stays.count == 2)
        #expect(snapshot.stays.first { $0.id == second.id } == second)
        #expect(snapshot.stays.first { $0.id == first.id }?.departure.latest == PlanningTestSupport
            .today.adding(days: 10))
    }

    @Test(arguments: [true, false], [true, false])
    func editingBothSharedDaysPreviewsAndSavesTheSameItinerary(
        movesPrevious: Bool,
        movesNext: Bool,
    ) async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let today = PlanningTestSupport.today
        let previous = try PlanningTestSupport.stay(
            region: .newYork,
            from: today,
            through: today.adding(days: 5),
        )
        let middle = try PlanningTestSupport.stay(
            region: .california,
            from: previous.departure.latest,
            through: today.adding(days: 10),
        )
        let next = try PlanningTestSupport.stay(
            region: .ontario,
            from: middle.departure.latest,
            through: today.adding(days: 15),
        )
        for stay in [previous, middle, next] {
            try await report.forecasts.create(stay: stay)
        }
        await report.forecasts.refresh()
        let before = report.forecasts.planning
        let model = PlannedStayEditorModel(report: report, mode: .edit(middle))
        let arrival = today.adding(days: 3)
        let departure = today.adding(days: 8)
        model.arrival.earliest = arrival.startOfDay(in: report.calendar)
        #expect(model.departure.earliest == middle.departure.earliest
            .startOfDay(in: report.calendar))
        model.departure.earliest = departure.startOfDay(in: report.calendar)
        #expect(model.movesPrevious && model.movesNext)
        model.movesPrevious = movesPrevious
        model.movesNext = movesNext

        let edit = try #require(model.preview?.edit)
        #expect(edit.previous?.departure == .init(exact: arrival))
        #expect(edit.next?.arrival == .init(exact: departure))
        let travelDays = (movesPrevious ? [arrival] : []) + (movesNext ? [departure] : [])
        #expect(model.overlaps.travelDays == travelDays)
        #expect(model.overlaps.hasDefiniteOverlap == !movesPrevious)
        #expect(try await report.services.plannedStays.snapshot() == before)
        #expect(await model.save(model.preview))

        let saved = try await report.services.plannedStays.snapshot()
        #expect(saved.stays.map(\.id) == [previous.id, middle.id, next.id])
        #expect(saved.stays.map(\.region) == [previous.region, middle.region, next.region])
        #expect(saved.stays.map(\.longestRange) == [
            today ... (movesPrevious ? arrival : previous.departure.latest),
            arrival ... departure,
            (movesNext ? departure : next.arrival.earliest) ... next.departure.latest,
        ])
    }

    @Test func saveCannotMoveANeighborThatWasNotInThePreview() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let today = PlanningTestSupport.today
        let first = try PlanningTestSupport.stay(
            region: .newYork,
            from: today,
            through: today.adding(days: 5),
        )
        try await report.forecasts.create(stay: first)
        await report.forecasts.refresh()
        let model = PlannedStayEditorModel(report: report, mode: .edit(first))
        model.departure.earliest = today.adding(days: 7).startOfDay(in: report.calendar)
        let preview = try #require(model.preview)
        #expect(preview.edit?.next == nil)

        let next = try PlanningTestSupport.stay(
            region: .california,
            from: first.departure.latest,
            through: today.adding(days: 10),
        )
        try await report.forecasts.create(stay: next)
        await report.forecasts.refresh()
        #expect(model.preview?.edit?.next?.id == next.id)
        #expect(await model.save(preview) == false)
        #expect(try await report.services.plannedStays.snapshot().stays == [first, next])
    }

    @Test func failedNeighborWriteRollsBackTheEditedStay() async throws {
        let store = try TestStore()
        let report = PlanningTestSupport.report(store: store)
        let today = PlanningTestSupport.today
        let first = try PlanningTestSupport.stay(
            region: .newYork,
            from: today,
            through: today.adding(days: 5),
        )
        let next = try PlanningTestSupport.stay(
            region: .california,
            from: first.departure.latest,
            through: today.adding(days: 10),
        )
        try await report.forecasts.create(stay: first)
        try await report.forecasts.create(stay: next)
        await report.forecasts.refresh()
        let model = PlannedStayEditorModel(report: report, mode: .edit(first))
        model.departure.earliest = today.adding(days: 7).startOfDay(in: report.calendar)
        await store.failPlannedStayWrite(for: next.id)

        #expect(await model.save(model.preview) == false)
        #expect(model.canSave)
        #expect(try await report.services.plannedStays.snapshot().stays == [first, next])
    }

    @Test func savingAnUntrackedFutureDestinationDoesNotRequireLocationOrChangeTracking(
    ) async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let primary = [PrimaryRegion(region: .california, appearance: nil, order: 0)]
        try await report.services.setPrimaryRegions(primary)
        let saved = try await report.services.primaryRegions()
        let model = PlannedStayEditorModel(report: report, mode: .new(initialRegion: .newYork))
        model.arrival.earliest = PlanningTestSupport.today.adding(days: 40)
            .startOfDay(in: report.calendar)
        model.departure.earliest = PlanningTestSupport.today.adding(days: 55)
            .startOfDay(in: report.calendar)

        #expect(await model.save(model.preview))
        #expect(try await report.services.primaryRegions() == saved)
        let snapshot = try await report.services.plannedStays.snapshot()
        #expect(snapshot.stays.count == 1)
        #expect(snapshot.stays.first?.region == .newYork)
    }

    @Test func deletingOneStayPreservesTheOtherStayAndHome() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let first = try PlanningTestSupport.stay(
            region: .newYork,
            from: PlanningTestSupport.today,
            through: PlanningTestSupport.today.adding(days: 7),
        )
        let second = try PlanningTestSupport.stay(
            region: .newYork,
            from: PlanningTestSupport.today.adding(days: 30),
            through: PlanningTestSupport.today.adding(days: 44),
        )
        try await report.forecasts.create(stay: first)
        try await report.forecasts.create(stay: second)
        try await report.forecasts.setHomeRegion(.california)
        let model = PlannedStayEditorModel(report: report, mode: .edit(first))

        #expect(await model.delete())
        let snapshot = try await report.services.plannedStays.snapshot()
        #expect(snapshot.stays == [second])
        #expect(snapshot.homeRegion == .california)
    }

    @Test func failedSaveKeepsTheDraftOpenAndObservable() async throws {
        let store = try TestStore()
        await store.failPlannedStays()
        let report = PlanningTestSupport.report(store: store)
        let model = PlannedStayEditorModel(report: report, mode: .new(initialRegion: .newYork))
        let draft = try model.draft.get()

        #expect(await model.save(model.preview) == false)
        guard case let .failed(error) = model.saveState else {
            Issue.record("The save failure must stay visible in the editor")
            return
        }
        #expect(error is PlannedStaySaveFailure)
        #expect(try model.draft.get() == draft)
        #expect(model.canSave)
        #expect(try await report.services.plannedStays.snapshot().stays.isEmpty)
    }

    @Test func overlapWarningsIncludeOtherPlansButNeverTheEditedRevisionItself() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let stay = try PlanningTestSupport.stay(
            region: .newYork,
            from: PlanningTestSupport.today.adding(days: 1),
            through: PlanningTestSupport.today.adding(days: 7),
        )
        try await report.forecasts.create(stay: stay)
        await report.forecasts.refresh()
        let model = PlannedStayEditorModel(report: report, mode: .edit(stay))
        #expect(model.overlaps.isEmpty)
        let other = try PlannedStay(
            id: PlannedStay.ID(rawValue: UUID()),
            region: .california,
            arrival: .init(
                earliest: PlanningTestSupport.today.adding(days: 5),
                latest: PlanningTestSupport.today.adding(days: 10),
            ),
            departure: .init(exact: PlanningTestSupport.today.adding(days: 14)),
        )
        try await report.forecasts.create(stay: other)
        await report.forecasts.refresh()
        #expect(model.overlaps.hasPossibleOverlap)
        #expect(!model.overlaps.hasDefiniteOverlap)
        #expect(model.canSave)
        model.departure.earliest = PlanningTestSupport.today.adding(days: 11)
            .startOfDay(in: report.calendar)
        #expect(model.overlaps.hasDefiniteOverlap)
        #expect(model.canSave)
    }

    @Test(arguments: ["America/New_York", "America/Los_Angeles", "Pacific/Auckland"])
    func calendarDayBoundariesSurviveLocalDatePickerProjection(timeZoneID: String) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: timeZoneID))
        let window = try PlannedStay.DateWindow(
            earliest: CalendarDay(year: 2028, month: 2, day: 28),
            latest: CalendarDay(year: 2028, month: 3, day: 1),
        )
        let boundary = PlannedStayEditorModel.Boundary(window: window, calendar: calendar)
        #expect(try boundary.window(in: calendar) == window)
    }
}
