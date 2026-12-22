#if DEBUG
    import Foundation
    import LifecycleKit
    import TestHostSupport
    import Testing
    @_spi(Testing) import WhereCore
    @testable import WhereUI

    @MainActor
    struct DeveloperOnboardingModelTests {
        @Test func completingTheFlowChangesOnlyItsOwnWorld() async throws {
            let live = PreviewSupport.loadedModel()
            let liveScope = live.activeScope
            let liveSession = live.session
            let liveTheme = live.theme
            let liveContext = live.installationRecordingContext
            let preview = makePreview()
            let drive = Task { await preview.run() }
            let handle = try await gate(in: preview)
            #expect(preview.model.activeScope == nil)
            #expect(!preview.model.hasOnboarded)
            #expect(!preview.model.hasConfirmedRecordingChoice)
            let flow = makeFlow(preview, gate: handle)
            #expect(flow.deviceName == "iPhone 15 Pro")
            #expect(flow.installationContext.currentDevice.id != CurrentRecordingDevice.preview.id)
            flow.deviceName = "Travel\nPhone"
            flow.phase = .theme
            flow.selectTheme(.alternate, using: preview.model)
            flow.continueAfterThemeSelection(using: preview.model)
            try await waitForAsync { !preview.model.isCompletingOnboarding }
            #expect(flow.phase == .pickRegions)
            flow.selection.toggle(.california)
            flow.continueAfterRegions(from: .pickRegions, using: preview.model)
            #expect(flow.phase == .customize)
            flow.continueAfterRegions(from: .customize, using: preview.model)
            #expect(flow.phase == .recording)
            await flow.discoverRecordingDevices(using: preview.model)
            #expect(preview.model.activeScope == nil)
            flow.continueSetup(from: .recording, using: preview.model)
            try await waitForAsync { flow.phase == .locationAccess(.request) }
            flow.continueSetup(from: .locationAccess(.request), using: preview.model)
            try await waitForAsync { flow.phase == .locationAccess(.review) }
            #expect(!preview.model.hasConfirmedRecordingChoice)
            #expect(preview.model.activeScope == nil)
            flow.continueSetup(from: .locationAccess(.review), using: preview.model)
            await drive.value

            let scope = try #require(preview.model.activeScope)
            #expect(preview.model.hasOnboarded)
            #expect(preview.model.hasConfirmedRecordingChoice)
            let devices = try await scope.services.recording.devices()
            let currentDevice = devices.first(where: \.isCurrentDevice)
            let device = try #require(currentDevice)
            #expect(device.device.displayName == "Travel Phone")
            #expect(device.device.hardwareModelIdentifier == "iPhone16,1")
            #expect(preview.model.theme == .alternate)
            #expect(try await scope.services.primaryRegions().map(\.region) == [.california])
            #expect(await scope.services.ingestor.authorizationStatus() == .always)
            #expect(preview.model.session == nil)
            #expect(scope.logStore == nil)
            #expect(preview.model.onboardingWelcome.phase == .waiting)
            #expect(!live.onboardingWelcome.isPresented)
            #expect(live.activeScope === liveScope)
            #expect(live.session === liveSession)
            #expect(live.theme == liveTheme)
            #expect(live.installationRecordingContext == liveContext)
            await preview.close().value
            #expect(preview.model.activeScope == nil)
        }

        @Test func demoCompletesOnlyThePreviewGate() async throws {
            let live = PreviewSupport.loadedModel()
            let liveScope = live.activeScope
            let liveSession = live.session
            let liveContext = live.installationRecordingContext
            let liveTheme = live.theme
            let preview = makePreview()
            let drive = Task { await preview.run() }
            let flow = try await makeFlow(preview, gate: gate(in: preview))
            flow.enterDemoMode(using: preview.model)
            await drive.value
            #expect(preview.model.isInDemoMode)
            #expect(preview.model.session == nil)
            #expect(!preview.model.hasConfirmedRecordingChoice)
            #expect(preview.model.onboardingWelcome.phase == .waiting)
            #expect(live.activeScope === liveScope)
            #expect(live.session === liveSession)
            #expect(live.installationRecordingContext == liveContext)
            #expect(live.theme == liveTheme)
            #expect(!live.onboardingWelcome.isPresented)
            await preview.close().value
            #expect(preview.model.activeScope == nil)
            #expect(!preview.model.onboardingWelcome.isPresented)
        }

        @Test func closingAndReopeningStartsFresh() async throws {
            let preview = makePreview()
            let drive = Task { await preview.run() }
            _ = try await gate(in: preview)
            preview.model.previewTheme(.alternate)
            await preview.close().value
            await drive.value
            let reopened = makePreview()
            #expect(reopened.model.activeScope == nil)
            #expect(!reopened.model.hasOnboarded)
            #expect(!reopened.model.hasConfirmedRecordingChoice)
            #expect(reopened.model.theme == .standard)
            #expect(reopened.model.installationRecordingContext.currentDevice.id
                != preview.model.installationRecordingContext.currentDevice.id)
        }

        @Test func closingDrainsPendingOnboardingBeforeReleasingTheScope() async throws {
            let preview = makePreview()
            let drive = Task { await preview.run() }
            _ = try await gate(in: preview)
            _ = try preview.model.confirmInitialRecordingChoice(isEnabled: false)
            let scope = try await preview.model.resolveScope()
            let hold = CompatibilityWorkHold()
            var wasCancelled = false
            preview.model.performOnboarding {
                await hold.wait()
                wasCancelled = Task.isCancelled
            }
            try await waitForAsync { hold.isWaiting }
            let cleanup = preview.close()
            await drive.value
            #expect(preview.model.activeScope === scope)
            hold.release()
            await cleanup.value
            #expect(wasCancelled)
            #expect(!preview.model.isCompletingOnboarding)
            #expect(preview.model.activeScope == nil)
            #expect(!preview.model.onboardingWelcome.isPresented)
        }

        @Test func closingWhileEnteringDemoLeavesThePreviewLoggedOut() async throws {
            let preview = makePreview()
            let drive = Task { await preview.run() }
            let flow = try await makeFlow(preview, gate: gate(in: preview))
            flow.enterDemoMode(using: preview.model)
            #expect(preview.model.isCompletingOnboarding)
            await preview.close().value
            await drive.value
            #expect(!preview.model.isCompletingOnboarding)
            #expect(preview.model.activeScope == nil)
            #expect(!preview.model.onboardingWelcome.isPresented)
        }

        @Test func closingDuringStartupDoesNotLeaveAParkedDrive() async {
            let preview = makePreview()
            let drive = Task { await preview.run() }
            await Task.yield()
            preview.close()
            await drive.value
            #expect(preview.model.activeScope == nil)
        }

        @Test func restoringABackupCommitsOnlyToThePreviewStore() async throws {
            let source = makePreview()
            _ = try source.model.confirmInitialRecordingChoice(isEnabled: false)
            let sourceScope = try await source.model.resolveScope()
            try await sourceScope.services.setPrimaryRegions([
                .init(region: .newYork, appearance: nil, order: 0),
            ])
            let archive = try await sourceScope.services.backup.exportBackup()
            defer {
                do { try FileManager.default.removeItem(at: archive.deletingLastPathComponent()) }
                catch { Issue.record(error) }
            }
            let archiveData = try Data(contentsOf: archive)
            let preview = makePreview()
            let drive = Task { await preview.run() }
            let flow = try await makeFlow(preview, gate: gate(in: preview))
            flow.handleRestoreSelection(.success(archive))
            flow.chooseRestoreStrategy(.replace)
            flow.recordingEnabled = false
            flow.continueAfterThemeSelection(using: preview.model)
            flow.continueSetup(from: .recording, using: preview.model)
            await drive.value
            let restored = try #require(preview.model.activeScope)
            #expect(preview.model.hasOnboarded)
            #expect(try await restored.services.primaryRegions().map(\.region) == [.newYork])
            #expect(try Data(contentsOf: archive) == archiveData)
            #expect(preview.model.session == nil)
            await preview.close().value
            await source.close().value
        }

        @Test func privacyDisclosureUsesTheInjectedProcessConfiguration() {
            let diagnostics = DiagnosticReportingConfiguration.defaults(isDebugBuild: false)
            let preview = DeveloperOnboardingModel(
                device: CurrentRecordingDevice(
                    id: RecordingDeviceID(rawValue: UUID()),
                    systemName: "iPad",
                    kind: .tablet,
                    hardwareModelIdentifier: "iPad99,7",
                ),
                diagnostics: diagnostics,
                now: { PreviewSupport.referenceNow },
            )
            #expect(preview.model.diagnosticReporting.effectiveConfiguration == diagnostics)
            #expect(!preview.model.installationRecordingContext.recommendedRecordingEnabled)
        }

        private func makePreview() -> DeveloperOnboardingModel {
            DeveloperOnboardingModel(
                device: .preview,
                diagnostics: .defaults(isDebugBuild: true),
                now: { PreviewSupport.referenceNow },
            )
        }

        private func makeFlow(
            _ preview: DeveloperOnboardingModel,
            gate: LifecycleGateHandle,
        ) -> OnboardingFlowModel {
            OnboardingFlowModel(
                gate: gate,
                installationContext: preview.model.installationRecordingContext,
                startsAtRecordingChoice: false,
                initialTheme: .standard,
            )
        }

        private func gate(in preview: DeveloperOnboardingModel) async throws
            -> LifecycleGateHandle
        {
            let deadline = ContinuousClock.now.advanced(by: .seconds(5))
            while ContinuousClock.now < deadline {
                if case let .awaitingGate(handle) = preview.runner.phase {
                    return handle
                }
                try await Task.sleep(for: .milliseconds(1))
            }
            throw GateTimeout()
        }

        private struct GateTimeout: Error {}
    }
#endif
