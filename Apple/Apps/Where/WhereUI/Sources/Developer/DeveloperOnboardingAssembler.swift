#if DEBUG
    import Foundation
    import PeriscopeCore
    import WhereCore

    /// Builds a fresh, empty sandbox on every onboarding attempt, using demo's side-effect-free
    /// services.
    @MainActor
    final class DeveloperOnboardingAssembler: WhereScopeAssembling {
        let preferences: WherePreferences
        let installationContextStore: any InstallationRecordingContextStoring
        let now: @Sendable () -> Date

        private lazy var store = Task { try await WhereScope.makeInMemoryStore() }

        init(
            preferences: WherePreferences,
            installationContextStore: any InstallationRecordingContextStoring,
            now: @escaping @Sendable () -> Date,
        ) {
            self.preferences = preferences
            self.installationContextStore = installationContextStore
            self.now = now
        }

        func discoverOnboardingRegions() async throws -> OnboardingRegionState {
            try await store.value.onboardingRegionState()
        }

        func discoverRecordingDevices() async throws -> [RecordingDevice] {
            []
        }

        func makeServices() async throws -> WhereServices {
            try await WhereScope.makeInMemoryServices(
                store: store.value,
                preferences: preferences,
                installationContext: installationContextStore.resolve(),
                now: now,
            )
        }

        func makeLogStore() async throws -> PeriscopeStore? {
            nil
        }
    }
#endif
