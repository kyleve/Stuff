import CoreData
import Foundation
import SwiftData
import Testing
@_spi(Testing) @testable import WhereCore

@MainActor
struct CloudKitImportReadinessTests {
    private struct ImportError: Error {}

    /// Signed CloudKit delivery still needs a device. This checks that an identifier
    /// supplied by Core Data matches the one Where reads from the SwiftData container.
    @Test func matchesCoreDataMetadataOnlyForTheOpenedStore() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(
            path: "where-readiness-\(UUID().uuidString)",
            directoryHint: .isDirectory,
        )
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            do {
                try FileManager.default.removeItem(at: directory)
            } catch {
                Issue.record("Could not remove temporary store: \(error)")
            }
        }

        let readiness = CloudKitImportReadiness(testingTimeout: .zero)
        readiness.start()
        let schema = Schema(SwiftDataStore.inspectorModelTypes)
        let configuration = ModelConfiguration(
            schema: schema,
            url: directory.appending(path: "Where.store"),
            cloudKitDatabase: .none,
        )
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let store = SwiftDataStore(modelContainer: container)
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(
            ofType: NSSQLiteStoreType,
            at: configuration.url,
            options: nil,
        )
        let identifier = try #require(metadata[NSStoreUUIDKey] as? String)
        let other = try SwiftDataStore.inMemory()
        let foreignID = try storeIdentifier(other)
        #expect(identifier != foreignID)
        complete(readiness, store: foreignID)
        try readiness.bind(to: store)
        complete(readiness, store: foreignID)
        await #expect(throws: CloudKitImportReadiness.Timeout.self) {
            try await readiness.waitForImport()
        }
        complete(readiness, store: identifier)
        try await readiness.waitForImport()
    }

    @Test(arguments: [true, false])
    func oneImportCanServeBothReaders(beforeBinding: Bool) async throws {
        let readiness = CloudKitImportReadiness(testingTimeout: .zero)
        readiness.start()
        let store = try SwiftDataStore.inMemory()
        let identifier = try storeIdentifier(store)
        if !beforeBinding {
            try readiness.bind(to: store)
        }
        complete(readiness, store: identifier)
        // A later transient failure cannot undo the import that already committed.
        complete(readiness, store: identifier, succeeded: false)
        if beforeBinding {
            try readiness.bind(to: store)
        }
        try await readiness.waitForImport()
        try await readiness.waitForImport()
    }

    @Test func ignoresSetupExportsAndUnfinishedImports() async throws {
        let readiness = CloudKitImportReadiness(testingTimeout: .zero)
        readiness.start()
        let store = try SwiftDataStore.inMemory()
        try readiness.bind(to: store)
        let identifier = try storeIdentifier(store)
        for type in [NSPersistentCloudKitContainer.EventType.setup, .export, .import] {
            readiness.receive(
                type: type,
                storeIdentifier: identifier,
                startDate: Date(),
                endDate: type == .import ? nil : Date(),
                succeeded: true,
                error: nil,
            )
        }
        await #expect(throws: CloudKitImportReadiness.Timeout.self) {
            try await readiness.waitForImport()
        }
        complete(readiness, store: identifier)
        try await readiness.waitForImport()
    }

    @Test(arguments: [true, false])
    func importFailureReleasesOnlyTheCurrentAttempt(beforeBinding: Bool) async throws {
        let readiness = CloudKitImportReadiness()
        readiness.start()
        let store = try SwiftDataStore.inMemory()
        let identifier = try storeIdentifier(store)
        if beforeBinding {
            complete(readiness, store: identifier, succeeded: false)
            try readiness.bind(to: store)
            await #expect(throws: ImportError.self) { try await readiness.waitForImport() }
        } else {
            try readiness.bind(to: store)
            let pending = Task.immediate { try await readiness.waitForImport() }
            complete(readiness, store: identifier, succeeded: false)
            await #expect(throws: ImportError.self) { try await pending.value }
        }
        let retry = Task.immediate { try await readiness.waitForImport() }
        complete(readiness, store: identifier)
        try await retry.value
    }

    @Test func cancelingOneWaitDoesNotCancelAnotherReaderOrRetry() async throws {
        let readiness = CloudKitImportReadiness()
        readiness.start()
        let store = try SwiftDataStore.inMemory()
        try readiness.bind(to: store)
        let first = Task.immediate { try await readiness.waitForImport() }
        let second = Task.immediate { try await readiness.waitForImport() }
        first.cancel()
        await #expect(throws: CancellationError.self) { try await first.value }
        let retry = Task.immediate { try await readiness.waitForImport() }
        try complete(readiness, store: storeIdentifier(store))
        try await second.value
        try await retry.value
    }

    @Test func retryUsesImportReceivedAfterTheOnlyReaderCanceled() async throws {
        let readiness = CloudKitImportReadiness()
        readiness.start()
        let store = try SwiftDataStore.inMemory()
        try readiness.bind(to: store)
        let pending = Task.immediate { try await readiness.waitForImport() }
        pending.cancel()
        await #expect(throws: CancellationError.self) { try await pending.value }

        try complete(readiness, store: storeIdentifier(store))
        try await readiness.waitForImport()
    }

    @Test func retirementRejectsPendingAndQueuedSuccess() async throws {
        let readiness = CloudKitImportReadiness()
        readiness.start()
        let store = try SwiftDataStore.inMemory()
        try readiness.bind(to: store)
        let pending = Task.immediate { try await readiness.waitForImport() }
        let identifier = try storeIdentifier(store)
        complete(readiness, store: identifier)
        readiness.invalidate()
        complete(readiness, store: identifier)
        await #expect(throws: CancellationError.self) { try await pending.value }
        await #expect(throws: CancellationError.self) { try await readiness.waitForImport() }
    }

    @Test(arguments: [true, false])
    func rejectsAnOldAccountsImportForTheSameFile(beforeBinding: Bool) async throws {
        let first = CloudKitImportReadiness()
        first.start()
        let store = try SwiftDataStore.inMemory()
        try first.bind(to: store)
        let pending = Task.immediate { try await first.waitForImport() }
        first.invalidate()
        await #expect(throws: CancellationError.self) { try await pending.value }

        let next = CloudKitImportReadiness(testingTimeout: .zero)
        next.start()
        let identifier = try storeIdentifier(store)
        if !beforeBinding {
            try next.bind(to: store)
        }
        next.receive(
            type: .import,
            storeIdentifier: identifier,
            startDate: .distantPast,
            endDate: Date(),
            succeeded: true,
            error: nil,
        )
        if beforeBinding {
            try next.bind(to: store)
        }
        await #expect(throws: CloudKitImportReadiness.Timeout.self) {
            try await next.waitForImport()
        }
        complete(next, store: identifier)
        try await next.waitForImport()
    }

    private func storeIdentifier(_ store: SwiftDataStore) throws -> String {
        let container = store.modelContainer
        let configuration = try #require(container.configurations.first)
        return try #require(container.storeIdentifier(forConfigurationNamed: configuration.name))
    }

    private func complete(
        _ readiness: CloudKitImportReadiness,
        store identifier: String,
        succeeded: Bool = true,
    ) {
        readiness.receive(
            type: .import,
            storeIdentifier: identifier,
            startDate: Date(),
            endDate: Date(),
            succeeded: succeeded,
            error: succeeded ? nil : ImportError(),
        )
    }
}
