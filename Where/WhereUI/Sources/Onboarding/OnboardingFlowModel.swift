import Foundation
import LifecycleKit
import Observation
import PeriscopeCore
@_spi(Testing) import WhereCore

/// View-scoped onboarding state and orchestration over WhereCore's backup and recording services.
@MainActor
@Observable
final class OnboardingFlowModel {
    enum Phase: Hashable {
        case intro
        case theme
        case pickRegions
        case customize
        case recording
        case locationAccess(LocationStep)
    }

    enum LocationStep: Hashable {
        case request
        case review
    }

    enum DeviceDiscovery: Equatable {
        case idle
        case loading
        case ready(RecordingOnboardingRecommendation)
        case failed(String)
    }

    private(set) var installationContext: InstallationRecordingContext
    let gate: LifecycleGateHandle
    var phase: Phase
    var page = 0
    var theme: WhereTheme
    let selection = PrimaryRegionDraft()
    var deviceName: String
    var recordingEnabled: Bool
    var deviceDiscovery = DeviceDiscovery.idle
    var isFinishing = false
    private(set) var confirmationError: String?
    var restoreSelection = OnboardingRestoreSelection()
    var intro = OnboardingIntroState()
    var showImporter = false
    var showRestoreStrategyDialog = false

    private static let demoBuildDisplayTime = Duration.seconds(2)
    private static let logger = WhereLog.session(OnboardingViewLog.self)

    init(
        gate: LifecycleGateHandle,
        installationContext: InstallationRecordingContext,
        startsAtRecordingChoice: Bool,
        initialTheme: WhereTheme,
    ) {
        self.gate = gate
        self.installationContext = installationContext
        deviceName = installationContext.initialDisplayName
        phase = startsAtRecordingChoice ? .recording : .intro
        theme = initialTheme
        recordingEnabled = installationContext.automaticRecordingEnabled
            ?? installationContext.recommendedRecordingEnabled
    }

    var failureTitle: String {
        intro.failure?.flow.title ?? ""
    }

    func advanceIntro(pageCount: Int) {
        if page < pageCount - 1 {
            page += 1
        } else {
            discardPendingRestore()
            phase = .theme
        }
    }

    func selectTheme(_ newTheme: WhereTheme, using model: WhereModel) {
        guard newTheme != theme else { return }
        theme = newTheme
        model.previewTheme(newTheme)
    }

    func continueAfterThemeSelection() {
        phase = restoreSelection.readyImport == nil ? .pickRegions : .recording
    }

    func discoverRecordingDevices(using model: WhereModel) async {
        guard deviceDiscovery == .idle else { return }
        deviceDiscovery = .loading
        do {
            let recommendation = try await model.discoverRecordingRecommendation(
                for: installationContext,
            )
            deviceDiscovery = .ready(recommendation)
            if installationContext.automaticRecordingEnabled == nil {
                recordingEnabled = recommendation.isEnabled
            }
        } catch {
            deviceDiscovery = .failed(error.localizedDescription)
        }
    }

    func continueSetup(from displayedPhase: Phase, using model: WhereModel) {
        // A second tap on an outgoing button must not accept the next screen’s action.
        guard displayedPhase == phase, !isFinishing else { return }
        model.performOnboarding { [self] in
            switch phase {
                case .recording:
                    if recordingEnabled {
                        let status = await model.installationLocation.authorization()
                        guard !Task.isCancelled else { return }
                        switch status {
                            case .notDetermined, .whenInUse:
                                phase = .locationAccess(.request)
                                return
                            case .denied, .restricted:
                                phase = .locationAccess(.review)
                                return
                            case .always:
                                break
                        }
                    }
                case .locationAccess(.request):
                    do { try await model.installationLocation.requestPermission() }
                    catch { Self.logger.locationPermissionDenied() }
                    guard !Task.isCancelled else { return }
                    // The Always request can return while its dialog is still on screen.
                    // Wait for another tap before committing the choice or showing import progress.
                    phase = .locationAccess(.review)
                    return
                case .locationAccess(.review):
                    break
                case .intro, .theme, .pickRegions, .customize:
                    return
            }
            await finish(using: model)
        }
    }

    private func finish(using model: WhereModel) async {
        let readyImport = restoreSelection.readyImport
        guard restoreSelection.selectedURL == nil || readyImport != nil else {
            assertionFailure("An onboarding restore must have an explicit import strategy.")
            discardPendingRestore()
            return
        }
        confirmationError = nil
        isFinishing = true
        do {
            let context = try model.confirmInitialRecordingChoice(
                isEnabled: recordingEnabled,
                name: deviceName.split(whereSeparator: \.isNewline).joined(separator: " "),
            )
            installationContext = context
            deviceName = context.initialDisplayName
            guard context.automaticRecordingEnabled != nil else {
                preconditionFailure("A confirmed installation context must carry its choice.")
            }
        } catch {
            Self.logger.installationContextWriteFailed(
                error: .restricted(.errorDetails, error),
            )
            confirmationError = error.localizedDescription
            intro.activity = .browsing
            phase = .recording
            isFinishing = false
            return
        }

        if readyImport != nil {
            intro.activity = .restoringBackup(.preparing)
            phase = .intro
        }
        let scope: WhereScope
        do {
            scope = try await model.resolveScope()
        } catch is DataCompatibilityFailure {
            isFinishing = false
            return
        } catch is CancellationError {
            isFinishing = false
            return
        } catch {
            Self.logger.scopeCreationFailed(
                error: .restricted(.errorDetails, error),
            )
            gate.fail(error)
            return
        }

        if let readyImport {
            guard await importBackup(readyImport, into: scope, using: model) else { return }
        }
        guard !Task.isCancelled else { return }

        do {
            let authorization = await scope.services.ingestor.authorizationStatus()
            try await scope.services.recording.registerForOnboarding(
                desiredEnabled: recordingEnabled,
                authorization: authorization,
            )
        } catch {
            guard !Task.isCancelled else { return }
            Self.logger.recordingConfigurationFailed(
                error: .restricted(.errorDetails, error),
            )
            if let summary = restoreSelection.committedSummary {
                gate.fail(OnboardingCommittedImportSetupError(
                    summary: summary,
                    underlying: error,
                ))
            } else {
                gate.fail(error)
            }
            return
        }

        if selection.hasSelection {
            do {
                try await selection.commit(using: scope)
            } catch {
                Self.logger.regionCommitFailed(
                    error: .restricted(.errorDetails, error),
                )
            }
        }
        guard !Task.isCancelled else { return }
        if !model.hasOnboarded {
            model.completeOnboarding()
        }
        model.onboardingWelcome.present()
        gate.complete()
    }

