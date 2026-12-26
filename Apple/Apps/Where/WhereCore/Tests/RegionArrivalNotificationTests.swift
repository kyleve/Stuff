import Foundation
import RegionKit
import Testing
import UserNotifications
@testable import WhereCore

struct RegionArrivalNotificationTests {
    enum Interruption: CaseIterable {
        case switchOff
        case offAndOn
        case openWhere
        case reopenBackground
        case scopeNone
        case shutDown
    }

    private struct Trip {
        let device = RecordingDeviceID(rawValue: UUID())
        let preferences = WherePreferences(store: InMemoryKeyValueStore())
        let activity = RegionArrivalNotificationActivity()
        let scheduler: ArrivalSchedulerSpy
        let arrivals: RegionArrivals
        private let start = Date(timeIntervalSince1970: 1_760_000_000)

        init(scheduler: ArrivalSchedulerSpy = .init()) async {
            self.scheduler = scheduler
            preferences.locationWelcomeHistory = .init(lastRegion: .newYork)
            preferences.arrivalNotificationsEnabled = true
            arrivals = RegionArrivals(
                preferences: preferences,
                deviceID: device,
                scheduler: scheduler,
                activity: activity,
            )
            await arrivals.activate(generation: .initial)
        }

        func stop(in region: Region = .ontario, at minute: Int = 0, committed: Bool = true) async {
            for offset in [0, 5, 10] {
                let time = start.addingTimeInterval(Double(minute + offset) * 60)
                let sample = LocationSample(
                    timestamp: time,
                    coordinate: .init(latitude: 43.65, longitude: -79.38),
                    horizontalAccuracy: 10,
                    source: .gpsSignificantChange,
                    recordingDeviceID: device,
                )
                await arrivals.observe(
                    sample: sample,
                    region: region,
                    isTracked: region == .newYork,
                    generation: .initial,
                    now: time,
                    isCommittedObservation: offset != 10 || committed,
                )
            }
        }
    }

    @Test(arguments: [
        RegionArrivalNotificationActivity.Phase.active,
        .inactive,
        .background,
        .locationWake,
    ])
    func deliveryFollowsSceneActivityAtConfirmation(phase: RegionArrivalNotificationActivity
        .Phase) async
    {
        let trip = await Trip()
        trip.activity.update(phase)
        await trip.stop()
        let expected = phase == .background || phase == .locationWake
        #expect(await trip.scheduler.authorizationChecks == (expected ? 1 : 0))
        #expect(await trip.scheduler.submissions.count == (expected ? 1 : 0))
        #expect(await trip.arrivals.pendingCard?.region == .ontario)
        trip.activity.update(.background)
        await trip.stop(at: 20)
        #expect(await trip.scheduler.submissions.count == (expected ? 1 : 0))
    }

    @Test func quietInitialActivityAndLateOptInNeverCatchUp() async {
        let trip = await Trip()
        await trip.stop()
        #expect(await trip.scheduler.authorizationChecks == 0)
        trip.activity.update(.background)
        trip.preferences.arrivalNotificationsEnabled = false
        await trip.stop(in: .newYork, at: 20)
        trip.preferences.arrivalNotificationsEnabled = true
        await trip.stop(in: .newYork, at: 40)
        #expect(await trip.scheduler.authorizationChecks == 0)
        await trip.arrivals.setScope(.none)
        await trip.stop(at: 60)
        #expect(trip.preferences.arrivalNotificationsEnabled)
        #expect(await trip.scheduler.submissions.isEmpty)
    }

    @Test func debugResetCanGreetTheSameStopWithoutNotifying() async throws {
        let trip = await Trip()
        trip.activity.update(.background)
        await trip.arrivals.resetCard()
        await trip.stop(in: .newYork)
        #expect(await trip.arrivals.pendingCard?.region == .newYork)
        #expect(await trip.scheduler.authorizationChecks == 0)
        await trip.stop(at: 20)
        let destination = try #require(await trip.arrivals.pendingCard)
        #expect(await trip.scheduler.submissions == [destination])
    }

    @Test func anUncommittedForegroundFixCannotDeliverInTheBackground() async {
        let trip = await Trip()
        trip.activity.update(.background)
        await trip.stop(committed: false)
        #expect(await trip.arrivals.pendingCard?.region == .ontario)
        await trip.stop(at: 20)
        #expect(await trip.scheduler.authorizationChecks == 0)
    }

    @Test func myRegionsPreservesTheReturnTripAndItsCard() async throws {
        let trip = await Trip()
        trip.activity.update(.locationWake)
        await trip.arrivals.setScope(.tracked)
        await trip.stop()
        #expect(await trip.scheduler.submissions.isEmpty)
        await trip.stop(in: .newYork, at: 20)
        let card = try #require(await trip.arrivals.pendingCard)
        #expect(card.region == .newYork)
        #expect(await trip.scheduler.submissions == [card])
        #expect(trip.preferences.regionArrivalState?.notifiedID == card.id)
    }

