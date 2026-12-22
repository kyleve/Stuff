import BroadwayCore
import Foundation
import LifecycleKit
import Observation
import PeriscopeCore
@_spi(Testing) import WhereCore

/// View-scoped onboarding state and orchestration over WhereCore's backup and recording services.
@MainActor
@Observable
final class OnboardingFlowModel {
    enum Phase: Equatable {
        case intro
        case theme
        case checkingRegions
        case regionNotice(RegionNotice)
        case pickRegions
        case customize
        case recording
        case locationAccess(LocationStep)
    }

    struct RegionNotice: Equatable {
        enum Reason {
            case readFailed(any Error)
            case saveFailed(any Error)
            case historyChanged
        }

        let reason: Reason
        private let id = PresentationID<RegionNotice>()

        init(reason: Reason) {
            self.reason = reason
        }

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.id == rhs.id
        }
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
    private(set) var selection = PrimaryRegionDraft()
    private let startsAtRecordingChoice: Bool
    private var regionDecision: OnboardingRegionDecision?
    // A first recorder can reach the region picker after its permission review.
    // A saved sidecar alone doesn't tell us whether this flow already asked.
    private var confirmedRecording = false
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
        self.startsAtRecordingChoice = startsAtRecordingChoice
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

    func continueAfterThemeSelection(using model: WhereModel) {
        guard phase == .theme else { return }
        if restoreSelection.readyImport != nil {
            phase = .recording
            return
        }
        model.performOnboarding { [self] in
            await checkRegions(using: model)
        }
    }

    private func checkRegions(using model: WhereModel) async {
        phase = .checkingRegions
        do {
            let decision = try await model.onboardingRegions(rechecking: regionDecision)
            guard !Task.isCancelled else { return }
            guard let decision else {
                // An empty account can require a recorder before Where can open the store.
                // The same check runs again after this phone confirms its choice.
                if confirmedRecording {
                    throw DataCompatibilityFailure.recordingDeviceRequired
                }
                phase = .recording
                return
            }
            regionDecision = decision
            if !decision.hasSavedRows {
                phase = .pickRegions
            } else if confirmedRecording {
                await finish(using: model)
            } else {
                phase = .recording
            }
        } catch {
            guard !Task.isCancelled else { return }
            Self.logger.regionReadFailed(error: .restricted(.errorDetails, error))
            phase = .regionNotice(.init(reason: .readFailed(error)))
        }
    }

    func continueAfterRegions(from displayedPhase: Phase, using model: WhereModel) {
        guard phase == displayedPhase, !model.isCompletingOnboarding else { return }
        if phase == .pickRegions, selection.hasSelection {
            phase = .customize
        } else if confirmedRecording {
            model.performOnboarding { [self] in await finish(using: model) }
        } else {
            phase = .recording
        }
    }

    func continueAfterNotice(_ notice: RegionNotice, using model: WhereModel) {
        guard phase == .regionNotice(notice) else { return }
        model.performOnboarding { [self] in
            switch notice.reason {
                case .readFailed, .historyChanged:
                    await checkRegions(using: model)
                case .saveFailed:
                    await finish(using: model)
            }
        }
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
                case .intro, .theme, .checkingRegions, .regionNotice, .pickRegions, .customize:
                    return
            }
            await confirmRecording(using: model)
        }
    }

    private func confirmRecording(using model: WhereModel) async {
        guard restoreSelection.selectedURL == nil || restoreSelection.readyImport != nil else {
            assertionFailure("An onboarding restore must have an explicit import strategy.")
            discardPendingRestore()
            return
        }
        confirmationError = nil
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
            confirmedRecording = true
        } catch {
            Self.logger.installationContextWriteFailed(
                error: .restricted(.errorDetails, error),
            )
            confirmationError = error.localizedDescription
            intro.activity = .browsing
            phase = .recording
            return
        }

        if needsRegionCheck, regionDecision == nil {
            await checkRegions(using: model)
        } else {
            await finish(using: model)
        }
    }

    private var needsRegionCheck: Bool {
        !startsAtRecordingChoice && restoreSelection.readyImport == nil
    }

    private func finish(using model: WhereModel) async {
        isFinishing = true
        let readyImport = restoreSelection.readyImport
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
        } else if needsRegionCheck {
            guard await finishRegions(using: model) else {
                isFinishing = false
                return
            }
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

        guard !Task.isCancelled else { return }
        if !model.hasOnboarded {
            model.completeOnboarding()
        }
        model.onboardingWelcome.present()
        gate.complete()
    }

    private func finishRegions(using model: WhereModel) async -> Bool {
        guard let regionDecision else {
            preconditionFailure("Ordinary setup requires a region check before Finish.")
        }
        do {
            // Even a skip belongs to the account and history that supplied the decision.
            let current = try await model.finishOnboardingRegions(
                regionDecision,
                choices: selection.desiredPrimaryRegions,
            )
            guard !Task.isCancelled else { return false }
            if !current {
                // Keep the old identity solely to decide whether the new read needs
                // a fresh import. None of its proposed choices may cross that boundary.
                selection = PrimaryRegionDraft()
                phase = .regionNotice(.init(reason: .historyChanged))
            }
            return current
        } catch let error as RecordingPersistenceError
            where error == .currentDeviceRemoved(installationContext.currentDevice.id)
        {
            guard !Task.isCancelled else { return false }
            Self.logger.recordingConfigurationFailed(error: .restricted(.errorDetails, error))
            gate.fail(error)
            return false
        } catch {
            guard !Task.isCancelled else { return false }
            if selection.hasSelection {
                Self.logger.regionCommitFailed(error: .restricted(.errorDetails, error))
                phase = .regionNotice(.init(reason: .saveFailed(error)))
            } else {
                Self.logger.regionReadFailed(error: .restricted(.errorDetails, error))
                phase = .regionNotice(.init(reason: .readFailed(error)))
            }
            return false
        }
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
            confirmedRecording = false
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
