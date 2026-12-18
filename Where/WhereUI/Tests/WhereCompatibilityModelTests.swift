import AccessibilitySnapshotParser
import Foundation
@_spi(Testing) import InstallerKitUI
import LifecycleKit
@_spi(Testing) import PeriscopeCore
import RegionKit
import SwiftUI
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
struct WhereCompatibilityModelTests {
    /// Current launch cannot make local progress with a good receipt until identity returns.
    @Test(arguments: [LifecycleReason.userForeground, .background(.location)], [true, false])
    func stalledIdentityPreventsColdLaunch(reason: LifecycleReason, fails: Bool) async throws {
        let harness = CompatibilityLaunchHarness()
        let transport = LaunchCompatibilityTransport(version: 6)
        let receipts = LaunchCompatibilityReceipt()
        receipts.value = try await .init(
            domain: transport.domain(),
            version: .init(rawValue: 6),
            access: .verified,
            removedDeviceID: nil,
        )
        let lookup = CompatibilityWorkHold()
        await transport.holdIdentity(
            lookup,
            error: fails ? .unavailable(URLError(.notConnectedToInternet)) : nil,
        )
        let model = model(
            currentVersion: 6,
            context: .testing,
            harness: harness,
            transport: transport,
            receipts: receipts,
        )
        let launcher = WhereLaunch.makeLauncherForTesting(model: model, reason: reason)
        let launch = Task { await launcher.run() }
        defer {
            lookup.release()
            launcher.phase.gateHandle?.fail(CancellationError())
            launch.cancel()
        }
        try await waitForAsync { lookup.isWaiting }
        #expect(model.compatibility.isBlocking(model))
        #expect(model.session == nil)
        #expect(harness.opens == 0)
        #expect(await transport.reads == 0)
        #expect(receipts.value?.access == .verified)

        lookup.release()
        if fails {
            try await waitForAsync { launcher.phase.isAwaitingGate(LaunchStepID.compatibility) }
            #expect(receipts.value?.access == .blocked)
            #expect(model.session == nil)
            #expect(harness.opens == 0)
            #expect(await transport.reads == 0)
        } else {
            try await waitForAsync { launcher.phase.isReady }
            #expect(harness.opens == 1)
            #expect(model.session?.syncsWithICloud == true)
            #expect(model.session?.isTracking == true)
            await launch.value
            await model.shutdownForCompatibility()
        }
    }

    /// The transport has only one suspended request. Counting all lookups makes a second
    /// accidental verification fail the test even if it immediately returns the expected ID.
    private func withLocalLaunch(
        _ reason: LifecycleReason,
        harness: CompatibilityLaunchHarness,
        inspection: LocalLaunchInspection,
        context: InstallationRecordingContext = .testing,
        beforeRun: @MainActor (WhereModel) -> Void = { _ in },
        check: @MainActor (WhereModel, LifecycleRunner<WhereSession>) async throws -> Void,
    ) async throws {
        let transport = LaunchCompatibilityTransport(version: 6)
        let receipts = LaunchCompatibilityReceipt()
        let model = model(
            currentVersion: 6,
            context: context,
            harness: harness,
            transport: transport,
            receipts: receipts,
        )
        let clock = CompatibilityPollClock()
        model.compatibility.setPollWait { try await clock.wait($0) }
        let lookup = CompatibilityWorkHold()
        await transport.holdIdentity(lookup, error: nil)
        let pending = Task { try await transport.domain() }
        defer {
            lookup.release()
            pending.cancel()
        }
        try await waitForAsync { lookup.isWaiting }
        inspection.install(on: model.compatibility.coordinator, harness: harness)
        let launcher = WhereLaunch.makeLauncherForTesting(model: model, reason: reason) {
            harness.sessionStarts += 1
        }
        beforeRun(model)
        let launch = Task { await launcher.run() }
        defer {
            model.compatibility.setForeground(false, model: model)
            launcher.phase.gateHandle?.fail(CancellationError())
            launch.cancel()
            inspection.remote.finish()
        }
        try await check(model, launcher)
        #expect(lookup.isWaiting)
        #expect(await transport.lookups == 1)
        #expect(await transport.reads == 0)
        #expect(await transport.advances == 0)
        #expect(receipts.saves == 0)
        #expect(receipts.value == nil)
        #expect(harness.source.permissionRequests == 0)
        if let scope = model.activeScope {
            #expect(!scope.compatibilityEvents.permitsVersionPublication)
            #expect(!scope.compatibilityEvents.syncsWithICloud)
            #expect(scope.services.cloudSync == nil)
        }
        lookup.release()
        _ = try await pending.value
        launcher.phase.gateHandle?.fail(CancellationError())
        await launch.value
        await model.shutdownForCompatibility()
    }

