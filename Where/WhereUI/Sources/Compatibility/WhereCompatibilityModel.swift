import Foundation
import LifecycleKit
import Observation
import WhereCore

/// Keeps compatibility alive outside disposable data scopes. Recovery uses the existing launch
/// gate; shutdown uses its serialized teardown, never a second store-owning runtime.
@MainActor
@Observable
public final class WhereCompatibilityModel {
    private struct ForegroundPoll {
        let interval: Duration
        let task: Task<Void, Never>
    }

    /// A promotion can repeat the launch gate as soon as a headless check finishes.
    /// Keep that handoff cheap but recheck after a pause in onboarding.
    private static let launchReuseWindow: Duration = .seconds(5)

    public let coordinator: DataCompatibilityCoordinator
    @ObservationIgnored public var onBlocked: @MainActor (DataCompatibilityFailure) async
        -> Void = { _ in }
    @ObservationIgnored private var foregroundPoll: ForegroundPoll?
    @ObservationIgnored private var remoteTask: Task<Void, Never>?
    @ObservationIgnored private var retirement: Task<Void, Never>?
    @ObservationIgnored public var onAccessChanged: @MainActor () -> Void = {}
    @ObservationIgnored private var lastPublishedAccess: Bool?
    @ObservationIgnored private var wasAllowed = false
    @ObservationIgnored private var waitForNextPoll: @Sendable (Duration) async throws -> Void = {
        try await Task.sleep(for: $0)
    }

    public init(coordinator: DataCompatibilityCoordinator) {
        self.coordinator = coordinator
    }

    isolated deinit {
        foregroundPoll?.task.cancel()
        remoteTask?.cancel()
        retirement?.cancel()
    }

    func bind(model: WhereModel, launcher: LifecycleRunner<WhereSession>) {
        wasAllowed = coordinator.state.allowsStore
        coordinator.onStateChange = { [weak self, weak model, weak launcher] in
            guard let self, let model, let launcher else { return }
            // A push can change the decision halfway through a long sleep. Start the
            // shorter recovery wait now, even when offline access still allows the store.
            if foregroundPoll != nil {
                schedulePolling(model: model)
            }
            let previouslyAllowed = wasAllowed
            wasAllowed = coordinator.state.allowsStore
            if previouslyAllowed, !wasAllowed {
                // A pending save checks cancellation before commit. Revoke it now,
                // since stopping GPS can suspend before teardown drains onboarding.
                _ = model.cancelPendingOnboarding()
            }
            if lastPublishedAccess != wasAllowed {
                lastPublishedAccess = wasAllowed
                onAccessChanged()
            }
            if case let .blocked(failure) = coordinator.state {
                Task { [weak self] in
                    guard let self, !coordinator.state.allowsStore else { return }
                    await onBlocked(failure)
                    if !previouslyAllowed, !coordinator.state.allowsStore {
                        await model.stopRecordingForCompatibility()
                    }
                }
                if previouslyAllowed {
                    stopScopeObservation()
                    // Teardown also awaits the replacement launch. A second lockout must
                    // retire that scope even while the first task is still draining it.
                    retirement?.cancel()
                    retirement = Task { [weak self, weak model, weak launcher] in
                        guard !Task.isCancelled, let model, let launcher else { return }
                        await model.stopRecordingForCompatibility()
                        guard !Task.isCancelled else { return }
                        await launcher.teardown(
                            WhereLaunch.compatibilityTeardown(for: model),
                            input: (),
                        )
                        guard !Task.isCancelled else { return }
                        self?.retirement = nil
                    }
                }
            }
            if !isBlocking(model),
               launcher.phase.isAwaitingGate(LaunchStepID.compatibility)
            {
                launcher.phase.gateHandle?.complete()
            }
        }
    }

    public func isBlocking(_ model: WhereModel) -> Bool {
        // A new installation can choose recording without opening history. Discovery and Finish
        // still require admission; an established viewer has no role-change escape hatch.
        if model.permitsRecordingChoice,
           case .blocked(.recordingDeviceRequired) = coordinator.state
        {
            return false
        }
        return !coordinator.state.allowsStore
            || model.activeScope?.compatibilityEvents.isAdmitted == false
    }

    public func refresh(model: WhereModel, duringLaunch: Bool = false) async {
        let earliest = duringLaunch ? ContinuousClock.now - Self.launchReuseWindow : nil
        await coordinator.refresh(reusingVerificationSince: earliest) { [weak model] in
            guard let model else { throw CancellationError() }
            return await model.compatibilityEligibility()
        }
    }

    public func setForeground(_ foreground: Bool, model: WhereModel) {
        guard foreground else {
            foregroundPoll?.task.cancel()
            foregroundPoll = nil
            return
        }
        schedulePolling(model: model)
    }

    private func schedulePolling(model: WhereModel) {
        let interval: Duration = switch coordinator.state {
            case .allowed: .seconds(10 * 60)
            case .blocked(.recordingDeviceRequired): .seconds(30)
            case .checking, .offline, .blocked: .seconds(60)
        }
        guard interval != foregroundPoll?.interval else { return }
        foregroundPoll?.task.cancel()
        // Activation already verifies access. The timer is a fallback for missed pushes.
        let task = Task { [weak self, weak model, waitForNextPoll] in
            while !Task.isCancelled {
                do { try await waitForNextPoll(interval) }
                catch is CancellationError { return }
                catch { assertionFailure("Unexpected clock failure: \(error)"); return }
                guard !Task.isCancelled, let self, let model else { return }
                await refresh(model: model)
            }
        }
        foregroundPoll = ForegroundPoll(interval: interval, task: task)
    }

    func observeRemoteChanges(events: any ScopeCompatibilityEvents, model: WhereModel) {
        stopScopeObservation()
        let changes = events.changes()
        remoteTask = Task { [weak self, weak model] in
            for await _ in changes {
                guard !Task.isCancelled else { break }
                if let self, let model {
                    await refresh(model: model)
                } else {
                    break
                }
            }
        }
    }

    func stopScopeObservation() {
        remoteTask?.cancel()
        remoteTask = nil
    }

    #if DEBUG
        @_spi(Testing) public func setPollWait(
            _ wait: @escaping @Sendable (Duration) async throws -> Void,
        ) {
            waitForNextPoll = wait
        }
    #endif
}
