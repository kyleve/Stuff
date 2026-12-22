// Opening Where with CloudSyncKit · API proposal for review on #754
//
// Read alongside WhereModel.swift. These are proposed call sites in WhereCore
// and WhereUI, outside the build. The library types only exist in this proposal.

import CloudSyncKit
import Foundation

// MARK: - WhereCore declares the schema once

enum WhereDatabase {
    /// Register each stored type once. Required owned children and append-only
    /// observations count. An ID, DateWindow or PlanningSnapshot is just a value.
    /// Assume LocationSample and SampleAttributionRevision also declare @SyncedModel
    /// and explicit field compatibility. Their definitions are omitted here.
    /// The bundle supplies stable IDs, schema revision and minimum data version.
    static let schema = SyncSchema(
        bundle: .whereModel,
        models: [
            Account.self,
            PlannedStays.self,
            PlannedStay.self,
            SyncedSettings.self,
            Devices.self,
            Device.self,
            Device.Settings.self,
            GPSRecording.self,
            LocationSample.self,
            SampleAttributionRevision.self,
            Regions.self,
            RegionSettings.self,
            RegionSettings.Appearance.self,
        ],
        actions: [MoveSharedDay.self],
        // The first model has no predecessors. The hypothetical v7 model in 02
        // would register [ConvertSameDayStays.self] alongside its new DayVisit type.
        migrations: [],
    )

    /// The first device to create a history supplies a complete tree. This closure
    /// only runs during a private proposal. A missing download cannot trigger it.
    static let createAccount: NewHistoryPolicy = .create { initial in
        let account = Account(
            id: .primary,
            plannedStays: PlannedStays(stays: .empty),
            syncedSettings: SyncedSettings(forecastHome: nil),
            devices: Devices(registered: .empty),
            gpsRecording: GPSRecording(samples: .empty, corrections: .empty),
            regions: Regions(settings: .empty, primary: .empty),
        )
        try initial.insert(account)
    }
}

// MARK: - WhereUI opens one store through its existing launch gate

/// Excerpt from WhereBootstrap. Constructing the handle checks registration.
/// Opening starts the work. Monitoring access never starts a second open.
@MainActor
final class WhereBootstrap {
    private let store: SyncStore

    /// Pass WhereDatabase.createAccount for ordinary setup, or .joinOnly for
    /// phones waiting for an approved import. The host supplies the connection.
    init(
        directory: URL,
        connection: any SyncConnection,
        upgradePolicy: UpgradePolicy,
        ifMissing: NewHistoryPolicy,
        onDiscard: (@Sendable (DiscardSummary) -> Void)? = nil,
    ) throws {
        store = try SyncStore(
            configuration: .init(directory: directory, synchronization: .cloud(connection)),
            schema: WhereDatabase.schema,
            upgradePolicy: upgradePolicy,
            onDiscard: onDiscard,
            ifMissing: ifMissing,
        )
    }

    /// Run in the launch gate's lifetime task. Keep listening after the first open.
    /// On withdrawal, close the UI and stop recording. Old contexts stay invalid.
    func monitorAccess(_ update: (StoreAccess) -> Void) async {
        for await access in store.access {
            update(access)
        }
    }

    /// Call at launch and again on Retry. Concurrent callers share preparation.
    /// open() awaits verification, required catch-up, migration and local installation.
    /// A blocked open throws a typed reason so the gate can offer Retry, an upgrade
    /// choice or update instructions. No root is available on those paths.
    func prepareStore() async throws(StoreOpenError) -> RootContext {
        try await store.open()
    }

    /// The gate can read setup data before recording consent. Retain this same
    /// root for service assembly after the traveler finishes setup.
    func selectedRegions(in root: RootContext) async throws -> [RegionSettings] {
        try await root.read { snapshot in
            let account = try snapshot.fetch(Account.self, id: .primary)
            return try snapshot.fetch(account.regions.primary)
        }
    }

    /// WhereServices injects this root into PlannedStayCoordinator and its peers.
    /// Other app dependencies and the gate's check for a superseded launch are omitted.
    func makeServices(afterSetup root: RootContext) async throws -> WhereServices {
        try await WhereServices.make(root: root)
    }

    /// Pass .waitForAnotherDevice or .upgradeNow with the exact request shown.
    /// Either way, the gate must obtain an admitted root before reading history.
    func respond(to request: UpgradeRequest, with choice: UpgradeChoice) async throws {
        try await store.respond(to: request, with: choice)
    }
}
