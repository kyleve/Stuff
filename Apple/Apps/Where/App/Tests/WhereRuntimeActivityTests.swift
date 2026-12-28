import Foundation
import LifecycleKit
import PeriscopeCore
import Testing
@testable import Where
@_spi(Testing) import WhereCore
@_spi(Testing) import WhereUI

@MainActor
struct WhereRuntimeActivityTests {
    @Test func arrivalsRequireKnownBackgroundActivityOrALocationWake() throws {
        let runtime = try RuntimeActivityFixture(reason: .undetermined).runtime
        #expect(!runtime.arrivalActivity.allowsDelivery)
        runtime.recordLaunchActivity(options: [:])
        runtime.scenePhaseChanged(.background)
        #expect(!runtime.arrivalActivity.allowsDelivery)
        runtime.recordLaunchActivity(options: [.location: true])
        #expect(runtime.arrivalActivity.allowsDelivery)
        runtime.scenePhaseChanged(.active)
        #expect(!runtime.arrivalActivity.allowsDelivery)
        runtime.scenePhaseChanged(.inactive)
        #expect(!runtime.arrivalActivity.allowsDelivery)
        runtime.scenePhaseChanged(.background)
        #expect(runtime.arrivalActivity.allowsDelivery)
    }

    @Test func inactiveInputPreservesTheHeadlessRunner() async throws {
        let fixture = try RuntimeActivityFixture(reason: .undetermined)
        fixture.runtime.scenePhaseChanged(.inactive)
        await fixture.runtime.waitForSceneActivityForTesting()
        #expect(fixture.launcher.reason == .undetermined)
        #expect(await fixture.transport.readCount == 0)
        #expect(await fixture.source.authorizationReadCount == 0)
    }

    @Test func activeThenInactiveBeforeTheTaskStartsDoesNotPromote() async throws {
        let fixture = try RuntimeActivityFixture(reason: .undetermined)
        fixture.runtime.scenePhaseChanged(.active)
        fixture.runtime.scenePhaseChanged(.inactive)
        await fixture.runtime.waitForSceneActivityForTesting()
        #expect(fixture.launcher.reason == .undetermined)
        #expect(await fixture.transport.readCount == 0)
        #expect(await fixture.source.authorizationReadCount == 0)
    }

    @Test func activeInputPromotesLaunchAndDuplicateInputDoesNotActivateAgain() async throws {
        let fixture = try RuntimeActivityFixture(reason: .undetermined)
        await fixture.launcher.run()
        #expect(await fixture.transport.readCount == 1)
        let before = await fixture.source.authorizationReadCount
        fixture.runtime.scenePhaseChanged(.active)
        defer { fixture.runtime.scenePhaseChanged(.inactive) }
        await fixture.runtime.waitForSceneActivityForTesting()
        #expect(fixture.launcher.reason == .userForeground)
        #expect(fixture.model.compatibility.isBlocking(fixture.model) == false)
        let activated = await fixture.source.authorizationReadCount
        #expect(activated > before)

        fixture.runtime.scenePhaseChanged(.active)
        await fixture.runtime.waitForSceneActivityForTesting()
        #expect(await fixture.source.authorizationReadCount == activated)
        #expect(await fixture.transport.readCount == 1)

        fixture.runtime.scenePhaseChanged(.inactive)
        fixture.runtime.scenePhaseChanged(.active)
        await fixture.runtime.waitForSceneActivityForTesting()
        #expect(await fixture.source.authorizationReadCount > activated)
        #expect(await fixture.transport.readCount == 2)
    }

    @Test func foregroundPromotionReusesThePendingLaunchCheck() async throws {
        let fixture = try RuntimeActivityFixture(reason: .undetermined)
        await fixture.transport.holdNextRead()
        let launch = Task { await fixture.launcher.run() }
        try await waitForRuntimeCondition { await fixture.transport.isReadHeld }
        fixture.runtime.scenePhaseChanged(.active)
        defer { fixture.runtime.scenePhaseChanged(.inactive) }
        try await waitForRuntimeCondition { fixture.launcher.reason == .userForeground }
        await fixture.transport.releaseRead()
        await launch.value
        await fixture.runtime.waitForSceneActivityForTesting()
        #expect(fixture.launcher.phase.isReady)
        #expect(await fixture.transport.readCount == 1)
    }

    @Test func inactiveInputSuppressesActivationAfterHeldVerificationFinishes() async throws {
        let fixture = try RuntimeActivityFixture(reason: .userForeground)
        await fixture.launcher.run()
        let before = await fixture.source.authorizationReadCount
        await fixture.transport.holdNextRead()
        fixture.runtime.scenePhaseChanged(.active)
        try await waitForRuntimeCondition { await fixture.transport.isReadHeld }
        fixture.runtime.scenePhaseChanged(.inactive)
        await fixture.transport.releaseRead()
        await fixture.runtime.waitForSceneActivityForTesting()
        #expect(await fixture.source.authorizationReadCount == before)
        #expect(fixture.model.compatibility.coordinator.state.allowsStore)
    }

