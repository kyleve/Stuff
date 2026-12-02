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

        #expect(model.phase == .location)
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

        #expect(model.phase == .location)
    }

    @Test func restoreShowsProgressWhileRecordsAreBeingWritten() async throws {
        let store = try TestStore()
        let services = WhereServices.forTesting(
            store: store,
            locationSource: ScriptedLocationSource(),
        )
        let app = WhereModel.forTesting(
            services: services,
            preferences: makePreferences(),
            logSystem: .isolated(),
            compatibility: .init(coordinator: .local(version: .current)),
            installationLocation: .init(makeSource: { ScriptedLocationSource() }),
        )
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
        let archive = try await services.backup.exportBackup()
        defer { try? FileManager.default.removeItem(at: archive.deletingLastPathComponent()) }
        let gate = TestStore.OperationGate()
        await store.gateNextPrimaryRegionsWrite(with: gate)
        let flow = makeModel(startsAtRecordingChoice: false)
        flow.handleRestoreSelection(.success(archive))
        flow.chooseRestoreStrategy(.merge)
        flow.recordingEnabled = false

        var progress: OnboardingIntroState.RestoreProgress? {
            guard case let .restoringBackup(value) = flow.intro.activity else { return nil }
            return value
        }
        flow.finish(using: app)
        #expect(flow.phase == .intro)
        #expect(progress == .preparing)
        do {
            try await waitForAsync { progress == .records(0.5) }
        } catch {
            await gate.release()
            await app.cancelPendingOnboarding()?.value
            throw error
        }
        #expect(app.hasOnboarded == false)
        await gate.release()
        try await waitForAsync { !app.isCompletingOnboarding }
        #expect(progress == .finishing)
        #expect(app.hasOnboarded)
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
