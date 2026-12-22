import AccessibilitySnapshotParser
import SwiftUI
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@testable import WhereUI

@MainActor
struct PlannedStaysModelTests {
    @Test func completedStaysAreRetainedInTheCollapsedPastSection() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let completed = try PlanningTestSupport.stay(
            region: .newYork,
            from: PlanningTestSupport.today.adding(days: -10),
            through: PlanningTestSupport.today.adding(days: -1),
        )
        let current = try PlanningTestSupport.stay(
            region: .newYork,
            from: PlanningTestSupport.today.adding(days: -3),
            through: PlanningTestSupport.today,
        )
        try await report.forecasts.create(stay: completed)
        try await report.forecasts.create(stay: current)
        let model = PlannedStaysModel(report: report, initialRegion: nil)
        await model.load()

        #expect(model.upcoming == [current])
        #expect(model.past == [completed])
        #expect(!model.showsPast)
        model.edit(completed)
        guard case let .edit(stay)? = model.editorRoute?.mode else {
            Issue.record("The planner must route to the selected completed stay")
            return
        }
        #expect(stay == completed)
        let firstID = try #require(model.editorRoute?.id)
        model.editorRoute = nil
        model.edit(completed)
        let reopened = try #require(model.editorRoute)
        #expect(reopened.id != firstID)
        guard case let .edit(reopenedStay) = reopened.mode else {
            Issue.record("Reopening must edit the same stay")
            return
        }
        #expect(reopenedStay.id == completed.id)
    }

    @Test func historicalGapChoiceClearsHomeWithoutDeletingPlans() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let stay = try PlanningTestSupport.stay(
            region: .newYork,
            from: PlanningTestSupport.today,
            through: PlanningTestSupport.today.adding(days: 7),
        )
        try await report.forecasts.create(stay: stay)
        try await report.forecasts.setHomeRegion(.california)
        let model = PlannedStaysModel(report: report, initialRegion: nil)
        await model.load()
        await model.usePastTravelPattern()

        let snapshot = try await report.services.plannedStays.snapshot()
        #expect(snapshot.homeRegion == nil)
        #expect(snapshot.stays == [stay])
    }

    @Test func addUsesTheShortcutRegionAndEachPresentationHasItsOwnIdentity() throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let model = PlannedStaysModel(report: report, initialRegion: .newYork)
        model.add()
        let first = try #require(model.editorRoute)
        guard case let .new(initialRegion, start) = first.mode else {
            Issue.record("Add must route to a new stay")
            return
        }
        #expect(initialRegion == .newYork)
        #expect(start == nil)
        model.editorRoute = nil
        model.add()
        let second = try #require(model.editorRoute)
        #expect(second.id != first.id)
    }

    @Test func choosingLastStayOpensADraftAndTheNextTapUsesTheUpdatedItinerary() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let today = PlanningTestSupport.today
        let first = try PlanningTestSupport.stay(
            region: .newYork,
            from: today,
            through: today.adding(days: 5),
        )
        try await report.forecasts.create(stay: first)
        let planner = PlannedStaysModel(report: report, initialRegion: .california)
        await planner.load()
        planner.add(starting: .endOfLastStay)
        await planner.loadRequestedStart()
        let draft = try newDraft(in: planner)
        #expect(draft.region == .california)
        #expect(draft.arrival == first.departure)
        #expect(draft.departure == first.departure)
        planner.editorRoute = nil

        // An earlier arrival can have the latest departure, even with a flexible window.
        let lastDay = today.adding(days: 10)
        let longer = try PlannedStay(
            id: .init(rawValue: UUID()),
            region: .california,
            arrival: .init(exact: today.adding(days: -1)),
            departure: .init(earliest: today.adding(days: 6), latest: lastDay),
        )
        try await report.forecasts.create(stay: longer)
        // Tap while the scene still shows the itinerary from before the save.
        #expect(report.forecasts.planning.stays == [first])
        let reopened = PlannedStaysModel(report: report, initialRegion: .newYork)
        let root = PlannedStaysView(model: reopened).whereBroadwayRoot()
        let host = UIHostingController(rootView: root)
        try await show(host) { _ in
            try await activateButton(String(localized: .plannedStaysAdd), in: host.view)
            try await waitForAsync { reopened.editorRoute != nil }
            let updated = try newDraft(in: reopened)
            #expect(updated.arrival == .init(exact: lastDay))
            #expect(updated.departure == updated.arrival)
        }
    }

    @Test func lastStayWaitsForInitialLoadAndUsesTodayForAnEmptyItinerary() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        report.preferences.plannedStayStart = .endOfLastStay
        let planner = PlannedStaysModel(report: report, initialRegion: .newYork)
        planner.add()
        #expect(planner.editorRoute == nil)
        await planner.loadRequestedStart()
        #expect(try newDraft(in: planner).arrival == .init(exact: PlanningTestSupport.today))
        #expect(planner.addStart == .endOfLastStay)
    }

    @Test(.timeLimit(.minutes(1)))
    func addUsesTheNewerSceneRefreshWhenItOvertakesTheRequestedRead() async throws {
        let store = try TestStore()
        let report = PlanningTestSupport.report(store: store)
        let planner = PlannedStaysModel(report: report, initialRegion: .newYork)
        let today = PlanningTestSupport.today
        let saved = try PlanningTestSupport.stay(
            region: .california,
            from: today,
            through: today.adding(days: 7),
        )
        try await report.forecasts.create(stay: saved)
        await store.failPlanningReads()
        let failedRead = TestStore.OperationGate()
        await store.gateNextPlanningRead(with: failedRead)
        planner.add(starting: .endOfLastStay)
        let adding = Task { await planner.loadRequestedStart() }
        await failedRead.waitUntilReached()

        await store.allowPlanningReads()
        let sceneRead = TestStore.OperationGate()
        await store.gateNextPlanningRead(with: sceneRead)
        let refreshing = Task { await report.forecasts.refresh() }
        await sceneRead.waitUntilReached()
        await failedRead.release()
        await sceneRead.release()
        await refreshing.value
        await adding.value

        #expect(try newDraft(in: planner).arrival == saved.departure)
    }

    @Test(.timeLimit(.minutes(1)))
    func aDelayedLastDayCannotReplaceANewerChoice() async throws {
        let store = try TestStore()
        let report = PlanningTestSupport.report(store: store)
        let planner = PlannedStaysModel(report: report, initialRegion: .newYork)
        let gate = TestStore.OperationGate()
        await store.gateNextPlanningRead(with: gate)
        planner.add(starting: .endOfLastStay)
        let pending = Task { await planner.loadRequestedStart() }
        await gate.waitUntilReached()
        planner.add(starting: .today)
        let current = planner.editorRoute?.id
        await gate.release()
        await pending.value
        #expect(current != nil)
        #expect(planner.editorRoute?.id == current)
        #expect(report.preferences.plannedStayStart == .today)
    }

    @Test func failedLastDayReadDoesNotOpenADraftWithOldDates() async throws {
        let store = try TestStore()
        let report = PlanningTestSupport.report(store: store)
        let planner = PlannedStaysModel(report: report, initialRegion: .newYork)
        await planner.load()
        await store.failPlanningReads()
        planner.add(starting: .endOfLastStay)
        await planner.loadRequestedStart()
        #expect(planner.editorRoute == nil)
        #expect(report.forecasts.loadFailure is PlannedStaySaveFailure)
        #expect(planner.addStart == .endOfLastStay)
    }

    @Test func selectingTodayRestoresTheDefaultForLaterTaps() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let today = PlanningTestSupport.today
        try await report.forecasts.create(stay: PlanningTestSupport.stay(
            region: .newYork,
            from: today,
            through: today.adding(days: 5),
        ))
        report.preferences.plannedStayStart = .endOfLastStay
        let planner = PlannedStaysModel(report: report, initialRegion: .newYork)
        await planner.load()
        planner.add(starting: .today)
        #expect(try newDraft(in: planner).arrival == .init(exact: today))
        #expect(report.preferences.plannedStayStart == .today)
        planner.editorRoute = nil
        planner.add()
        #expect(try newDraft(in: planner).arrival == .init(exact: today))
    }

    @Test func addNextUsesTheSelectedDepartureWithoutChangingTheAddPreference() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let today = PlanningTestSupport.today
        let shared = today.adding(days: 6)
        let selected = try PlannedStay(
            id: .init(rawValue: UUID()),
            region: .newYork,
            arrival: .init(exact: today),
            departure: .init(earliest: today.adding(days: 4), latest: shared),
        )
        let later = try PlanningTestSupport.stay(
            region: .ontario,
            from: today.adding(days: 15),
            through: today.adding(days: 20),
        )
        try await report.forecasts.create(stay: selected)
        try await report.forecasts.create(stay: later)
        let planner = PlannedStaysModel(report: report, initialRegion: .california)
        await planner.load()
        planner.addNext(after: selected)
        let next = try newDraft(in: planner)
        #expect(next.id != selected.id)
        #expect(next.region == .california)
        #expect(next.arrival == .init(exact: shared))
        #expect(next.departure == next.arrival)
        #expect(report.preferences.plannedStayStart == .today)
        planner.editorRoute = nil
        planner.add()
        #expect(try newDraft(in: planner).arrival == .init(exact: today))
    }

    @Test func travelDaysAndOverlapWarningsAppearTogetherInTheListAndEditor() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        let day = PlanningTestSupport.today
        let arrival = day.adding(days: 3)
        let departure = day.adding(days: 7)
        let middle = try PlanningTestSupport.stay(
            region: .ontario,
            from: arrival,
            through: departure,
        )
        let previous = try PlanningTestSupport.stay(region: .newYork, from: day, through: arrival)
        let next = try PlanningTestSupport.stay(
            region: .california,
            from: departure,
            through: day.adding(days: 10),
        )
        let conflict = try PlanningTestSupport.stay(
            region: .california,
            from: day.adding(days: 4),
            through: day.adding(days: 5),
        )
        for stay in [previous, middle, next, conflict] {
            try await report.forecasts.create(stay: stay)
        }
        let planner = PlannedStaysModel(report: report, initialRegion: nil)
        await planner.load()
        let editor = PlannedStayEditorModel(report: report, mode: .edit(middle))
        let row = planner.overlaps.forStay(middle.id)
        #expect(row.travelDays == [arrival, departure])
        #expect(row.hasDefiniteOverlap)
        #expect(!row.hasPossibleOverlap)
        #expect(editor.overlaps == row)
        let firstRow = planner.overlaps.forStay(previous.id)
        #expect(firstRow.travelDays == [arrival])
        #expect(!firstRow.hasDefiniteOverlap)
    }

    private func newDraft(in planner: PlannedStaysModel) throws -> PlannedStay {
        let route = try #require(planner.editorRoute)
        return try PlannedStayEditorModel(report: planner.report, mode: route.mode).draft.get()
    }

    @Test func failedGapChoiceRetainsTheOriginalErrorAndLoadedHome() async throws {
        let store = try TestStore()
        let report = PlanningTestSupport.report(store: store)
        try await report.forecasts.setHomeRegion(.california)
        let model = PlannedStaysModel(report: report, initialRegion: nil)
        await model.load()
        await store.failPlannedStays()

        await model.usePastTravelPattern()

        guard case let .failed(error) = model.saveState else {
            Issue.record("The failed Home change must stay visible in the planner")
            return
        }
        #expect(error is PlannedStaySaveFailure)
        #expect(!model.isSaving)
        #expect(report.forecasts.planning.homeRegion == .california)
        #expect(try await report.services.plannedStays.snapshot().homeRegion == .california)
    }

    @Test func returningToHomePickerStartsWithAFreshSearch() async throws {
        let report = try PlanningTestSupport.report(store: SwiftDataStore.inMemory())
        await report.forecasts.refresh()
        let root = PlannedStaysView(report: report).whereBroadwayRoot()
        let host: UIViewController = UIHostingController(rootView: root)

        try await show(host) { _ in
            try await activateButton(String(localized: .plannedStaysHomeRegion), in: host.view)
            let field = try await searchField(in: host.view)
            field.text = "Nunavut"
            field.sendActions(for: .editingChanged)
            try await waitForHostedState("Home region search results", in: host.view) {
                HostedAccessibility.objects(in: host.view)
                    .contains { $0.accessibilityLabel == "Nunavut" }
            }

            let navigation = try #require(pushedNavigation(in: host))
            try await waitForAsync { navigation.transitionCoordinator == nil }
            navigation.popViewController(animated: false)
            try await waitForHostedState("Return to planned stays", in: host.view) {
                navigation.viewControllers.count == 1 && navigation.transitionCoordinator == nil
            }
            try await activateButton(String(localized: .plannedStaysHomeRegion), in: host.view)
            _ = try await searchField(in: host.view) { ($0.text ?? "").isEmpty }
        }
    }

    private func activateButton(_ title: String, in view: UIView) async throws {
        func link() -> NSObject? {
            HostedAccessibility.objects(in: view).first {
                $0.accessibilityLabel?.hasPrefix(title) == true
                    && $0.accessibilityTraits.contains(.button)
            }
        }
        try await waitForAsync { link() != nil }
        let row = try #require(link())
        if let control = row as? UIControl {
            control.sendActions(for: .touchUpInside)
        } else {
            try #require(row.accessibilityActivate())
        }
    }

    private func searchField(
        in view: UIView,
        matching predicate: (UISearchTextField) -> Bool = { _ in true },
    ) async throws -> UISearchTextField {
        func field() -> UISearchTextField? {
            AdaptivePaneTestSupport.descendants(of: view, matching: UISearchTextField.self)
                .first { !$0.isHidden && $0.window != nil && predicate($0) }
        }
        try await waitForHostedState("Home region search field", in: view) { field() != nil }
        return try #require(field())
    }

    private func pushedNavigation(in controller: UIViewController) -> UINavigationController? {
        if let navigation = controller as? UINavigationController,
           navigation.viewControllers.count > 1
        {
            return navigation
        }
        return controller.children.lazy.compactMap { pushedNavigation(in: $0) }.first
    }
}
