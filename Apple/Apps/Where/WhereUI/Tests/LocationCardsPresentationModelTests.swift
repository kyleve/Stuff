import RegionKit
import Testing
import WhereCore
import WherePresentation
@testable import WhereUI

@MainActor
struct LocationCardsPresentationModelTests {
    private func preferences() -> WherePreferences {
        WherePreferences(store: InMemoryKeyValueStore())
    }

    private func item(_ region: Region, _ days: Int) -> RegionDays {
        RegionDays(region: region, days: days)
    }

    private func target(
        _ counts: [RegionDays],
        year: Int = 2026,
        isVisible: Bool = true,
    ) -> LocationCardsPresentationModel.ReconciliationID {
        LocationCardsPresentationModel.ReconciliationID(
            counts: counts,
            year: year,
            isVisible: isVisible,
        )
    }

    @Test func firstRevealEstablishesBaselineSilently() {
        let preferences = preferences()
        let model = LocationCardsPresentationModel(preferences: preferences, year: 2026)
        let expectedFeedback = model.feedbackTrigger
        let current = [item(.california, 148), item(.newYork, 37)]

        let reconciliation = target(current)
        model.updateReconciliationTarget(reconciliation)
        #expect(model.presented(current) == current)
        model.reconcile(reconciliation)

        #expect(model.feedbackTrigger == expectedFeedback)
        #expect(model.latestOvertake == nil)
        #expect(preferences.lastSeenLocationDayCounts(in: 2026) == [
            .california: 148,
            .newYork: 37,
        ])
    }

    @Test func countAndOrderRemainOldUntilLiveOvertakeReconciles() throws {
        let preferences = preferences()
        preferences.setLastSeenLocationDayCounts([
            .california: 100,
            .newYork: 99,
        ], in: 2026)
        let model = LocationCardsPresentationModel(preferences: preferences, year: 2026)
        var expectedFeedback = model.feedbackTrigger
        let baseline = [item(.california, 100), item(.newYork, 99)]
        let baselineReconciliation = target(baseline)
        model.updateReconciliationTarget(baselineReconciliation)
        model.reconcile(baselineReconciliation)

        let current = [item(.newYork, 101), item(.california, 100)]
        let reconciliation = target(current)
        model.updateReconciliationTarget(reconciliation)
        #expect(model.presented(current) == baseline)
        #expect(model.willOvertake(reconciliation))
        #expect(model.isSpatialOvertakeActive == false)
        let pendingID = try #require(model.overtakeMovement?.id)
        #expect(model.overtakeMovement == .init(
            id: pendingID,
            fromOrder: [.california, .newYork],
            toOrder: [.newYork, .california],
            phase: .pending,
        ))

        var releasedMotion = WhereStylesheet.LocationCardStackStyle.OvertakeMotion.standard
        releasedMotion.duration = 1.1
        releasedMotion.bounce = 0.4
        let event = try #require(model.reconcile(
            reconciliation,
            overtakeMotion: releasedMotion,
        ))

        #expect(model.presented(current) == [
            item(.california, 100),
            item(.newYork, 101),
        ])
        #expect(event.winner == .newYork)
        #expect(event.motion == releasedMotion)
        expectedFeedback.fire()
        #expect(model.feedbackTrigger == expectedFeedback)
        #expect(model.lastReleasedOvertakeID == event.id)
        #expect(model.isSpatialOvertakeActive)
        #expect(model.overtakeMovement == .init(
            id: pendingID,
            fromOrder: [.california, .newYork],
            toOrder: [.newYork, .california],
            phase: .released(releasedMotion),
        ))

        model.finishOvertakeMovement(id: event.id)

        #expect(model.presented(current) == current)
        #expect(model.isSpatialOvertakeActive == false)
        #expect(model.overtakeMovement == nil)
    }

    @Test func increasedCountWithoutReorderTriggersOnlyCountFeedback() {
        let preferences = preferences()
        preferences.setLastSeenLocationDayCounts([
            .california: 100,
            .newYork: 50,
        ], in: 2026)
        let model = LocationCardsPresentationModel(preferences: preferences, year: 2026)
        var expectedFeedback = model.feedbackTrigger
        let baseline = [item(.california, 100), item(.newYork, 50)]
        let baselineReconciliation = target(baseline)
        model.updateReconciliationTarget(baselineReconciliation)
        model.reconcile(baselineReconciliation)

        let current = [item(.california, 101), item(.newYork, 50)]
        let reconciliation = target(current)
        model.updateReconciliationTarget(reconciliation)
        let event = model.reconcile(reconciliation)

        #expect(event == nil)
        expectedFeedback.fire()
        #expect(model.feedbackTrigger == expectedFeedback)
        #expect(model.latestOvertake == nil)
        #expect(model.overtakeMovement == nil)
    }

    @Test func consecutiveReversalsAdvanceOneSharedAnimatorTrigger() throws {
        let preferences = preferences()
        let model = LocationCardsPresentationModel(preferences: preferences, year: 2026)
        let baseline = [item(.california, 100), item(.newYork, 99)]
        let baselineReconciliation = target(baseline)
        model.updateReconciliationTarget(baselineReconciliation)
        model.reconcile(baselineReconciliation)

        let newYorkWins = [item(.newYork, 101), item(.california, 100)]
        let firstOvertake = target(newYorkWins)
        model.updateReconciliationTarget(firstOvertake)
        let firstEvent = try #require(model.reconcile(firstOvertake))
        model.finishOvertakeMovement(id: firstEvent.id)

        let californiaWins = [item(.california, 102), item(.newYork, 101)]
        let secondOvertake = target(californiaWins)
        model.updateReconciliationTarget(secondOvertake)
        #expect(model.overtakeMovement?.phase == .pending)
        let event = try #require(model.reconcile(secondOvertake))

        #expect(event.id != firstEvent.id)
        model.finishOvertakeMovement(id: firstEvent.id)
        #expect(model.overtakeMovement?.id == event.id)
        #expect(event.winner == .california)
        #expect(model.presented(californiaWins).map(\.region) == [.newYork, .california])
        #expect(model.lastReleasedOvertakeID == event.id)
        #expect(model.overtakeMovement == .init(
            id: event.id,
            fromOrder: [.newYork, .california],
            toOrder: [.california, .newYork],
            phase: .released(.standard),
        ))

        model.finishOvertakeMovement(id: event.id)
        #expect(model.presented(californiaWins) == californiaWins)
    }

    @Test func multipleChangedCardsProduceOneFeedbackEvent() {
        let preferences = preferences()
        preferences.setLastSeenLocationDayCounts([
            .california: 148,
            .newYork: 37,
        ], in: 2026)
        let model = LocationCardsPresentationModel(preferences: preferences, year: 2026)
        var expectedFeedback = model.feedbackTrigger
        let baseline = [item(.california, 148), item(.newYork, 37)]
        let baselineReconciliation = target(baseline)
        model.updateReconciliationTarget(baselineReconciliation)
        model.reconcile(baselineReconciliation)

        let current = [
            item(.california, 149),
            item(.newYork, 38),
        ]
        let reconciliation = target(current)
        model.updateReconciliationTarget(reconciliation)
        model.reconcile(reconciliation)

        expectedFeedback.fire()
        #expect(model.feedbackTrigger == expectedFeedback)
    }

    @Test func primaryMembershipChangeUpdatesQuietly() {
        let preferences = preferences()
        let model = LocationCardsPresentationModel(preferences: preferences, year: 2026)
        let baseline = [item(.california, 100), item(.newYork, 50)]
        let baselineReconciliation = target(baseline)
        model.updateReconciliationTarget(baselineReconciliation)
        model.reconcile(baselineReconciliation)

        let current = [item(.ontario, 110), item(.california, 100)]
        let reconciliation = target(current)
        model.updateReconciliationTarget(reconciliation)

        #expect(model.presented(current) == baseline)
        #expect(!model.willOvertake(reconciliation))
        #expect(model.reconcile(reconciliation) == nil)
        #expect(model.presented(current) == current)
        #expect(model.latestOvertake == nil)
        #expect(model.overtakeMovement == nil)
    }

    @Test func reversingThreeCardsDoesNotTriggerTheTwoCardOvertake() {
        let model = LocationCardsPresentationModel(preferences: preferences(), year: 2026)
        let baseline = target([item(.california, 100), item(.newYork, 99), item(.ontario, 98)])
        model.updateReconciliationTarget(baseline)
        model.reconcile(baseline)

        let current = [item(.ontario, 102), item(.newYork, 101), item(.california, 100)]
        let reconciliation = target(current)
        model.updateReconciliationTarget(reconciliation)
        #expect(!model.willOvertake(reconciliation))
        #expect(model.reconcile(reconciliation) == nil)
        #expect(model.overtakeMovement == nil)
        #expect(model.presented(current) == current)
    }

    @Test func updateReceivedWhileHiddenSynchronizesOrderQuietlyOnReturn() {
        let preferences = preferences()
        let model = LocationCardsPresentationModel(preferences: preferences, year: 2026)
        let baseline = [item(.california, 100), item(.newYork, 99)]
        let baselineReconciliation = target(baseline)
        model.updateReconciliationTarget(baselineReconciliation)
        model.reconcile(baselineReconciliation)
        model.updateReconciliationTarget(target(baseline, isVisible: false))

        let current = [item(.newYork, 101), item(.california, 100)]
        let hiddenReconciliation = target(current, isVisible: false)
        model.updateReconciliationTarget(hiddenReconciliation)
        #expect(model.reconcile(hiddenReconciliation) == nil)
        let visibleReconciliation = target(current)
        model.updateReconciliationTarget(visibleReconciliation)

        #expect(model.presented(current).map(\.region) == [.newYork, .california])
        #expect(!model.willOvertake(visibleReconciliation))
        #expect(model.reconcile(visibleReconciliation) == nil)
        #expect(model.latestOvertake == nil)
        #expect(model.overtakeMovement == nil)
    }

    @Test func preparingAnotherYearUsesOnlyThatYearsBaselineAndSuppressesOvertake() {
        let preferences = preferences()
        preferences.setLastSeenLocationDayCounts([
            .california: 25,
            .newYork: 20,
        ], in: 2025)
        let model = LocationCardsPresentationModel(preferences: preferences, year: 2026)
        let expectedFeedback = model.feedbackTrigger
        let current = [item(.newYork, 30), item(.california, 25)]

        model.prepare(for: 2025)
        let reconciliation = target(current, year: 2025)
        model.updateReconciliationTarget(reconciliation)

        #expect(model.year == 2025)
        #expect(model.presented(current) == [item(.newYork, 20), item(.california, 25)])
        #expect(!model.willOvertake(reconciliation))
        #expect(model.feedbackTrigger == expectedFeedback)
        #expect(model.overtakeMovement == nil)
    }

    @Test func latestPendingReportCanSupersedeAnEarlierOneBeforeReconciliation() throws {
        let preferences = preferences()
        preferences.setLastSeenLocationDayCounts([
            .california: 100,
            .newYork: 99,
        ], in: 2026)
        let model = LocationCardsPresentationModel(preferences: preferences, year: 2026)
        let baseline = [item(.california, 100), item(.newYork, 99)]
        model.updateReconciliationTarget(target(baseline))

        let firstPending = [item(.newYork, 101), item(.california, 100)]
        let latestPending = [item(.newYork, 102), item(.california, 100)]
        let firstReconciliation = target(firstPending)
        let latestReconciliation = target(latestPending)

        model.updateReconciliationTarget(firstReconciliation)
        #expect(model.presented(firstPending) == baseline)
        model.updateReconciliationTarget(latestReconciliation)
        #expect(model.presented(latestPending) == baseline)
        let pendingID = try #require(model.overtakeMovement?.id)
        #expect(model.overtakeMovement == .init(
            id: pendingID,
            fromOrder: [.california, .newYork],
            toOrder: [.newYork, .california],
            phase: .pending,
        ))
        #expect(model.reconcile(firstReconciliation) == nil)
        let event = try #require(model.reconcile(latestReconciliation))

        #expect(model.presented(latestPending).map(\.region) == [.california, .newYork])
        #expect(preferences.lastSeenLocationDayCounts(in: 2026)?[.newYork] == 102)

        model.finishOvertakeMovement(id: event.id)
        #expect(model.presented(latestPending) == latestPending)
    }

    @Test func reportArrivingMidFlightWaitsAndStagesOnlyTheLatestTarget() throws {
        let model = LocationCardsPresentationModel(preferences: preferences(), year: 2026)
        let baseline = [item(.california, 100), item(.newYork, 99)]
        let baselineReconciliation = target(baseline)
        model.updateReconciliationTarget(baselineReconciliation)
        model.reconcile(baselineReconciliation)

        let newYorkWins = [item(.newYork, 101), item(.california, 100)]
        let firstTarget = target(newYorkWins)
        model.updateReconciliationTarget(firstTarget)
        let firstEvent = try #require(model.reconcile(firstTarget))

        let superseded = [item(.california, 102), item(.newYork, 101)]
        let latest = [item(.california, 103), item(.newYork, 101)]
        let supersededTarget = target(superseded)
        let latestTarget = target(latest)
        model.updateReconciliationTarget(supersededTarget)
        model.updateReconciliationTarget(latestTarget)

        #expect(model.overtakeMovement == .init(
            id: firstEvent.id,
            fromOrder: [.california, .newYork],
            toOrder: [.newYork, .california],
            phase: .released(.standard),
        ))
        #expect(model.presented(latest) == [
            item(.california, 100),
            item(.newYork, 101),
        ])
        #expect(model.reconcile(latestTarget) == nil)

        model.finishOvertakeMovement(id: firstEvent.id)

        #expect(model.presented(latest) == [
            item(.newYork, 101),
            item(.california, 100),
        ])
        let pendingID = try #require(model.overtakeMovement?.id)
        #expect(model.overtakeMovement == .init(
            id: pendingID,
            fromOrder: [.newYork, .california],
            toOrder: [.california, .newYork],
            phase: .pending,
        ))
        #expect(model.reconcile(supersededTarget) == nil)

        let latestEvent = try #require(model.reconcile(latestTarget))
        #expect(latestEvent.id == pendingID)
        #expect(latestEvent.winner == .california)
        #expect(model.presented(latest) == [
            item(.newYork, 101),
            item(.california, 103),
        ])

        model.finishOvertakeMovement(id: latestEvent.id)
        #expect(model.presented(latest) == latest)
    }
}

extension LocationCardsPresentationModel {
    fileprivate func reconcile(_ target: ReconciliationID) -> OvertakeEvent? {
        reconcile(target, overtakeMotion: .standard)
    }
}