    @Test func denialKeepsTheIntentAndCardWithoutClaimingDelivery() async {
        let trip = await Trip(scheduler: .init(authorization: { false }))
        trip.activity.update(.background)
        await trip.stop()
        #expect(await trip.scheduler.authorizationChecks == 1)
        #expect(await trip.scheduler.submissions.isEmpty)
        #expect(trip.preferences.arrivalNotificationsEnabled)
        #expect(trip.preferences.regionArrivalState?.notifiedID == nil)
        #expect(await trip.arrivals.pendingCard?.region == .ontario)
    }

    @Test(arguments: Interruption.allCases)
    func aPermissionReadCannotOutliveItsDeliveryAdmission(interruption: Interruption) async {
        let (started, signal) = AsyncStream<Void>.makeStream()
        let (permitted, resume) = AsyncStream<Bool>.makeStream()
        let scheduler = ArrivalSchedulerSpy(authorization: {
            signal.yield()
            var answers = permitted.makeAsyncIterator()
            return await answers.next() == true
        })
        let trip = await Trip(scheduler: scheduler)
        trip.activity.update(.background)
        let capture = Task { await trip.stop() }
        var requests = started.makeAsyncIterator()
        await requests.next()
        switch interruption {
            case .switchOff: trip.preferences.arrivalNotificationsEnabled = false
            case .offAndOn:
                trip.preferences.arrivalNotificationsEnabled = false
                trip.preferences.arrivalNotificationsEnabled = true
            case .openWhere: trip.activity.update(.active)
            case .reopenBackground:
                trip.activity.update(.active)
                trip.activity.update(.background)
            case .scopeNone: await trip.arrivals.setScope(.none)
            case .shutDown: await trip.arrivals.shutdown()
        }
        resume.yield(true)
        await capture.value
        #expect(await scheduler.submissions.isEmpty)
        #expect(trip.preferences.regionArrivalState?.notifiedID == nil)
    }

    @Test func interruptedSubmissionIsClaimedBeforeTheSystemBoundaryAndNeverResent() async throws {
        let (posted, signal) = AsyncStream<RegionArrival>.makeStream()
        let (release, resume) = AsyncStream<Void>.makeStream()
        let scheduler = ArrivalSchedulerSpy(submit: { arrival in
            signal.yield(arrival)
            var answers = release.makeAsyncIterator()
            await answers.next()
            throw CancellationError()
        })
        let trip = await Trip(scheduler: scheduler)
        trip.activity.update(.background)
        let capture = Task { await trip.stop() }
        var requests = posted.makeAsyncIterator()
        let submitted = try #require(await requests.next())
        #expect(trip.preferences.regionArrivalState?.notifiedID == submitted.id)
        #expect(await trip.arrivals.pendingCard == submitted)
        resume.yield()
        await capture.value
        await trip.stop(at: 20)
        await trip.arrivals.shutdown()
        let reopened = RegionArrivals(
            preferences: trip.preferences,
            deviceID: trip.device,
            scheduler: scheduler,
            activity: trip.activity,
        )
        await reopened.activate(generation: .initial)
        #expect(await reopened.pendingCard == submitted)
        #expect(await scheduler.submissions == [submitted])
    }

    @Test func constructsAnImmediateLocalizedRequestWithoutABadge() async throws {
        let center = FakeNotificationReminderCenter()
        let scheduler = UserNotificationRegionArrivalScheduler(notificationCenter: center)
        let arrival = RegionArrival(id: .init(rawValue: UUID()), region: .ontario)
        try await scheduler.postWelcome(arrival)
        let request = try #require(center.addedRequests.first)
        #expect(request.identifier == UserNotificationRegionArrivalScheduler
            .identifier(for: arrival.id))
        #expect(UserNotificationRegionArrivalScheduler.isArrival(identifier: request.identifier))
        #expect(!UserNotificationRegionArrivalScheduler
            .isArrival(identifier: "com.stuff.where.data-issues"))
        #expect(request.content.title == "Welcome to Ontario")
        #expect(request.content.badge == nil)
        #expect(request.trigger == nil)
        #expect(request.content.sound == .default)
        center.status = .denied
        #expect(await scheduler.isAuthorized() == false)
        center.status = .provisional
        #expect(await scheduler.isAuthorized())
    }
}

private actor ArrivalSchedulerSpy: RegionArrivalNotificationScheduling {
    private let authorization: @Sendable () async -> Bool
    private let submit: @Sendable (RegionArrival) async throws -> Void
    private(set) var authorizationChecks = 0
    private(set) var submissions: [RegionArrival] = []

    init(
        authorization: @escaping @Sendable () async -> Bool = { true },
        submit: @escaping @Sendable (RegionArrival) async throws -> Void = { _ in },
    ) {
        self.authorization = authorization
        self.submit = submit
    }

    func isAuthorized() async -> Bool {
        authorizationChecks += 1
        return await authorization()
    }

    func postWelcome(_ arrival: RegionArrival) async throws {
        submissions.append(arrival)
        try await submit(arrival)
    }
}