    func enterDemoMode(using model: WhereModel) {
        guard !intro.isBuildingDemo else { return }
        intro.activity = .buildingDemo
        model.performOnboarding { [self] in
            do {
                async let scope = model.makeDemoScope()
                async let settle: Void = Task.sleep(for: Self.demoBuildDisplayTime)
                _ = try await settle
                guard try await model.activateDemo(scope), !Task.isCancelled else {
                    intro.activity = .browsing
                    return
                }
                model.onboardingWelcome.present()
                gate.complete()
            } catch is CancellationError {
                intro.activity = .browsing
            } catch {
                intro.activity = .failed(.init(flow: .demo, error: error))
                Self.logger.demoBuildFailed(
                    error: .restricted(.errorDetails, error),
                )
            }
        }
    }

    func handleRestoreSelection(_ result: Result<URL, Error>) {
        switch result {
            case let .success(url):
                restoreSelection.select(
                    url: url,
                    hasScopedAccess: url.startAccessingSecurityScopedResource(),
                )
                showRestoreStrategyDialog = true
            case let .failure(error):
                discardPendingRestore()
                intro.activity = .failed(.init(flow: .restoreBackup, error: error))
        }
    }

    func chooseRestoreStrategy(_ strategy: BackupCoordinator.ImportStrategy) {
        guard restoreSelection.selectedURL != nil else {
            assertionFailure("A restore strategy was chosen without a selected backup.")
            return
        }
        restoreSelection.choose(strategy)
        phase = .theme
    }

    func discardPendingRestore() {
        showRestoreStrategyDialog = false
        restoreSelection.discardUncommittedSelection()
    }

    private func importBackup(
        _ readyImport: OnboardingRestoreSelection.ReadyImport,
        into scope: WhereScope,
        using model: WhereModel,
    ) async -> Bool {
        do {
            let (progress, continuation) = AsyncStream<Double>
                .makeStream(bufferingPolicy: .bufferingNewest(1))
            async let imported = {
                defer { continuation.finish() }
                return try await scope.services.backup.importBackup(
                    from: readyImport.url,
                    strategy: readyImport.strategy,
                ) { continuation.yield($0) }
            }()
            for await fraction in progress {
                guard !Task.isCancelled else { break }
                intro.activity = .restoringBackup(fraction < 1 ? .records(fraction) : .finishing)
            }
            let summary = try await imported
            restoreSelection.markCommitted(summary)
            model.completeOnboarding()
            do {
                try await scope.services.backup.acknowledgeOnboardingImport()
            } catch {
                gate.fail(OnboardingCommittedImportSetupError(
                    summary: summary,
                    underlying: error,
                ))
                return false
            }
            return true
        } catch let error as BackupCoordinator.CommittedImportCleanupError {
            restoreSelection.markCommitted(error.summary)
            model.completeOnboarding()
            do {
                try await scope.services.backup.acknowledgeOnboardingImport()
            } catch let acknowledgementError {
                gate.fail(OnboardingCommittedImportSetupError(
                    summary: error.summary,
                    underlying: acknowledgementError,
                ))
                return false
            }
            Self.logger.backupRestoreCleanupFailed(
                error: .restricted(.errorDetails, error.underlying),
            )
            gate.fail(error)
            return false
        } catch let error as BackupCoordinator.CommittedImportSupersededError {
            restoreSelection.markCommitted(error.summary)
            model.completeOnboarding()
            do {
                try await scope.services.backup.acknowledgeOnboardingImport()
            } catch let acknowledgementError {
                gate.fail(OnboardingCommittedImportSetupError(
                    summary: error.summary,
                    underlying: acknowledgementError,
                ))
                return false
            }
            gate.fail(error)
            return false
        } catch let error as BackupCoordinator.ImportRecoveryResolutionError {
            gate.fail(error)
            return false
        } catch {
            guard !Task.isCancelled else { return false }
            restoreSelection.discardUncommittedSelection()
            await model.endSession()
            intro.activity = .failed(.init(flow: .restoreBackup, error: error))
            phase = .intro
            isFinishing = false
            Self.logger.backupRestoreFailed(
                error: .restricted(.errorDetails, error),
            )
            return false
        }
    }
}