    @Test(arguments: [false, true])
    func localLaunchAndActivationWhileIdentityWaits(permissionLost: Bool) async throws {
        let harness = CompatibilityLaunchHarness()
        let inspection = LocalLaunchInspection()
        let day = CalendarDay(year: 2025, month: 1, day: 2)
        inspection.seed = { store in
            try await store.simulateRemoteDayImport(samples: [], manualDays: [
                DayPresence(
                    day: day,
                    regions: [.newYork],
                    changedByDeviceID: InstallationRecordingContext.testing.currentDevice.id,
                ),
            ])
        }
        try await withLocalLaunch(.userForeground, harness: harness, inspection: inspection) {
            model, launcher in
            try await waitForAsync { launcher.phase.isReady }
            await launcher.run()
            let session = try #require(model.session)
            let coordinator = model.compatibility.coordinator
            #expect(try coordinator.requireAccess().domain == LaunchCompatibilityTransport
                .originalDomain)
            #expect(!model.compatibility.isBlocking(model))
            let before = try await session.services.reports.yearReport(for: day.year)
            #expect(before.days == [DayPresence(day: day, regions: [.newYork])])
            try await session.services.journal.overrideDay(
                date: day.startOfDay(in: DayAggregator().calendar),
                regions: [.france],
                audit: nil,
            )

            // As in RegularApplicationRuntime, activation refreshes before running session work.
            let previousScans = inspection.scans
            let previousStarts = harness.source.starts
            if permissionLost {
                harness.source.polledAuthorization = .denied
            }
            model.compatibility.setForeground(true, model: model)
            await launcher.enterForeground()
            let rescan = CompatibilityWorkHold()
            defer { rescan.release() }
            inspection.afterScan = { await rescan.wait() }
            let activation = Task { await model.compatibility.refresh(model: model) }
            try await waitForAsync { rescan.isWaiting }
            #expect(model.compatibility.isBlocking(model))
            let sample = Self.passiveSample()
            harness.source.emit(sample)
            try await awaitConsumption(sample, by: session.services.ingestor)
            #expect(await session.services.ingestor.retryQueueDepth == 0)
            rescan.release()
            await activation.value
            try #require(!model.compatibility.isBlocking(model))
            #expect(inspection.scans == previousScans + 1)
            try #require(model.session === session)
            await session.appBecameActive()
            if permissionLost {
                #expect(harness.source.starts == previousStarts)
                #expect(!session.isTracking)
            }
            let after = try await session.services.reports.yearReport(for: day.year)
            #expect(after.days == [DayPresence(day: day, regions: [.france])])
            #expect(harness.opens == 1)
            #expect(harness.sessionStarts == 1)
        }
    }

    private static func passiveSample() -> LocationSample {
        LocationSample(
            timestamp: Date(timeIntervalSinceReferenceDate: 800_000_000),
            coordinate: Coordinate(latitude: 40.7128, longitude: -74.0060),
            horizontalAccuracy: 15,
            source: .gpsSignificantChange,
        )
    }

    private func awaitConsumption(
        _ sample: LocationSample,
        by ingestor: LocationIngestor,
    ) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(10))
        while await !ingestor.testingHasConsumedSample(id: sample.id) {
            guard ContinuousClock.now < deadline else {
                throw TestHostError("Timed out waiting for the location wake")
            }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    enum Wake: CaseIterable {
        case authorized
        case off
        case permissionLost
        case removed
        case beforeReset
    }

    @Test(arguments: Wake.allCases)
    func localLocationWakeWhileIdentityWaits(_ wake: Wake) async throws {
        let harness = CompatibilityLaunchHarness()
        let inspection = LocalLaunchInspection()
        let sample = Self.passiveSample()
        let context = InstallationRecordingContext.testing.settingAutomaticRecordingEnabled(
            wake != .off,
            at: sample.timestamp,
        )
        if wake == .permissionLost {
            harness.initialAuthorization = .denied
        }
        inspection.seed = { store in
            switch wake {
                case .authorized, .off, .permissionLost: break
                case .removed:
                    try await store.perform {
                        try await store.addRecordingDeviceRemoval(.init(
                            id: .init(rawValue: UUID()),
                            deviceID: context.currentDevice.id,
                            removedAt: sample.timestamp,
                            removedByDeviceID: .init(rawValue: UUID()),
                        ))
                    }
                case .beforeReset:
                    _ = try await store.perform {
                        try await store.rotateDataGeneration(
                            reason: .backupReplace,
                            changedBy: context.currentDevice.id,
                            at: sample.timestamp.addingTimeInterval(1),
                        )
                    }
            }
        }
        try await withLocalLaunch(
            .background(.location),
            harness: harness,
            inspection: inspection,
            context: context,
            beforeRun: { _ in harness.source.emit(sample) },
        ) { model, launcher in
            try await waitForAsync { launcher.phase.isReady }
            let session = try #require(model.session)
            let store = try #require(inspection.store)
            let ingestor = session.services.ingestor
            try await awaitConsumption(sample, by: ingestor)
            let interval = DateInterval(start: sample.timestamp, duration: 60)
            let samples = try await store.samples(in: interval)
            #expect(samples.map(\.id) == (wake == .authorized ? [sample.id] : []))
            #expect(session.isCurrentDeviceRemoved == (wake == .removed))
            #expect(session.isTracking == (wake == .authorized || wake == .beforeReset))
            #expect(harness.sessionStarts == 1)
            #expect(harness.opens == 1)
            if wake == .authorized {
                #expect(samples.first?.recordingDeviceID == context.currentDevice.id)
                let starts = harness.source.starts
                await session.services.recording.shutdown()
                harness.source.emit(Self.passiveSample())
                await #expect(throws: CancellationError.self) {
                    try await session.services.recording.register(authorization: .always)
                }
                #expect(harness.source.starts == starts)
                #expect(try await store.samples(in: interval) == samples)
            }
        }
    }

    @Test func incompatibleLocalHistoryStopsBeforeServices() async throws {
        let harness = CompatibilityLaunchHarness()
        let inspection = LocalLaunchInspection()
        inspection
            .afterScan = { throw StoreRecordCompatibilityError.requiresUpdate(.init(rawValue: 7)) }
        try await withLocalLaunch(.userForeground, harness: harness, inspection: inspection) {
            model, launcher in
            try await waitForAsync { launcher.phase.isAwaitingGate(LaunchStepID.compatibility) }
            guard case let .blocked(.updateRequired(version, _)) = model.compatibility.coordinator
                .state
            else {
                Issue.record("Expected an update requirement before service construction")
                return
            }
            #expect(version.rawValue == 7)
            #expect(model.compatibility.isBlocking(model))
            #expect(model.activeScope == nil)
            #expect(harness.opens == 1)
            #expect(harness.serviceCreations == 0)
            #expect(harness.sessionStarts == 0)
            #expect(harness.source.starts == 0)
        }
    }

    @Test(arguments: [false, true])
    func heldImportSuspendsLocalUse(requiresUpdate: Bool) async throws {
        let harness = CompatibilityLaunchHarness()
        let inspection = LocalLaunchInspection()
        let day = CalendarDay(year: 2025, month: 1, day: 2)
        let sample = Self.passiveSample()
        try await withLocalLaunch(
            .background(.location),
            harness: harness,
            inspection: inspection,
        ) {
            model, launcher in
            try await waitForAsync { launcher.phase.isReady }
            await launcher.run()
            weak let oldSession = model.session
            try await exerciseHeldImport(
                model: model,
                harness: harness,
                inspection: inspection,
                day: day,
                sample: sample,
                requiresUpdate: requiresUpdate,
            )
            if requiresUpdate {
                try await waitForAsync {
                    launcher.phase.isAwaitingGate(LaunchStepID.compatibility)
                        && oldSession == nil && inspection.store == nil
                }
                guard case .blocked(.updateRequired) = model.compatibility.coordinator.state else {
                    Issue.record("A newer requirement must retire the old session")
                    return
                }
                #expect(model.session == nil)
                #expect(harness.source.stops > 0)
            } else {
                try await waitForAsync { !model.compatibility.isBlocking(model) }
                let session = try #require(model.session)
                #expect(session === oldSession)
                let report = try await session.services.reports.yearReport(for: day.year)
                #expect(report.days == [DayPresence(day: day, regions: [.newYork])])
                let store = try #require(inspection.store)
                let interval = DateInterval(start: sample.timestamp, duration: 60)
                #expect(try await store.samples(in: interval).isEmpty)
                try await waitForAsync { session.isTracking }
                #expect(try await store.samples(in: interval).isEmpty)
                let fresh = Self.passiveSample()
                harness.source.emit(fresh)
                try await awaitConsumption(fresh, by: session.services.ingestor)
                #expect(try await store.samples(in: interval).map(\.id) == [fresh.id])
            }
            #expect(harness.opens == 1)
            #expect(harness.sessionStarts == 1)
        }
    }

    /// Release the retained services when this returns so retirement can drop the entire store.
    private func exerciseHeldImport(
        model: WhereModel,
        harness: CompatibilityLaunchHarness,
        inspection: LocalLaunchInspection,
        day: CalendarDay,
        sample: LocationSample,
        requiresUpdate: Bool,
    ) async throws {
        let session = try #require(model.session)
        let store = try #require(inspection.store)
        try #require(session.isTracking)
        let hold = CompatibilityWorkHold()
        defer { hold.release() }
        inspection.afterScan = {
            await hold.wait()
            if requiresUpdate {
                throw StoreRecordCompatibilityError.requiresUpdate(.init(rawValue: 7))
            }
        }
        let previousScans = inspection.scans
        try await model.compatibility.prepareLocalImport(model: model)
        #expect(model.compatibility.isBlocking(model))
        // Exercise the interval before a change observer can stop or reconcile GPS.
        let early = Self.passiveSample()
        harness.source.emit(early)
        try await awaitConsumption(early, by: session.services.ingestor)
        #expect(await session.services.ingestor.retryQueueDepth == 0)
        try await store.simulateRemoteDayImport(samples: [], manualDays: [
            DayPresence(
                day: day,
                regions: [.newYork],
                changedByDeviceID: InstallationRecordingContext.testing.currentDevice.id,
            ),
        ])
        inspection.remote.yield()
        try await waitForAsync { hold.isWaiting && !session.isTracking }
        // Losing the observer at this point must neither abandon an update
        // requirement nor prevent an eligible recorder from resuming.
        model.compatibility.stopScopeObservation()
        #expect(inspection.scans == previousScans + 1)
        #expect(model.compatibility.isBlocking(model))
        await #expect(throws: DataCompatibilityFailure.self) {
            try await session.services.reports.yearReport(for: day.year)
        }
        await #expect(throws: DataCompatibilityFailure.self) {
            try await session.services.journal.overrideDay(
                date: day.startOfDay(in: DayAggregator().calendar),
                regions: [.france],
                audit: nil,
            )
        }
        harness.source.emit(sample)
        try await awaitConsumption(sample, by: session.services.ingestor)
        #expect(await session.services.ingestor.retryQueueDepth == 0)
        hold.release()
    }

    @Test func concurrentLaunchChecksShareTheOpening() async throws {
        let harness = CompatibilityLaunchHarness()
        let inspection = LocalLaunchInspection()
        harness.holdNextOpen = true
        defer { harness.releaseOpen() }
        try await withLocalLaunch(.userForeground, harness: harness, inspection: inspection) {
            model, launcher in
            try await waitForAsync { harness.isOpening }
            let refresh = Task { await model.compatibility.refresh(model: model) }
            try await waitForAsync { inspection.requests == 2 }
            harness.releaseOpen()
            await refresh.value
            try await waitForAsync { launcher.phase.isReady }
            #expect(model.session != nil)
            #expect(harness.opens == 1)
            #expect(harness.sessionStarts == 1)
            #expect(inspection.scans == 1)
        }
    }

    enum HeldStage: CaseIterable {
        case opening
        case scan
        case handoff
    }

    /// The same account can be re-admitted with a new store. A late result for the previous
    /// opening must neither lock out the replacement nor publish services from the old one.
    @Test(arguments: HeldStage.allCases)
    func retiredLocalLaunchCannotStartSession(_ stage: HeldStage) async throws {
        let harness = CompatibilityLaunchHarness()
        let initial = LocalLaunchInspection()
        let hold = CompatibilityWorkHold()
        defer {
            hold.release()
            harness.releaseOpen()
        }
        try await withLocalLaunch(
            .userForeground,
            harness: harness,
            inspection: initial,
            beforeRun: { model in
                switch stage {
                    case .opening: harness.holdNextOpen = true
                    case .scan:
                        initial.afterScan = {
                            await hold.wait()
                            throw StoreRecordCompatibilityError.requiresUpdate(.init(rawValue: 7))
                        }
                    case .handoff:
                        model.compatibility.beforeLocalSessionStart = { await hold.wait() }
                }
            },
        ) { model, launcher in
            try await waitForAsync { hold.isWaiting || harness.isOpening }
            #expect(model.session == nil)
            #expect(harness.sessionStarts == 0)
            model.compatibility.beforeLocalSessionStart = nil
            let replacement = LocalLaunchInspection()
            defer { replacement.remote.finish() }
            let coordinator = model.compatibility.coordinator
            replacement.install(on: coordinator, harness: harness)
            await model.compatibility.refresh(model: model)
            let admission = try coordinator.requireAccess()
            try #require(replacement.store != nil)
            if stage == .handoff {
                #expect(model.compatibility.isBlocking(model))
            }

            harness.releaseOpen()
            hold.release()
            try await waitForAsync { launcher.phase.isReady }
            await launcher.run()
            try await waitForAsync { harness.stores.first?.store == nil }
            #expect(try coordinator.requireAccess() == admission)
            #expect(!model.compatibility.isBlocking(model))
            #expect(harness.opens == 2)
            #expect(harness.sessionStarts == 1)
            #expect(harness.stores.last?.store === replacement.store)
            #expect(model.session != nil)
        }
    }

    @Test(arguments: [false, true])
    func sessionSyncModeFollowsTheAdmittedAccount(hasAccount: Bool) async throws {
        let transport: any DataCompatibilityTransport = if hasAccount {
            LaunchCompatibilityTransport(version: 2)
        } else {
            LocalDataCompatibilityTransport(version: .init(rawValue: 2))
        }
        let model = model(
            currentVersion: 2,
            context: .testing,
            harness: CompatibilityLaunchHarness(),
            transport: transport,
        )
        let scope = try await model.resolveScope()
        let session = model.startSession(scope: scope)
        #expect(session.syncsWithICloud == hasAccount)
        await model.shutdownForCompatibility()
    }

    @Test func replacedCloudHistoryReturnsToDiscoveryBeforeOpeningAnEmptyPicker() async throws {
        let harness = CompatibilityLaunchHarness()
        let model = model(
            currentVersion: 2,
            context: .testing,
            harness: harness,
            transport: LaunchCompatibilityTransport(version: 2),
        )
        let initial = try await model.onboardingRegions()
        let original = try #require(initial)
        _ = try await model.resolveScope()
        let store = try #require(harness.stores.first?.store)
        try await store.perform {
            _ = try await store.rotateDataGeneration(
                reason: .accountReset,
                changedBy: CurrentRecordingDevice.preview.id,
                at: Date(),
            )
        }
        #expect(try await !model.finishOnboardingRegions(original, choices: []))
        harness.holdNextOpen = true
        let retry = Task { try await model.onboardingRegions(rechecking: original) }
        try await waitForAsync { harness.isOpening }
        #expect(model.activeScope == nil)
        harness.releaseOpen()
        let result = try await retry.value
        let fresh = try #require(result)
        #expect(fresh.state.storeID != original.state.storeID)
        #expect(harness.opens == 2)
        _ = try await model.resolveScope()
        #expect(try await !model.finishOnboardingRegions(original, choices: []))
        await model.shutdownForCompatibility()
    }

    @Test func revokingAccessCancelsAHeldFirstSelectionBeforeGPSStops() async throws {
        let transport = LaunchCompatibilityTransport(version: 2)
        let store = try TestStore()
        let source = CompatibilityLocationSource()
        let compatibility = WhereCompatibilityModel(coordinator: DataCompatibilityCoordinator(
            transport: transport,
            receipts: LaunchCompatibilityReceipt(),
            version: .init(rawValue: 2),
        ))
        let model = WhereModel.forTesting(
            services: WhereServices.forTesting(store: store, locationSource: source),
            preferences: makePreferences(),
            logSystem: .isolated(),
            compatibility: compatibility,
            installationLocation: .init(makeSource: { source }),
        )
        let launcher = WhereLaunch.makeLauncherForTesting(model: model, reason: .userForeground)
        defer { withExtendedLifetime(launcher) {} }
        let result = try await model.onboardingRegions()
        let decision = try #require(result)
        let write = TestStore.OperationGate()
        await store.gateNextPrimaryRegionsWrite(with: write)
        let stopping = CompatibilityWorkHold()
        source.holdNextStop = stopping
        var cancelled = false
        model.performOnboarding {
            do {
                _ = try await model.finishOnboardingRegions(
                    decision,
                    choices: [.init(region: .newYork, appearance: nil, order: 0)],
                )
            } catch is CancellationError {
                cancelled = true
            } catch {
                Issue.record(error)
            }
        }
        await write.waitUntilReached()
        await transport.setVersion(3)
        await compatibility.refresh(model: model)
        try await waitForAsync { stopping.isWaiting }
        await write.release()
        try await waitForAsync { !model.isCompletingOnboarding }
        #expect(cancelled)
        #expect(try await !store.hasSavedPrimaryRegions())
        stopping.release()
        try await waitForAsync { model.activeScope == nil }
    }

    @Test func regionReadWaitsForTheFirstRecorderAndReusesItsStore() async throws {
        let harness = CompatibilityLaunchHarness()
        let transport = LaunchCompatibilityTransport(version: 1)
        let context = InstallationRecordingContext(
            currentDevice: InstallationRecordingContext.testing.currentDevice,
            registeredAt: Date(),
            recordingChoice: .unconfirmed,
            isRejoining: false,
        )
        let model = model(
            currentVersion: 2,
            context: context,
            harness: harness,
            transport: transport,
        )
        let deferred = try await model.onboardingRegions()
        #expect(deferred == nil)
        #expect(harness.opens == 0)

        try model.confirmInitialRecordingChoice(isEnabled: true)
        let read = try await model.onboardingRegions()
        let decision = try #require(read)
        #expect(!decision.hasSavedRows)
        #expect(await transport.version.rawValue == 2)
        #expect(model.activeScope == nil)
        let scope = try await model.resolveScope()
        #expect(try await scope.services.onboardingRegionState() == decision.state)
        #expect(harness.opens == 1)
        await model.shutdownForCompatibility()
    }

    @Test func lockoutDuringRegionDiscoveryRejectsTheLateRead() async throws {
        let harness = CompatibilityLaunchHarness()
        harness.holdNextOpen = true
        let transport = LaunchCompatibilityTransport(version: 2)
        let model = model(
            currentVersion: 2,
            context: .testing,
            harness: harness,
            transport: transport,
        )
        let reader = Task { try await model.onboardingRegions() }
        try await waitForAsync { harness.isOpening }
        await transport.setVersion(3)
        await model.compatibility.refresh(model: model)
        harness.releaseOpen()
        await #expect(throws: DataCompatibilityFailure.self) { try await reader.value }
        #expect(model.activeScope == nil)
        await model.shutdownForCompatibility()
    }

    @Test func recorderCanObtainPermissionAndPublishBeforeOpeningHistory() async throws {
        let harness = CompatibilityLaunchHarness()
        harness.initialAuthorization = .notDetermined
        let transport = LaunchCompatibilityTransport(version: 1)
        let model = model(
            currentVersion: 2,
            context: .testing,
            harness: harness,
            transport: transport,
        )
        await model.compatibility.refresh(model: model)
        guard case .blocked(.locationPermissionRequired) = model.compatibility.coordinator.state
        else {
            Issue.record("Recording permission must be obtained before publication")
            return
        }
        #expect(harness.opens == 0)
        try await model.installationLocation.requestPermission()
        await model.compatibility.refresh(model: model)
        #expect(harness.source.permissionRequests == 1)
        #expect(await transport.version.rawValue == 2)
        #expect(harness.opens == 0)
        _ = try await model.resolveScope()
        #expect(harness.opens == 1)
        await model.shutdownForCompatibility()
    }

    @Test func demoCannotPublishOrBypassALockout() async throws {
        let harness = CompatibilityLaunchHarness()
        let transport = LaunchCompatibilityTransport(version: 2)
        let model = model(
            currentVersion: 2,
            context: .testing,
            harness: harness,
            transport: transport,
            now: earlyJanuaryDemoDate,
        )
        await model.compatibility.refresh(model: model)
        let demo = try await model.makeDemoScope()
        #expect(await model.activateDemo(demo))
        _ = model.startSession(scope: demo)
        #expect(await demo.services.ingestor.authorizationStatus() == .always)
        await transport.setVersion(1)
        await model.compatibility.refresh(model: model)
        #expect(await transport.version.rawValue == 1)
        #expect(model.compatibility.isBlocking(model))
        #expect(harness.opens == 0)
        await model.shutdownForCompatibility()
    }

    @Test func blockedManualDemoRemainsARecoverableLockout() async throws {
        let harness = CompatibilityLaunchHarness()
        let transport = LaunchCompatibilityTransport(version: 1)
        let context = InstallationRecordingContext(
            currentDevice: InstallationRecordingContext.testing.currentDevice,
            registeredAt: Date(),
            recordingChoice: .unconfirmed,
            isRejoining: false,
        )
        let model = model(
            currentVersion: 2,
            context: context,
            harness: harness,
            transport: transport,
            now: earlyJanuaryDemoDate,
        )
        await model.compatibility.refresh(model: model)
        #expect(!model.compatibility.isBlocking(model))
        let demo = try await model.makeDemoScope()
        #expect(await model.activateDemo(demo) == false)
        #expect(model.compatibility.isBlocking(model))
        #expect(model.activeScope == nil)
        #expect(harness.opens == 0)
        await transport.setVersion(2)
        await model.compatibility.refresh(model: model)
        #expect(!model.compatibility.isBlocking(model))
    }

    @Test func retirementDiscardsAnOpenBeforeReplacement() async throws {
        let harness = CompatibilityLaunchHarness()
        harness.holdNextOpen = true
        let transport = LaunchCompatibilityTransport(version: 1)
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: harness,
            transport: transport,
        )
        let first = Task { try await model.resolveScope() }
        try await waitForAsync { harness.isOpening }
        let retirement = Task { await model.shutdownForCompatibility() }
        try await waitForAsync {
            if case .retiring = model.startupState {
                true
            } else {
                false
            }
        }
        #expect(harness.opens == 1)
        harness.releaseOpen()
        await #expect(throws: CancellationError.self) { try await first.value }
        await retirement.value
        if model.activeScope == nil {
            _ = try await model.resolveScope()
        }
        #expect(harness.opens == 2)
        #expect(harness.stores.first?.store == nil)
        await model.shutdownForCompatibility()
    }

    @Test(arguments: [true, false])
    func recoveryCannotAdmitAnOpeningFromBeforeInvalidation(accountChanged: Bool) async throws {
        let harness = CompatibilityLaunchHarness()
        harness.holdNextOpen = true
        let transport = LaunchCompatibilityTransport(version: 1)
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: harness,
            transport: transport,
        )
        let opening = Task { try await model.resolveScope() }
        try await waitForAsync { harness.isOpening }
        if accountChanged {
            let domain = try model.compatibility.coordinator.requireAccess().domain
            await transport.changeDomain(domain)
            try await waitForAsync { model.compatibility.coordinator.state.allowsStore == false }
        } else {
            await transport.setReadError(.invalidRecord)
            await model.compatibility.refresh(model: model)
            #expect(model.compatibility.coordinator.state.allowsStore == false)
            await transport.setReadError(nil)
        }
        await model.compatibility.refresh(model: model)
        #expect(model.compatibility.coordinator.state.allowsStore)
        harness.releaseOpen()
        await #expect(throws: DataCompatibilityFailure.self) { try await opening.value }
        #expect(model.activeScope == nil)
        #expect(harness.stores.first?.store == nil)
        _ = try await model.resolveScope()
        #expect(harness.opens == 2)
        await model.shutdownForCompatibility()
    }

    @Test func recoveringAccessCannotRevealOrReuseThePreviousScope() async throws {
        let harness = CompatibilityLaunchHarness()
        let transport = LaunchCompatibilityTransport(version: 1)
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: harness,
            transport: transport,
        )
        _ = try await model.resolveScope()
        await transport.changeDomain(.local)
        try await waitForAsync { model.compatibility.coordinator.state.allowsStore == false }
        await model.compatibility.refresh(model: model)
        #expect(model.compatibility.coordinator.state.allowsStore)
        #expect(model.compatibility.isBlocking(model))
        await #expect(throws: DataCompatibilityFailure.self) { try await model.resolveScope() }
        await #expect(throws: DataCompatibilityFailure.self) {
            try await model.discoverRecordingRecommendation(for: .testing)
        }
        #expect(harness.opens == 1)
        await model.shutdownForCompatibility()
        _ = try await model.resolveScope()
        #expect(harness.opens == 2)
        #expect(model.compatibility.isBlocking(model) == false)
        await model.shutdownForCompatibility()
    }

    @Test func onboardingOwnedLogoutDoesNotWaitForItself() async throws {
        let harness = CompatibilityLaunchHarness()
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: harness,
            transport: LaunchCompatibilityTransport(version: 1),
        )
        var finished = false
        model.performOnboarding {
            await model.endSession()
            finished = true
        }
        try await waitForAsync { finished && !model.isCompletingOnboarding }
    }

    @Test func compatibilityRetirementCancelsDemoDuringItsOwnLogout() async throws {
        let transport = LaunchCompatibilityTransport(version: 1)
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: CompatibilityLaunchHarness(),
            transport: transport,
            now: earlyJanuaryDemoDate,
        )
        await model.compatibility.refresh(model: model)
        let demo = try await model.makeDemoScope()
        let logout = CompatibilityWorkHold()
        model.onLoggedOut = { await logout.wait() }
        var activated: Bool?
        model.performOnboarding { activated = await model.activateDemo(demo) }
        try await waitForAsync { logout.isWaiting }

        await transport.setReadError(.invalidRecord)
        await model.compatibility.refresh(model: model)
        #expect(!model.compatibility.coordinator.state.allowsStore)
        let retirement = Task.immediate { await model.shutdownForCompatibility() }
        await transport.setReadError(nil)
        await model.compatibility.refresh(model: model)
        #expect(model.compatibility.coordinator.state.allowsStore)
        logout.release()
        await retirement.value
        #expect(activated == false)
        #expect(!model.isCompletingOnboarding)
        #expect(model.activeScope == nil)
    }

    @Test func cancelledOnboardingCannotWaitOnItsOwnRetirement() async throws {
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: CompatibilityLaunchHarness(),
            transport: LaunchCompatibilityTransport(version: 1),
        )
        let hold = CompatibilityWorkHold()
        model.performOnboarding {
            await hold.wait()
            await #expect(throws: CancellationError.self) { try await model.resolveScope() }
            await model.endSession()
        }
        try await waitForAsync { hold.isWaiting }
        let retirement = Task.immediate { await model.shutdownForCompatibility() }
        hold.release()
        try await waitForAsync { !model.isCompletingOnboarding }
        await retirement.value
        #expect(model.activeScope == nil)
    }

    @Test func retirementCancelsOnboardingAndPreservesInstallationState() async throws {
        let harness = CompatibilityLaunchHarness()
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: harness,
            transport: LaunchCompatibilityTransport(version: 1),
        )
        _ = try await model.resolveScope()
        let hold = CompatibilityWorkHold()
        var completionObservedCancellation = false
        model.performOnboarding {
            await hold.wait()
            completionObservedCancellation = Task.isCancelled
        }
        try await waitForAsync { hold.isWaiting }
        var retirementFinished = false
        let retirement = Task {
            await model.shutdownForCompatibility()
            retirementFinished = true
        }
        try await waitForAsync {
            if case .retiring = model.startupState {
                true
            } else {
                false
            }
        }
        #expect(!retirementFinished)
        #expect(model.isCompletingOnboarding)
        hold.release()
        await retirement.value
        #expect(completionObservedCancellation)
        #expect(!model.isCompletingOnboarding)
        #expect(model.session == nil)
        #expect(model.hasOnboarded)
        #expect(model.installationRecordingContext.automaticRecordingEnabled == true)
    }

    @Test func foregroundPollDetectsAChangeWithoutAPush() async throws {
        let harness = CompatibilityLaunchHarness()
        let transport = LaunchCompatibilityTransport(version: 1)
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: harness,
            transport: transport,
        )
        let clock = CompatibilityPollClock()
        model.compatibility.setPollWait { try await clock.wait($0) }
        await model.compatibility.refresh(model: model)
        model.compatibility.setForeground(true, model: model)
        defer { model.compatibility.setForeground(false, model: model) }
        try await waitForAsync { clock.intervals == [.seconds(600)] }
        #expect(model.compatibility.coordinator.state.allowsStore)
        await transport.setVersion(2)
        clock.tick()
        try await waitForAsync { !model.compatibility.coordinator.state.allowsStore }
        #expect(harness.opens == 0)
    }

    @Test func offlineAccessShortensThePendingWaitUntilVerificationSucceeds() async throws {
        let transport = LaunchCompatibilityTransport(version: 1)
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: CompatibilityLaunchHarness(),
            transport: transport,
        )
        let launcher = WhereLaunch.makeLauncherForTesting(model: model, reason: .userForeground)
        await launcher.run()
        let clock = CompatibilityPollClock()
        model.compatibility.setPollWait { try await clock.wait($0) }
        model.compatibility.setForeground(true, model: model)
        defer { model.compatibility.setForeground(false, model: model) }
        try await waitForAsync { clock.intervals == [.seconds(600)] }

        await transport.setReadError(.unavailable(URLError(.notConnectedToInternet)))
        await model.compatibility.refresh(model: model)
        try await waitForAsync { clock.intervals == [.seconds(600), .seconds(60)] }
        #expect(!model.compatibility.isBlocking(model))

        await transport.setReadError(nil)
        clock.tick()
        try await waitForAsync { clock.intervals == [.seconds(600), .seconds(60), .seconds(600)] }
        #expect(launcher.phase.isReady)
        await model.session?.shutdown()
    }

    @Test func onboardingCompletionHasOneProcessOwnedTask() async throws {
        let harness = CompatibilityLaunchHarness()
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: harness,
            transport: LaunchCompatibilityTransport(version: 1),
        )
        let hold = CompatibilityWorkHold()
        var starts = 0
        model.performOnboarding {
            starts += 1
            await hold.wait()
        }
        try await waitForAsync { hold.isWaiting }
        model.performOnboarding { starts += 1 }
        #expect(starts == 1)
        #expect(model.isCompletingOnboarding)
        hold.release()
        try await waitForAsync { !model.isCompletingOnboarding }
    }

    private func model(
        currentVersion: Int,
        context: InstallationRecordingContext,
        harness: CompatibilityLaunchHarness,
        transport: any DataCompatibilityTransport,
        receipts: LaunchCompatibilityReceipt? = nil,
        now: @escaping @Sendable () -> Date = { Date() },
    ) -> WhereModel {
        let preferences = makePreferences()
        preferences.hasOnboarded = true
        let compatibility = WhereCompatibilityModel(coordinator: DataCompatibilityCoordinator(
            transport: transport,
            receipts: receipts ?? LaunchCompatibilityReceipt(),
            version: .init(rawValue: currentVersion),
        ))
        let location = InstallationLocation(makeSource: { harness.makeLocationSource() })
        return WhereModel.forTesting(
            preferences: preferences,
            installationContextStore: InMemoryInstallationRecordingContextStore(context: context),
            makeBootstrap: {
                CompatibilityLaunchBootstrap(harness: harness, context: $0, location: location)
            },
            logSystem: .isolated(),
            compatibility: compatibility,
            installationLocation: location,
            now: now,
        )
    }

    @Test(arguments: [LifecycleReason.userForeground, .undetermined])
    func blockedLaunchAndDiscoveryNeverOpenHistory(reason: LifecycleReason) async throws {
        let harness = CompatibilityLaunchHarness()
        let transport = LaunchCompatibilityTransport(version: 2)
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: harness,
            transport: transport,
        )
        let launcher = WhereLaunch.makeLauncherForTesting(model: model, reason: reason)
        let launch = Task { await launcher.run() }
        defer { launcher.phase.gateHandle?.fail(CancellationError()); launch.cancel() }
        try await waitForAsync { launcher.phase.isAwaitingGate(LaunchStepID.compatibility) }
        #expect(harness.opens == 0)
        await #expect(throws: DataCompatibilityFailure.self) {
            try await model.discoverRecordingRecommendation(for: .testing)
        }
        #expect(harness.discoveries == 0)
        #expect(model.session == nil)
        try await waitForAsync { harness.source.stops > 0 }
    }

    @Test func launchKeepsTheSameSplashThroughCloudVerificationAndStoreOpening() async throws {
        let verification = CompatibilityWorkHold()
        let harness = CompatibilityLaunchHarness()
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: harness,
            transport: LaunchCompatibilityTransport(version: 1, firstRead: verification),
        )
        let launcher = WhereLaunch.makeLauncherForTesting(model: model, reason: .undetermined)
        let launch = Task { await launcher.run() }
        defer {
            harness.holdNextOpen = false
            verification.release()
            harness.releaseOpen()
            launch.cancel()
        }
        try await waitForAsync { verification.isWaiting }
        let host = UIHostingController(rootView: RootView(
            model: model,
            launcher: launcher,
            primaryAppIconName: "AppIcon",
            presentationVisibilityOverride: true,
        ))
        try await show(host) { controller in
            controller.view.window?.layer.speed = 1
            let foreground = Task { await launcher.enterForeground() }
            defer { foreground.cancel() }
            let caption = String(localized: .launchCaptionTitle)
            try await waitForAsync { HostedAccessibility.isVisible(caption, in: controller.view) }
            #expect(model.compatibility.isBlocking(model))
            #expect(harness.opens == 0)

            // A second splash would lose the slow-launch caption when verification finishes.
            harness.holdNextOpen = true
            verification.release()
            try await waitForAsync { harness.isOpening }
            controller.view.layoutIfNeeded()
            #expect(HostedAccessibility.isVisible(caption, in: controller.view))
            harness.releaseOpen()
            try await waitForAsync { launcher.phase.isReady }
            await foreground.value
        }
        await launch.value
        await model.shutdownForCompatibility()
    }

    @Test func updateLockoutCanBrowseAppUpdatesWithoutOpeningHistory() async throws {
        let harness = CompatibilityLaunchHarness()
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: harness,
            transport: LaunchCompatibilityTransport(version: 2),
        )
        let launcher = WhereLaunch.makeLauncherForTesting(model: model, reason: .userForeground)
        let host = UIHostingController(rootView: RootView(
            model: model,
            launcher: launcher,
            primaryAppIconName: "AppIcon",
            updates: InstallerPreview.model(.available),
        ))
        try await show(host) { controller in
            controller.view.window?.layer.speed = 1
            let launch = Task { await launcher.run() }
            defer { launcher.phase.gateHandle?.fail(CancellationError()); launch.cancel() }
            try await waitForAsync { launcher.phase.isAwaitingGate(LaunchStepID.compatibility) }
            let updatesLabel = String(localized: .updatesTitle)
            let doneLabel = String(localized: .commonDone)
            try await activateButton(updatesLabel, in: controller.view)
            let updates = try await presentedSheet(from: controller)

            for _ in 0 ..< 2 {
                try await activateButton("Other Builds", in: updates.view)
                let browser = try await presentedSheet(from: updates)
                try await activateButton(doneLabel, in: browser.view)
                try await waitForAsync { updates.presentedViewController == nil }
            }

            try await activateButton(doneLabel, in: updates.view)
            try await waitForAsync {
                controller.presentedViewController == nil
                    && HostedAccessibility.isVisible(updatesLabel, in: controller.view)
            }
            let retryLabel = String(localized: .compatibilityRetry)
            #expect(HostedAccessibility.isVisible(retryLabel, in: controller.view) == false)
            #expect(model.compatibility.isBlocking(model))
            #expect(harness.opens == 0)
        }
    }

    private func activateButton(_ label: String, in view: UIView) async throws {
        try await waitForAsync { HostedAccessibility.isVisible(label, in: view) }
        let button = try #require(HostedAccessibility.objects(in: view).first {
            $0.accessibilityLabel == label && $0.accessibilityTraits.contains(.button)
                && $0.accessibilityFrame.intersects(view.convert(view.bounds, to: nil))
        }, "Visible button named \(label)")
        if let control = button as? UIControl {
            control.sendActions(for: .touchUpInside)
        } else {
            try #require(button.accessibilityActivate())
        }
    }

    private func presentedSheet(from controller: UIViewController) async throws
        -> UIViewController
    {
        try await waitForAsync {
            guard let sheet = controller.presentedViewController else { return false }
            return !sheet.isBeingPresented && sheet.transitionCoordinator == nil
        }
        return try #require(controller.presentedViewController)
    }

    @Test func waitingViewerRecoversWithOneFreshScope() async throws {
        let harness = CompatibilityLaunchHarness()
        let transport = LaunchCompatibilityTransport(version: 1)
        let model = model(
            currentVersion: 2,
            context: InstallationRecordingContext.testing.settingAutomaticRecordingEnabled(
                false,
                at: Date(),
            ),
            harness: harness,
            transport: transport,
        )
        var reloads = 0
        model.compatibility.onAccessChanged = { reloads += 1 }
        let launcher = WhereLaunch.makeLauncherForTesting(model: model, reason: .userForeground)
        let launch = Task { await launcher.run() }
        try await waitForAsync { launcher.phase.isAwaitingGate(LaunchStepID.compatibility) }
        #expect(harness.opens == 0)
        #expect(reloads == 1, "Initial blocked evidence invalidates an existing widget timeline")
        let clock = CompatibilityPollClock()
        model.compatibility.setPollWait { try await clock.wait($0) }
        model.compatibility.setForeground(true, model: model)
        defer { model.compatibility.setForeground(false, model: model) }
        try await waitForAsync { clock.intervals == [.seconds(30)] }
        await transport.setVersion(2)
        clock.tick()
        try await waitForAsync { clock.intervals == [.seconds(30), .seconds(600)] }
        await launch.value
        #expect(launcher.phase.isReady)
        #expect(harness.opens == 1)
        #expect(model.installationRecordingContext.automaticRecordingEnabled == false)
        await model.compatibility.refresh(model: model)
        #expect(reloads == 2, "Recovery reloads once; repeated allowed decisions do not")
        await model.session?.shutdown()
    }

    @Test func runningLockoutReleasesStoreAndPreservesConsent() async throws {
        let harness = CompatibilityLaunchHarness()
        let transport = LaunchCompatibilityTransport(version: 1)
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: harness,
            transport: transport,
        )
        var reloads = 0
        model.compatibility.onAccessChanged = { reloads += 1 }
        let launcher = WhereLaunch.makeLauncherForTesting(model: model, reason: .userForeground)
        await launcher.run()
        #expect(model.session?.isTracking == true)
        #expect(reloads == 1)
        weak var oldSession = model.session
        let storeReference = try #require(harness.stores.first)
        var blocked = false
        model.compatibility.onBlocked = { _ in blocked = true }
        await transport.setVersion(2)
        await model.compatibility.refresh(model: model)
        try await waitForAsync { launcher.phase.isAwaitingGate(LaunchStepID.compatibility) }
        #expect(blocked)
        await model.compatibility.refresh(model: model)
        #expect(reloads == 2, "Withdrawal reloads once; repeated blocks do not")
        #expect(model.session == nil)
        #expect(model.hasOnboarded)
        #expect(model.installationRecordingContext.automaticRecordingEnabled == true)
        try await waitForAsync { oldSession == nil && storeReference.store == nil }
        #expect(harness.opens == 1)
        launcher.phase.gateHandle?.fail(CancellationError())
    }

    /// CompatibilityLockout.BlockedScopeHasRetirement: recovery still owns the previous
    /// teardown task when a detached launch step has not returned.
    @Test func lockoutDuringRecoveryRetiresTheReplacementScope() async throws {
        let harness = CompatibilityLaunchHarness()
        let transport = LaunchCompatibilityTransport(version: 1)
        let model = model(
            currentVersion: 1,
            context: .testing,
            harness: harness,
            transport: transport,
        )
        let hold = CompatibilityRecoveryHold()
        let launcher = LifecycleRunner(
            reason: .userForeground,
            plan: WhereLaunch.plan(for: model, onServicesReady: { _ in }).detached { hold },
        )
        model.compatibility.bind(model: model, launcher: launcher)
        defer {
            hold.release()
            launcher.phase.gateHandle?.fail(CancellationError())
        }
        await launcher.run()
        await transport.setReadError(.invalidRecord)
        await model.compatibility.refresh(model: model)
        try await waitForAsync { launcher.phase.isAwaitingGate(LaunchStepID.compatibility) }

        await transport.setReadError(nil)
        await model.compatibility.refresh(model: model)
        try await waitForAsync { hold.isWaiting && launcher.phase.isReady }
        #expect(harness.opens == 2)
        weak var recoveredSession = model.session
        let recoveredStore = try #require(harness.stores.last)
        #expect(await model.session?.services.ingestor.isActive == true)

        await transport.setReadError(.invalidRecord)
        await model.compatibility.refresh(model: model)
        #expect(model.compatibility.isBlocking(model))
        try await waitForAsync { !launcher.phase.isReady }
        // GPS stops before teardown joins the held, cancellation-insensitive launch work.
        #expect(hold.isWaiting)
        #expect(await model.session?.services.ingestor.isActive == false)
        hold.release()
        try await waitForAsync { launcher.phase.isAwaitingGate(LaunchStepID.compatibility) }
        try await waitForAsync { recoveredSession == nil && recoveredStore.store == nil }
        #expect(model.session == nil)
        #expect(harness.opens == 2)
        #expect(model.installationRecordingContext.automaticRecordingEnabled == true)
    }

    @Test func initialOffChoiceBecomesVisibleLockoutWithoutOpeningStore() async throws {
        let harness = CompatibilityLaunchHarness()
        let transport = LaunchCompatibilityTransport(version: 1)
        let unconfirmed = InstallationRecordingContext(
            currentDevice: InstallationRecordingContext.testing.currentDevice,
            registeredAt: Date(),
            recordingChoice: .unconfirmed,
            isRejoining: false,
        )
        let model = model(
            currentVersion: 2,
            context: unconfirmed,
            harness: harness,
            transport: transport,
        )
        await model.compatibility.refresh(model: model)
        #expect(!model.compatibility.isBlocking(model))
        try model.confirmInitialRecordingChoice(isEnabled: false)
        await model.compatibility.refresh(model: model)
        #expect(model.compatibility.isBlocking(model))
        #expect(harness.opens == 0)
    }
}
