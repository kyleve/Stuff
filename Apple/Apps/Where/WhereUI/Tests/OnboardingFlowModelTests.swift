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

    @Test func emptyHistoryAllowsContinuingWithoutSavingSuggestedDefaults() async throws {
        let store = try TestStore()
        let app = makeApp(store: store, source: ScriptedLocationSource())
        let flow = try await startRegionCheck(using: app)

        #expect(flow.phase == .pickRegions)
        #expect(!flow.selection.hasSelection)
        flow.continueAfterRegions(from: .pickRegions, using: app)
        #expect(flow.phase == .recording)
        flow.recordingEnabled = false
        flow.continueSetup(from: .recording, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }

        #expect(app.hasOnboarded)
        #expect(await store.savedRegionCheckCount == 1)
        #expect(try await !store.hasSavedPrimaryRegions())
        #expect(await store.primaryRegionWriteCount == 0)
    }

    @Test(arguments: [false, true], [1, 6])
    func savedRegionsSkipEditingAndKeepLateArrivals(
        recording: Bool,
        initialCount: Int,
    ) async throws {
        let store = try TestStore()
        let app = makeApp(store: store, source: CompatibilityLocationSource(status: .always))
        let author = RecordingDeviceID(rawValue: UUID())
        let saved = PrimaryRegionDraft.supportedRegions.prefix(6).enumerated()
            .map { index, region in
                PrimaryRegion(
                    region: region,
                    appearance: index == 0 ? .init(
                        color: .orange,
                        emoji: "🍁",
                        symbolName: .starFill,
                    ) : nil,
                    order: index,
                    changedByDeviceID: author,
                )
            }
        try await store
            .perform { try await store.setPrimaryRegions(Array(saved.prefix(initialCount))) }
        let flow = try await startRegionCheck(using: app)
        #expect(flow.phase == .recording)
        #expect(!flow.selection.hasSelection)
        if initialCount < saved.count {
            try await store.perform { try await store.setPrimaryRegions(saved) }
        }
        let writes = await store.primaryRegionWriteCount
        flow.recordingEnabled = recording
        flow.continueSetup(from: .recording, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }

        #expect(app.hasOnboarded)
        #expect(app.installationRecordingContext.automaticRecordingEnabled == recording)
        #expect(await store.savedRegionCheckCount == 1)
        #expect(await store.primaryRegionWriteCount == writes)
        #expect(try await store.primaryRegions() == saved)
    }

    @Test func firstSelectionChecksSavedRowsOnlyAtDiscoveryAndInsideTheSave() async throws {
        let store = try TestStore()
        let app = makeApp(store: store, source: ScriptedLocationSource())
        let flow = try await makeFirstSelection(using: app)
        #expect(await store.savedRegionCheckCount == 1)

        flow.continueSetup(from: .recording, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }

        #expect(app.hasOnboarded)
        #expect(await store.savedRegionCheckCount == 2)
        #expect(await store.primaryRegionWriteCount == 1)
        #expect(try await store.primaryRegions().map(\.region) == [.newYork])
    }

    @Test func failedReadOffersRetryWithoutShowingThePicker() async throws {
        let store = try TestStore()
        let app = makeApp(store: store, source: ScriptedLocationSource())
        await store.failNextSavedRegionCheck()
        let flow = try await startRegionCheck(using: app)
        guard case let .regionNotice(notice) = flow.phase,
              case let .readFailed(error) = notice.reason
        else {
            Issue.record("An unreadable selection must keep setup waiting for Retry.")
            return
        }
        #expect(error is SavedRegionCheckFailure)
        #expect(!app.hasOnboarded)
        #expect(await store.primaryRegionWriteCount == 0)
        try await seedOntario(in: store)
        flow.continueAfterNotice(notice, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(flow.phase == .recording)
    }

    @Test func arrivingRegionsDiscardTheFirstDraftAndKeepRecordingConsent() async throws {
        let store = try TestStore()
        let app = makeApp(store: store, source: ScriptedLocationSource())
        let flow = try await makeFirstSelection(using: app)
        try await seedOntario(in: store)
        flow.continueSetup(from: .recording, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }

        guard case let .regionNotice(notice) = flow.phase,
              case .historyChanged = notice.reason
        else {
            Issue.record("Setup should explain why it dropped the draft.")
            return
        }
        #expect(!flow.selection.hasSelection)
        #expect(!app.hasOnboarded)
        #expect(app.installationRecordingContext.automaticRecordingEnabled == false)
        flow.continueAfterNotice(notice, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(app.hasOnboarded)
        #expect(await store.primaryRegionWriteCount == 1)
        #expect(try await store.primaryRegions().map(\.region) == [.ontario])
    }

    @Test(arguments: [false, true])
    func aResetInvalidatesBothADraftAndASkip(hasDraft: Bool) async throws {
        let store = try TestStore()
        let app = makeApp(store: store, source: ScriptedLocationSource())
        let flow: OnboardingFlowModel
        if hasDraft {
            flow = try await makeFirstSelection(using: app)
        } else {
            try await seedOntario(in: store)
            flow = try await startRegionCheck(using: app)
            flow.recordingEnabled = false
        }
        let writes = await store.primaryRegionWriteCount
        try await store.perform {
            _ = try await store.rotateDataGeneration(
                reason: .accountReset,
                changedBy: CurrentRecordingDevice.preview.id,
                at: Date(),
            )
        }
        flow.continueSetup(from: .recording, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        guard case let .regionNotice(notice) = flow.phase,
              case .historyChanged = notice.reason
        else {
            Issue.record("A reset requires a fresh check even if the picker was skipped.")
            return
        }
        #expect(!app.hasOnboarded)
        flow.continueAfterNotice(notice, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(flow.phase == .pickRegions)
        #expect(!flow.selection.hasSelection)
        #expect(await store.primaryRegionWriteCount == writes)
    }

    @Test(arguments: [false, true])
    func retryKeepsTheFirstSelectionAndNeverReplaysACommittedWrite(
        lostAcknowledgement: Bool,
    ) async throws {
        let store = try TestStore()
        let app = makeApp(store: store, source: ScriptedLocationSource())
        let flow = try await makeFirstSelection(using: app)
        if lostAcknowledgement {
            await store.loseNextRegionAcknowledgement()
        } else {
            await store.failNextPrimaryRegionsWrite()
        }
        flow.continueSetup(from: .recording, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        guard case let .regionNotice(notice) = flow.phase,
              case let .saveFailed(error) = notice.reason
        else {
            Issue.record("A failed save must leave setup incomplete.")
            return
        }
        #expect(error is PrimaryRegionSaveFailure)
        #expect(!app.hasOnboarded)
        #expect(flow.selection.selectedRegions == [.newYork])
        #expect(try await store.hasSavedPrimaryRegions() == lostAcknowledgement)
        flow.continueAfterNotice(notice, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        if lostAcknowledgement {
            guard case let .regionNotice(change) = flow.phase,
                  case .historyChanged = change.reason
            else {
                Issue.record("A committed selection should trigger a fresh check.")
                return
            }
            flow.continueAfterNotice(change, using: app)
            try await waitForAsync { !app.isCompletingOnboarding }
        }
        #expect(app.hasOnboarded)
        #expect(app.installationRecordingContext.automaticRecordingEnabled == false)
        #expect(await store.primaryRegionWriteCount == (lostAcknowledgement ? 1 : 2))
        #expect(try await store.primaryRegions().map(\.region) == [.newYork])
    }

    @Test func restoredThemeSelectionContinuesToRecordingConfirmation() throws {
        let app = try makeApp(store: TestStore(), source: ScriptedLocationSource())
        let model = makeModel(startsAtRecordingChoice: false)
        model.handleRestoreSelection(.success(URL(fileURLWithPath: "/tmp/where-theme-test.zip")))
        model.chooseRestoreStrategy(.merge)

        #expect(model.phase == .theme)
        model.continueAfterThemeSelection(using: app)

        #expect(model.phase == .recording)
    }

    @Test func firstRecorderChecksRegionsOnlyAfterPermissionReview() async throws {
        let harness = CompatibilityLaunchHarness()
        harness.initialAuthorization = .notDetermined
        let context = InstallationRecordingContext(
            currentDevice: .preview,
            registeredAt: Date(),
            recordingChoice: .unconfirmed,
            isRejoining: false,
        )
        let transport = LaunchCompatibilityTransport(version: 1)
        let app = WhereModel.forTesting(
            preferences: makePreferences(),
            installationContextStore: InMemoryInstallationRecordingContextStore(context: context),
            makeBootstrap: { CompatibilityLaunchBootstrap(harness: harness, context: $0) },
            logSystem: .isolated(),
            compatibility: .init(coordinator: DataCompatibilityCoordinator(
                transport: transport,
                receipts: LaunchCompatibilityReceipt(),
                version: .init(rawValue: 2),
            )),
            installationLocation: .init(makeSource: { harness.makeLocationSource() }),
        )
        let flow = try await startRegionCheck(using: app)
        #expect(flow.phase == .recording)
        flow.recordingEnabled = true
        flow.continueSetup(from: .recording, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(flow.phase == .locationAccess(.request))
        flow.continueSetup(from: .locationAccess(.request), using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(flow.phase == .locationAccess(.review))
        #expect(harness.opens == 0)
        #expect(!app.hasConfirmedRecordingChoice)

        flow.continueSetup(from: .locationAccess(.review), using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(app.hasConfirmedRecordingChoice)
        #expect(flow.phase == .pickRegions)
        #expect(app.activeScope == nil)
        #expect(!app.hasOnboarded)
        flow.continueAfterRegions(from: .pickRegions, using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(app.hasOnboarded)
        #expect(harness.opens == 1)
        #expect(harness.source.permissionRequests == 1)
        await app.shutdownForCompatibility()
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
        flow.continueAfterThemeSelection(using: app)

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

    private func startRegionCheck(using app: WhereModel) async throws -> OnboardingFlowModel {
        let flow = OnboardingFlowModel(
            gate: LifecycleGateHandle(id: LaunchStepID.onboarding, reason: .userForeground),
            installationContext: app.installationRecordingContext,
            startsAtRecordingChoice: false,
            initialTheme: .standard,
        )
        flow.phase = .theme
        flow.continueAfterThemeSelection(using: app)
        try await waitForAsync { !app.isCompletingOnboarding }
        return flow
    }

    private func makeFirstSelection(using app: WhereModel) async throws -> OnboardingFlowModel {
        let flow = try await startRegionCheck(using: app)
        #expect(flow.phase == .pickRegions)
        flow.selection.toggle(.newYork)
        flow.continueAfterRegions(from: .pickRegions, using: app)
        #expect(flow.phase == .customize)
        flow.continueAfterRegions(from: .customize, using: app)
        #expect(flow.phase == .recording)
        flow.recordingEnabled = false
        return flow
    }

    private func seedOntario(in store: TestStore) async throws {
        try await store.perform {
            try await store.setPrimaryRegions([.init(
                region: .ontario,
                appearance: nil,
                order: 0,
                changedByDeviceID: RecordingDeviceID(rawValue: UUID()),
            )])
        }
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