    @Test func incompatibleForegroundRefreshNeverActivatesTheOldSession() async throws {
        let fixture = try RuntimeActivityFixture(reason: .userForeground)
        await fixture.launcher.run()
        let before = await fixture.source.authorizationReadCount
        await fixture.transport.setVersion(.init(rawValue: 2))
        fixture.runtime.scenePhaseChanged(.active)
        defer { fixture.runtime.scenePhaseChanged(.inactive) }
        await fixture.runtime.waitForSceneActivityForTesting()
        #expect(fixture.model.compatibility.isBlocking(fixture.model))
        #expect(await fixture.source.authorizationReadCount == before)
    }

    @Test func inactiveInputStopsForegroundPolling() async throws {
        let fixture = try RuntimeActivityFixture(reason: .userForeground)
        await fixture.launcher.run()
        let clock = RuntimeActivityPollClock()
        fixture.model.compatibility.setPollWait { _ in try await clock.wait() }
        fixture.runtime.scenePhaseChanged(.active)
        defer { fixture.runtime.scenePhaseChanged(.inactive) }
        try await waitForRuntimeCondition { await clock.waitCount == 1 }
        await fixture.runtime.waitForSceneActivityForTesting()
        fixture.runtime.scenePhaseChanged(.inactive)
        try await waitForRuntimeCondition { await clock.cancellationCount == 1 }
    }
}

@MainActor
private struct RuntimeActivityFixture {
    let runtime: RegularApplicationRuntime
    let model: WhereModel
    let launcher: LifecycleRunner<WhereSession>
    let source = RuntimeActivityLocationSource()
    let transport = RuntimeActivityTransport()

    init(reason: LifecycleReason) throws {
        let preferences = WherePreferences(store: InMemoryKeyValueStore())
        preferences.hasOnboarded = true
        let services = try WhereServices.forTesting(
            store: SwiftDataStore.inMemory(),
            locationSource: source,
            reminderScheduler: NoopLoggingReminderScheduler(),
            summaryScheduler: NoopDailySummaryScheduler(),
            issueAlertScheduler: NoopDataIssueAlertScheduler(),
            widgetRefresher: NoopWidgetTimelineRefresher(),
        )
        model = WhereModel.forTesting(
            services: services,
            preferences: preferences,
            logSystem: Periscope(configuration: .init(), sinks: []),
            compatibility: .init(coordinator: .init(
                transport: transport,
                receipts: InMemoryDataCompatibilityReceiptStore(receipt: nil),
                version: .baseline,
            )),
            installationLocation: .init(makeSource: { ScriptedLocationSource() }),
        )
        launcher = WhereLaunch.makeLauncherForTesting(model: model, reason: reason)
        runtime = RegularApplicationRuntime(
            forTesting: model,
            launcher: launcher,
            buildEnvironment: .init(
                audience: .development,
                appGroupIdentifier: "group.com.stuff.where.tests",
                primaryAppIconName: "AppIcon",
                isRunningTests: true,
                distribution: nil,
            ),
        )
    }
}

private actor RuntimeActivityLocationSource: LocationSource {
    nonisolated let sampleStream = AsyncStream<LiveLocationObservation> { $0.finish() }
    nonisolated let authorizationUpdates = AsyncStream<LocationAuthorizationStatus> { $0.finish() }
    private(set) var authorizationReadCount = 0

    func currentAuthorization() -> LocationAuthorizationStatus {
        authorizationReadCount += 1
        return .always
    }

    func start() {}
    func stop() {}
    func requestPermission() {}
    func requestCurrentLocation() -> CurrentLocationResult {
        .unavailable(.timeout)
    }
}

private actor RuntimeActivityTransport: DataCompatibilityTransport {
    private var version = DataModelVersion.baseline
    private var shouldHoldRead = false
    private var readContinuation: CheckedContinuation<Void, Never>?
    private(set) var readCount = 0
    var isReadHeld: Bool {
        readContinuation != nil
    }

    func domain() -> DataCompatibilityDomain {
        .local
    }

    func read(domain _: DataCompatibilityDomain) async -> PersistedDataModelVersion? {
        readCount += 1
        if shouldHoldRead {
            shouldHoldRead = false
            // Deliberately finishes after caller cancellation to exercise the runtime's guard.
            await withCheckedContinuation { readContinuation = $0 }
        }
        return .init(version: version, revision: "local")
    }

    func advance(
        domain _: DataCompatibilityDomain,
        from _: PersistedDataModelVersion?,
        to _: DataModelVersion,
    ) throws -> PersistedDataModelVersion {
        throw DataCompatibilityTransportError.invalidRecord
    }

    nonisolated func accountChanges() -> AsyncStream<Void> {
        AsyncStream { $0.finish() }
    }

    func holdNextRead() {
        shouldHoldRead = true
    }

    func setVersion(_ value: DataModelVersion) {
        version = value
    }

    func releaseRead() {
        readContinuation?.resume()
        readContinuation = nil
    }
}

private struct RuntimeActivityTimeout: Error {}

private actor RuntimeActivityPollClock {
    private(set) var waitCount = 0
    private(set) var cancellationCount = 0

    func wait() async throws {
        waitCount += 1
        do { try await Task.sleep(for: .seconds(3600)) }
        catch {
            cancellationCount += 1
            throw error
        }
    }
}

@MainActor
private func waitForRuntimeCondition(_ condition: () async -> Bool) async throws {
    let deadline = ContinuousClock.now.advanced(by: .seconds(5))
    while await !condition() {
        guard ContinuousClock.now < deadline else { throw RuntimeActivityTimeout() }
        try await Task.sleep(for: .milliseconds(1))
    }
}
