import Foundation
import LifecycleKit
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@_spi(Testing) @testable import WhereUI

@MainActor
struct OnboardingFlowModelTests {
    @Test func startsAtTheRequestedPhaseAndUsesTheHardwareRecommendation() {
        let model = makeModel(startsAtRecordingChoice: true)

        #expect(model.phase == .recording)
        #expect(model.recordingEnabled)
        #expect(model.deviceName == "iPhone 15 Pro")
    }

    @Test func finalIntroPageAdvancesToThemeSelection() {
        let model = makeModel(startsAtRecordingChoice: false)
        model.page = OnboardingPage.all.count - 1

        model.advanceIntro(pageCount: OnboardingPage.all.count)

        #expect(model.phase == .theme)
    }

    @Test func normalThemeSelectionContinuesToRegionSelection() {
        let model = makeModel(startsAtRecordingChoice: false)

        model.continueAfterThemeSelection()

        #expect(model.phase == .pickRegions)
    }

    @Test func restoredThemeSelectionContinuesToRecordingConfirmation() {
        let model = makeModel(startsAtRecordingChoice: false)
        model.handleRestoreSelection(.success(URL(fileURLWithPath: "/tmp/where-theme-test.zip")))
        model.chooseRestoreStrategy(.merge)

        #expect(model.phase == .theme)
        model.continueAfterThemeSelection()

        #expect(model.phase == .recording)
    }

    @Test(arguments: [false, true])
    func skipsLocationWhenRecordingIsOffOrAlwaysIsAlreadyGranted(recording: Bool) async throws {
        let source = CompatibilityLocationSource(status: recording ? .always : .notDetermined)
        let app = try makeApp(store: TestStore(), source: source)
        let flow = makeModel(startsAtRecordingChoice: true)
        flow.recordingEnabled = recording

        flow.continueSetup(from: .recording, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }

        #expect(app.hasOnboarded)
        #expect(app.installationRecordingContext.automaticRecordingEnabled == recording)
        #expect(source.permissionRequests == 0)
    }

