#if DEBUG
    import Foundation
    import LifecycleKit
    import Observation
    import PeriscopeCore
    import WhereCore

    /// Owns an independent first-run gate. It never starts a session or installs app integrations.
    @MainActor
    final class DeveloperOnboardingModel {
        let model: WhereModel
        let runner: LifecycleRunner<Void>
        private var cleanup: Task<Void, Never>?

        init(
            device: CurrentRecordingDevice,
            diagnostics: DiagnosticReportingConfiguration,
            now: @escaping @Sendable () -> Date,
        ) {
            let context = InstallationRecordingContext(
                currentDevice: CurrentRecordingDevice(
                    id: RecordingDeviceID(rawValue: UUID()),
                    systemName: device.systemName,
                    kind: device.kind,
                    hardwareModelIdentifier: device.hardwareModelIdentifier,
                ),
                registeredAt: now(),
                recordingChoice: .unconfirmed,
                isRejoining: false,
            )
            let preferences = WherePreferences(store: InMemoryKeyValueStore())
            let model = WhereModel.forTesting(
                preferences: preferences,
                installationContextStore: InMemoryInstallationRecordingContextStore(
                    context: context,
                ),
                makeBootstrap: {
                    DeveloperOnboardingAssembler(
                        preferences: preferences,
                        installationContextStore: $0,
                        now: now,
                    )
                },
                logSystem: Periscope(configuration: Periscope.Configuration(), sinks: []),
                compatibility: .init(coordinator: .local(version: .current)),
                installationLocation: .init(makeSource: {
                    // Show the permission step without a system prompt. The disposable
                    // scope supplies its own already-authorized source after setup.
                    ScriptedLocationSource(authorizationStatus: .notDetermined)
                }),
                effectiveDiagnosticReportingConfiguration: diagnostics,
                now: now,
            )
            self.model = model
            runner = LifecycleRunner(
                reason: .userForeground,
                plan: LaunchPlan(OnboardingGate(model: model)),
            )
        }

        @discardableResult
        func close() -> Task<Void, Never> {
            if let cleanup {
                return cleanup
            }
            let onboarding = model.cancelPendingOnboarding()
            runner.phase.gateHandle?.fail(CancellationError())
            let cleanup = Task {
                await onboarding?.value
                await model.endSession()
            }
            self.cleanup = cleanup
            return cleanup
        }

        func run() async {
            await model.compatibility.refresh(model: model)
            guard cleanup == nil else { return }
            // The runner owns its drive task. Watch a late-arriving gate too, so
            // dismissing during initial launch cannot leave that task parked forever.
            let gateObserver = Task {
                for await handle in Observations({ self.runner.phase.gateHandle }) {
                    if cleanup != nil, let handle {
                        handle.fail(CancellationError())
                    }
                }
            }
            await runner.run()
            gateObserver.cancel()
            await gateObserver.value
        }
    }
#endif
