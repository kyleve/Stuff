#if DEBUG
    import LifecycleKitUI
    import SnapshotKit
    import SwiftUI
    import WhereCore

    /// The production onboarding flow in a disposable, independently styled environment.
    struct DeveloperOnboardingView: View {
        @State private var preview: DeveloperOnboardingModel
        @Environment(\.dismiss) private var dismiss
        /// Scene activity is a runtime input for the completion hold, not an appearance trait.
        @Environment(\.scenePhase) private var scenePhase

        init(deviceKind: RecordingDeviceKind, diagnostics: DiagnosticReportingConfiguration) {
            _preview = State(initialValue: DeveloperOnboardingModel(
                deviceKind: deviceKind,
                diagnostics: diagnostics,
                now: { Date() },
            ))
        }

        init(preview: DeveloperOnboardingModel) {
            _preview = State(initialValue: preview)
        }

        var body: some View {
            LifecycleContainer(
                preview.runner,
                splash: { _ in ProgressView() },
                failure: { WhereLifecycleFailureView(failure: $0) },
                gates: {
                    GateView(for: OnboardingGate.self) { handle, _ in
                        OnboardingView(
                            gate: handle,
                            installationContext: preview.model.installationRecordingContext,
                        )
                        .environment(\.previewsOnboardingRegionPrint, true)
                    }
                },
            ) { _ in
                Color.clear
            }
            .safeAreaInset(edge: .top) {
                if !preview.model.onboardingWelcome.isPresented {
                    DeveloperOnboardingHeader(close: close)
                }
            }
            .modifier(OnboardingWelcomePresentation(
                model: preview.model.onboardingWelcome,
                destination: .init(phase: preview.runner.phase),
                isPresentationVisible: scenePhase == .active,
                onReveal: dismissAfterWelcome,
            ))
            .whereEnvironment(.isolated(model: preview.model, session: nil))
            .accessibilityAddTraits(.isModal)
            .presentationBackground(.clear)
            .task {
                await preview.run()
            }
            .onDisappear {
                preview.close()
            }
        }

        private func close() {
            preview.close()
            dismiss()
        }

        private func dismissAfterWelcome() {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { dismiss() }
        }
    }

    private struct DeveloperOnboardingHeader: View {
        let close: () -> Void

        var body: some View {
            HStack {
                Text(String(localized: .developerOnboardingTitle))
                    .font(.headline)
                Spacer()
                DeveloperPreviewCloseButton(action: close)
            }
            .padding()
            .background(.background)
        }
    }

    extension DeveloperOnboardingView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            [
                welcomeSnapshot(name: "Welcome", locale: Locale(identifier: "en_US")),
                welcomeSnapshot(name: "Canada", locale: Locale(identifier: "en_CA")),
            ]
        }

        private static func welcomeSnapshot(name: String, locale: Locale) -> SnapshotCase {
            onboardingSnapshot(name: name, configurations: .phoneLightDark, prepareForCapture: {
                let cache = PreviewSupport.snapshotArtworkCache
                for region in OnboardingRegionPrintPrototype.regions(for: locale) {
                    _ = await cache.path(for: region, resolution: .small)
                }
            }) {
                DeveloperOnboardingView(preview: DeveloperOnboardingModel(
                    deviceKind: .phone,
                    diagnostics: .defaults(isDebugBuild: true),
                    now: { PreviewSupport.referenceNow },
                ))
                .environment(\.locale, locale)
            }
        }
    }

    #Preview {
        DeveloperOnboardingView.snapshotPreviews
    }
#endif
