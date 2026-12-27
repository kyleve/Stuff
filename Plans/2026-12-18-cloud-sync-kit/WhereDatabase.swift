// Opening Where with CloudSyncKit · API proposal for review on #754
//
// Read alongside WhereModel.swift. These are proposed call sites in WhereCore
// and WhereUI, outside the build. The library types only exist in this proposal.

import CloudSyncKit
import Foundation

// MARK: - WhereCore declares the schema once

enum WhereDatabase {
    /// Try deriving the model list from Account's @Owned edges. Account remains an
    /// ordinary model. This registers types and never creates or fetches an instance.
    /// Compare with the explicit list in 02. No app-wide type discovery is needed.
    static let schema = SyncSchema(
        bundle: .whereModel,
        models: .ownedTree(from: Account.self),
        actions: [MoveSharedDay.self],
        // The first model has no predecessors. The hypothetical v7 in 02 adds
        // an owned DayVisit and registers ConvertSameDayStays.self here.
        migrations: [],
    )

    // The bundle fixes stable IDs, schema revision and minimum data version.
    // LocationSample and SampleAttributionRevision also declare @SyncedModel.
    // Their declarations and the rest of the production model are omitted.

    /// The first device to create a history supplies a complete tree. This closure
    /// only runs during a private proposal. A missing download cannot trigger it.
    static let createAccount: NewHistoryPolicy = .create { initial in
        // The proposed creation input supplies child values once. Fetching the
        // resulting Account gives typed references to those children.
        let account = Account.New(
            id: .primary,
            plannedStays: PlannedStays(stays: .empty),
            syncedSettings: SyncedSettings(forecastHome: nil),
            devices: Devices(registered: .empty),
            gpsRecording: GPSRecording(samples: .empty, corrections: .empty),
            regions: Regions(settings: .empty, primary: .empty),
        )
        try initial.insert(account)
    }

    /// Onboarding needs proof of a saved selection, even when this client
    /// cannot display one of the region IDs. A failed or partial read must throw.
    /// WhereCore adapts the opening and generation to Where's existing typed IDs.
    static func onboardingRegions(in root: RootContext) async throws -> OnboardingRegionState {
        let result = try await root.read { snapshot in
            let account = try snapshot.fetch(Account.self, id: .primary)
            let regions = try snapshot.fetch(account.regions)
            return try OnboardingRegionState(
                storeID: snapshot.whereOpeningID,
                generationID: snapshot.whereGenerationID,
                hasSavedRegions: snapshot.hasMembers(regions.primary),
            )
        }
        return try result.requireCurrent()
    }
}

// MARK: - WhereUI opens a real store on demand

/// WhereBootstrap would create this session lazily for real discovery, recovery
/// or scope resolution. Keep its own initializer side-effect free so demo and
/// parked launches never create a history. The process gate owns compatibility.
/// Its new preparation step checks the account and epoch. It cannot grant access
/// or advance the version. The current recorder-only check would block Upgrade Now.
/// Use .joinOnly on devices waiting for a verified import.
@MainActor
final class WhereHistorySession {
    private let store: SyncStore
    private let compatibility: DataCompatibilityCoordinator
    private let preparation: DataCompatibilityPreparation

    init(
        compatibility: DataCompatibilityCoordinator,
        configuration: (DataCompatibilityDomain) throws -> SyncStore.Configuration,
        upgradePolicy: UpgradePolicy,
        ifMissing: NewHistoryPolicy,
        onDiscard: (@Sendable (DiscardSummary) -> Void)?,
    ) throws {
        // The host chooses the directory and connection for this exact domain.
        // For a cloud account, use .init(directory: url, synchronization: .cloud(connection)).
        let preparation = try compatibility.requirePreparation()
        self.compatibility = compatibility
        self.preparation = preparation
        store = try SyncStore(
            configuration: configuration(preparation.domain),
            // A revocable capability for this particular session. The store checks
            // it at request dispatch and inside local installation and every write.
            authority: preparation.storeAuthority,
            schema: WhereDatabase.schema,
            upgradePolicy: upgradePolicy,
            onDiscard: onDiscard,
            ifMissing: ifMissing,
        )
    }

    /// Run in the gate's lifetime task. The gate compares the source with its
    /// current session before updating progress. A notification grants no access.
    func monitorAccess(_ update: (WhereHistorySession, StoreAccess) -> Void) async throws {
        for await access in store.access {
            try checkPreparation()
            update(self, access)
        }
    }

    private func checkPreparation() throws {
        try Task.checkCancellation()
        try compatibility.requirePreparation(preparation)
    }

    /// The gate retains this opening through discovery and service assembly.
    /// A replacement, including a return to the same account, needs a new one.
    struct Opening {
        fileprivate let admission: DataCompatibilityAdmission
        fileprivate let root: RootContext
    }

    /// Call when a real opening is needed and on Retry. Concurrent callers share the work.
    /// open() waits for verification, catch-up, migration and local installation.
    /// A typed StoreOpenError ends the attempt if the gate needs to ask a question.
    func prepareStore() async throws -> Opening {
        try checkPreparation()
        do {
            let root = try await store.open()
            try checkPreparation()
            try store.requireCurrent(root)
            let admission = try compatibility.admit(root, for: preparation)
            return Opening(admission: admission, root: root)
        } catch {
            // An old upgrade prompt can finish after a switch, just like a read.
            try checkPreparation()
            throw error
        }
    }

    private func check(_ opening: Opening) throws {
        try checkPreparation()
        try compatibility.requireAccess(opening.admission)
        try store.requireCurrent(opening.root)
    }

    /// WhereModel keeps the returned state with this opening's admission.
    /// WhereCore rechecks saved membership inside the first selection write.
    func discoverOnboardingRegions(_ opening: Opening) async throws -> OnboardingRegionState {
        try check(opening)
        let state = try await WhereDatabase.onboardingRegions(in: opening.root)
        try check(opening)
        return state
    }

    /// Finish and interrupted-import recovery need services before setup completes.
    /// Resolve the scope once over this opening. Session handoff and GPS wait for
    /// the gate. Assembly can outlast its grant, so retire a late result here.
    func makeServices(for opening: Opening) async throws -> WhereServices {
        try check(opening)
        let services = try await WhereServices.make(root: opening.root)
        do {
            try check(opening)
            return services
        } catch {
            await services.shutdown()
            throw error
        }
    }

    /// Respond to the exact request shown, then call prepareStore() again.
    /// Waiting cannot supply an opening until the upgraded copy is verified.
    func respond(to request: UpgradeRequest, with choice: UpgradeChoice) async throws {
        try checkPreparation()
        try await store.respond(to: request, with: choice)
        try checkPreparation()
    }
}