    @Test(arguments: [LocationAuthorizationStatus.denied, .restricted])
    func existingDenialGoesStraightToReviewWithoutRequestingAgain(
        status: LocationAuthorizationStatus,
    ) async throws {
        let source = CompatibilityLocationSource(status: status)
        let app = try makeApp(store: TestStore(), source: source)
        let flow = makeModel(startsAtRecordingChoice: true)

        flow.continueSetup(from: .recording, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(flow.phase == .locationAccess(.review))
        #expect(!app.hasOnboarded)

        flow.continueSetup(from: .locationAccess(.review), using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(app.hasOnboarded)
        #expect(source.permissionRequests == 0)
    }

    @Test func denialDuringSetupStillLetsTheUserContinue() async throws {
        let source = CompatibilityLocationSource(status: .notDetermined)
        source.nextPermissionDecision = { .denied }
        let app = try makeApp(store: TestStore(), source: source)
        let flow = makeModel(startsAtRecordingChoice: true)
        flow.continueSetup(from: .recording, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(flow.phase == .locationAccess(.request))

        flow.continueSetup(from: .locationAccess(.request), using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(flow.phase == .locationAccess(.review))
        #expect(!app.hasOnboarded)

        flow.continueSetup(from: .locationAccess(.review), using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(app.hasOnboarded)
        #expect(source.permissionRequests == 1)
    }

    @Test func cancelledPermissionRequestLeavesTheInstallationUnconfirmed() async throws {
        let harness = CompatibilityLaunchHarness()
        harness.initialAuthorization = .notDetermined
        let context = InstallationRecordingContext(
            currentDevice: .preview,
            registeredAt: Date(),
            recordingChoice: .unconfirmed,
            isRejoining: false,
        )
        let app = WhereModel.forTesting(
            preferences: makePreferences(),
            installationContextStore: InMemoryInstallationRecordingContextStore(context: context),
            makeBootstrap: { CompatibilityLaunchBootstrap(harness: harness, context: $0) },
            logSystem: .isolated(),
            compatibility: .init(coordinator: .local(version: .current)),
            installationLocation: .init(makeSource: { harness.makeLocationSource() }),
        )
        let flow = OnboardingFlowModel(
            gate: LifecycleGateHandle(id: LaunchStepID.onboarding, reason: .userForeground),
            installationContext: context,
            startsAtRecordingChoice: true,
            initialTheme: .standard,
        )
        flow.continueSetup(from: .recording, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        let permission = CompatibilityWorkHold()
        harness.source.nextPermissionDecision = {
            await permission.wait()
            return .always
        }
        flow.continueSetup(from: .locationAccess(.request), using: app)
        try await waitForAsync { permission.isWaiting }
        let pending = app.cancelPendingOnboarding()
        permission.release()
        await pending?.value

        #expect(flow.phase == .locationAccess(.request))
        #expect(!app.hasConfirmedRecordingChoice)
        #expect(!app.hasOnboarded)
        #expect(harness.opens == 0)
    }

    @Test(arguments: [LocationAuthorizationStatus.notDetermined, .whenInUse])
    func restoreWaitsForLocationReviewThenShowsRecordProgress(
        status: LocationAuthorizationStatus,
    ) async throws {
        let store = try TestStore()
        let source = CompatibilityLocationSource(status: status)
        let app = makeApp(store: store, source: source)
        let scope = try #require(app.activeScope)
        try await store.perform {
            try await store.setManualDay(DayPresence(
                day: CalendarDay(year: 2026, month: 3, day: 1),
                regions: [.california],
                changedByDeviceID: CurrentRecordingDevice.preview.id,
            ))
            try await store.setPrimaryRegions([.init(
                region: .california,
                appearance: nil,
                order: 0,
                changedByDeviceID: CurrentRecordingDevice.preview.id,
            )])
        }
        let archive = try await scope.services.backup.exportBackup()
        defer { try? FileManager.default.removeItem(at: archive.deletingLastPathComponent()) }
        let flow = makeModel(startsAtRecordingChoice: false)
        flow.handleRestoreSelection(.success(archive))
        flow.chooseRestoreStrategy(.merge)
        flow.continueAfterThemeSelection()

        var progress: OnboardingIntroState.RestoreProgress? {
            guard case let .restoringBackup(value) = flow.intro.activity else { return nil }
            return value
        }
        flow.continueSetup(from: .recording, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(flow.phase == .locationAccess(.request))
        #expect(source.permissionRequests == 0)
        #expect(progress == nil)

        flow.continueSetup(from: .recording, using: app)
        #expect(!app.isCompletingOnboarding)

        let permission = CompatibilityWorkHold()
        source.nextPermissionDecision = {
            await permission.wait()
            // The Always upgrade may still be pending when the initial request returns.
            return .whenInUse
        }
        flow.continueSetup(from: .locationAccess(.request), using: app)
        try await waitForAsync { permission.isWaiting }
        #expect(flow.phase == .locationAccess(.request))
        #expect(progress == nil)
        permission.release()
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(flow.phase == .locationAccess(.review))
        #expect(progress == nil)
        #expect(!app.hasOnboarded)

        let gate = TestStore.OperationGate()
        await store.gateNextPrimaryRegionsWrite(with: gate)
        flow.continueSetup(from: .locationAccess(.review), using: app)
        do {
            try await waitForAsync { progress == .records(0.5) }
        } catch {
            await gate.release()
            await app.cancelPendingOnboarding()?.value
            throw error
        }
        #expect(flow.phase == .intro)
        #expect(!app.hasOnboarded)
        await gate.release()
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(progress == .finishing)
        #expect(app.hasOnboarded)
        #expect(source.permissionRequests == 1)
    }

    private func makeApp(store: TestStore, source: any LocationSource) -> WhereModel {
        WhereModel.forTesting(
            services: WhereServices.forTesting(store: store, locationSource: source),
            preferences: makePreferences(),
            logSystem: .isolated(),
            compatibility: .init(coordinator: .local(version: .current)),
            installationLocation: .init(makeSource: { source }),
        )
    }

    private func makeModel(startsAtRecordingChoice: Bool) -> OnboardingFlowModel {
        OnboardingFlowModel(
            gate: LifecycleGateHandle(
                id: LaunchStepID.onboarding,
                reason: .userForeground,
            ),
            installationContext: .testing,
            startsAtRecordingChoice: startsAtRecordingChoice,
            initialTheme: .standard,
        )
    }
}
