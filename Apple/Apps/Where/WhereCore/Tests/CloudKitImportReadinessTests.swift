import CoreData
import Foundation
import Observation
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
        let activity = try #require(readiness.activity)
        #expect(activity.download == nil)
        #expect(activity.upload == nil)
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
        // The later failure belongs in Settings. Both readers can still use the first import.
        let retry = Date().addingTimeInterval(1)
        let finish = retry.addingTimeInterval(2)
        readiness.receive(
            type: .import,
            identifier: UUID(),
            storeIdentifier: identifier,
            startDate: retry,
            endDate: finish,
            succeeded: false,
            error: ImportError(),
        )
        if beforeBinding {
            #expect(readiness.activity == nil)
            try readiness.bind(to: store)
        }
        try await readiness.waitForImport()
        try await readiness.waitForImport()
        guard case let .failed(date, error) = readiness.activity?.download else {
            Issue.record("Expected the more recent import failure")
            return
        }
        #expect(date == finish)
        #expect(error is ImportError)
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
                identifier: UUID(),
                storeIdentifier: identifier,
                startDate: Date(),
                endDate: type == .import ? nil : Date(),
                succeeded: true,
                error: nil,
            )
            if type == .setup {
                #expect(readiness.activity?.download == nil)
                #expect(readiness.activity?.upload == nil)
            }
        }
        await #expect(throws: CloudKitImportReadiness.Timeout.self) {
            try await readiness.waitForImport()
        }
        complete(readiness, store: identifier)
        try await readiness.waitForImport()
    }

    @Test(arguments: [true, false])
    func keepsRetryResultDespiteLateAndDuplicateExports(beforeBinding: Bool) async throws {
        let readiness = CloudKitImportReadiness()
        readiness.start()
        let store = try SwiftDataStore.inMemory()
        let identifier = try storeIdentifier(store)
        complete(readiness, store: identifier)
        if !beforeBinding {
            try readiness.bind(to: store)
            try await readiness.waitForImport()
        }

        let first = UUID()
        let retry = UUID()
        let start = Date()
        let retryStart = start.addingTimeInterval(5)
        let finish = retryStart.addingTimeInterval(2)
        @MainActor func export(_ id: UUID, start: Date, end: Date?, error: (any Error)? = nil) {
            readiness.receive(
                type: .export,
                identifier: id,
                storeIdentifier: identifier,
                startDate: start,
                endDate: end,
                succeeded: end != nil && error == nil,
                error: error,
            )
        }
        export(first, start: start, end: start.addingTimeInterval(1), error: ImportError())
        export(retry, start: retryStart, end: nil)
        // A timestamp alone cannot identify the completion for this retry.
        export(UUID(), start: retryStart, end: finish, error: ImportError())
        if beforeBinding {
            #expect(readiness.activity == nil)
            try readiness.bind(to: store)
        }
        guard case let .started(date) = readiness.activity?.upload else {
            Issue.record("Expected an upload that has only started")
            return
        }
        #expect(date == retryStart)

        await confirmation("The visible page sees the upload finish") { changed in
            withObservationTracking {
                _ = readiness.activity
            } onChange: {
                changed()
            }
            export(retry, start: retryStart, end: finish)
        }
        export(first, start: start, end: finish.addingTimeInterval(3), error: ImportError())
        export(retry, start: retryStart, end: nil)
        guard case let .completed(end) = readiness.activity?.upload,
              case .completed = readiness.activity?.download
        else {
            Issue.record("Expected both the import and the successful upload retry")
            return
        }
        #expect(end == finish)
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
        #expect(readiness.activity == nil)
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
            identifier: UUID(),
            storeIdentifier: identifier,
            startDate: .distantPast,
            endDate: Date(),
            succeeded: true,
            error: nil,
        )
        if beforeBinding {
            try next.bind(to: store)
        }
        #expect(next.activity?.download == nil)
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
            identifier: UUID(),
            storeIdentifier: identifier,
            startDate: Date(),
            endDate: Date(),
            succeeded: succeeded,
            error: succeeded ? nil : ImportError(),
        )
    }
}
