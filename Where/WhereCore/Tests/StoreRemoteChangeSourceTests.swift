import Foundation
import Observation
import RegionKit
import SwiftData
import Synchronization
import Testing
@_spi(Testing) @testable import WhereCore

/// The `StoreRemoteChangeSource` seam that makes the CloudKit remote-import path
/// drivable off-device: the scripted double on demand, and a production history
/// observer watching a temporary on-disk store.
struct StoreRemoteChangeSourceTests {
    enum InspectedRows: CaseIterable {
        case compatible
        case newerDay
        case newerGeneration
    }

    /// A sibling can invalidate a success or a rejection, even during generation resolution.
    @Test(arguments: InspectedRows.allCases)
    func inspectionRejectsCrossingCommit(_ rows: InspectedRows) async throws {
        let fixture = try TemporaryHistoryStore()
        defer { fixture.remove() }
        let container = try fixture.makeContainer()
        let store = SwiftDataStore(modelContainer: container)
        let sibling = try fixture.makeContainer()
        let writer = ModelContext(sibling)
        let day = SDManualDay()
        if rows == .newerDay {
            day.minimumDataVersion = 7
        }
        writer.insert(day)
        if rows == .newerGeneration {
            let generation = SDWhereDataGeneration()
            generation.minimumDataVersion = 7
            writer.insert(generation)
        }
        try writer.save()
        await #expect(throws: RecordingPersistenceError.dataGenerationChanged) {
            try await store.inspectCompatibility {
                let crossing = ModelContext(sibling)
                // Reverse the verdict. The original finding cannot describe the new history.
                let imported = try #require(crossing.fetch(FetchDescriptor<SDManualDay>()).first)
                imported.minimumDataVersion = rows == .compatible ? 7 : 6
                for row in try crossing.fetch(FetchDescriptor<SDWhereDataGeneration>()) {
                    crossing.delete(row)
                }
                try crossing.save()
            }
        }
        let history = HistoryDescriptor<DefaultHistoryTransaction>()
        let before = try ModelContext(container).fetchHistory(history).map(\.transactionIdentifier)
        if rows == .compatible {
            await #expect(throws: StoreRecordCompatibilityError
                .requiresUpdate(.init(rawValue: 7)))
            {
                try await store.inspectCompatibility()
            }
        } else {
            let snapshot = try await store.inspectCompatibility()
            #expect(snapshot.historyHead == before.max())
        }
        let after = try ModelContext(container).fetchHistory(history).map(\.transactionIdentifier)
        #expect(after == before)
    }

    /// Compare two bookmarks on a real store. Saving the latest ID at completion acknowledges
    /// changes the scan has never seen. Advancing through only the inspected prefix catches up.
    @Test func historyPrefixCannotSkipLaterSibling() async throws {
        let fixture = try TemporaryHistoryStore()
        defer { fixture.remove() }
        let container = try fixture.makeContainer()
        let sibling = try ModelContext(fixture.makeContainer())
        sibling.author = "sibling"
        let first = SDTrackedRegion(
            regionID: Region.newYork.rawValue,
            generationID: .initial,
            changedBy: WhereCoreTestSupport.authorID,
        )
        sibling.insert(first)
        try sibling.save()

        let scanner = ModelContext(container)
        func newest() throws -> Int64 {
            let history = try scanner.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>())
            return try #require(history.map(\.transactionIdentifier).max())
        }
        func pending(after cursor: Int64) throws -> [DefaultHistoryTransaction] {
            try scanner.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>(
                predicate: #Predicate { $0.transactionIdentifier > cursor },
            ))
        }
        let inspected = try newest()
        let store = SwiftDataStore(modelContainer: container)
        #expect(try await store.trackedRegions() == [.newYork])
        let next = SDTrackedRegion(
            regionID: Region.france.rawValue,
            generationID: .initial,
            changedBy: WhereCoreTestSupport.authorID,
        )
        next.minimumDataVersion = 7
        sibling.insert(next)
        try sibling.save()
        let completion = try newest()
        #expect(completion > inspected)
        #expect(try pending(after: completion).isEmpty)
        #expect(try pending(after: inspected).map(\.author) == ["sibling"])

        // Simulate loss of the inspected prefix while this reader is terminated. A later
        // sibling transaction is no substitute for a local rescan of existing requirements.
        try scanner.deleteHistory(HistoryDescriptor<DefaultHistoryTransaction>())
        #expect(try scanner.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>()).isEmpty)
        sibling.insert(SDTrackedRegion(
            regionID: Region.california.rawValue,
            generationID: .initial,
            changedBy: WhereCoreTestSupport.authorID,
        ))
        try sibling.save()
        #expect(try scanner.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>()).count == 1)
        let restarted = try SwiftDataStore(modelContainer: fixture.makeContainer())
        await #expect(throws: StoreRecordCompatibilityError.requiresUpdate(.init(rawValue: 7))) {
            try await restarted.trackedRegions()
        }
    }

    /// At this callback SwiftData has accepted the save but has not yet written the changes.
    /// A competing commit here is deliberately later than our final history read.
    @Test func commitAfterHistoryCheck() async throws {
        let fixture = try TemporaryHistoryStore()
        defer { fixture.remove() }
        let container = try fixture.makeContainer()
        let sibling = try fixture.makeContainer()
        let store = SwiftDataStore(modelContainer: container)
        let author = WhereCoreTestSupport.authorID
        let original = PrimaryRegion(region: .newYork, appearance: nil, order: 0)
        try await store.perform { try await store.setPrimaryRegions([original], changedBy: author) }
        let injected = Mutex(false)
        let token = NotificationCenter.default.addObserver(
            forName: ModelContext.willSave,
            object: nil,
            queue: nil,
        ) { notification in
            guard let context = notification.object as? ModelContext,
                  context.container === container else { return }
            do {
                let external = ModelContext(sibling)
                let row = try #require(external.fetch(FetchDescriptor<SDTrackedRegion>()).first)
                row.minimumDataVersion = 7
                row.emoji = "future"
                try external.save()
                injected.withLock { $0 = true }
            } catch { Issue.record(error) }
        }
        defer { NotificationCenter.default.removeObserver(token) }
        try await store.perform { try await store.setPrimaryRegions([], changedBy: author) }
        #expect(injected.withLock { $0 })
        let result = try ModelContext(fixture.makeContainer())
        let rows = try result.fetch(FetchDescriptor<SDTrackedRegion>())
        // STU-379. This is a negative control for the proposed final history check.
        // The pending v6 delete erases the v7 row. A rollout needs a different guarantee.
        withKnownIssue("A history read and a SwiftData save are separate operations") {
            #expect(rows.first?.minimumDataVersion == 7)
        }
    }

    /// No observer runs on these containers. Test a future commit after opening but
    /// before the first fetch, and after the snapshot read but before its result escapes.
    @Test(arguments: [false, true])
    func futureImportBeforeNotification(duringRead: Bool) async throws {
        let fixture = try TemporaryHistoryStore()
        defer { fixture.remove() }
        let container = try fixture.makeContainer()
        let store = SwiftDataStore(modelContainer: container)
        let sibling = try fixture.makeContainer()
        @Sendable func commitImport() throws {
            let other = ModelContext(sibling)
            let row = SDTrackedRegion(
                regionID: Region.france.rawValue,
                generationID: .initial,
                changedBy: WhereCoreTestSupport.authorID,
            )
            row.minimumDataVersion = 7
            other.insert(row)
            try other.save()
        }
        if duringRead {
            await #expect(throws: RecordingPersistenceError.dataGenerationChanged) {
                try await store.readSnapshot {
                    let result = try await store.trackedRegions()
                    try commitImport()
                    return result
                }
            }
        } else {
            try commitImport()
        }
        await #expect(throws: StoreRecordCompatibilityError.requiresUpdate(.init(rawValue: 7))) {
            try await store.trackedRegions()
        }
    }

    /// The scripted double yields on `yield()`, so a test can drive the
    /// store-observes-remote-change path deterministically.
    @Test func scriptedSourceYields() async {
        let source = ScriptedStoreRemoteChangeSource()
        let stream = source.remoteChanges

        source.yield()

        #expect(await firstPing(stream, within: .seconds(2)))
    }

    /// A second container over the same file represents a sibling process or
    /// CloudKit import. Its transaction must reach the source without a posted
    /// test notification.
    @Test func historyObserverForwardsExternalAuthorForItsStore() async throws {
        let store = try TemporaryHistoryStore()
        defer { store.remove() }
        let container = try store.makeContainer()
        let sibling = try store.makeContainer()
        let source = try HistoryObserverRemoteChangeSource(
            modelContainer: container,
            localTransactionAuthor: "where-local",
        )
        let stream = source.remoteChanges
        let external = ModelContext(sibling)
        external.author = "where-other-process"
        external.insert(SDTrackedRegion(
            regionID: "us-TX",
            generationID: .initial,
            changedBy: WhereCoreTestSupport.authorID,
        ))
        try external.save()

        #expect(await firstPing(stream, within: .seconds(5)))
        await source.finishObservingForTesting()
    }

    /// The first tracked read catches a commit made before observation starts.
    /// A later invalidation can report the same counter even after another save.
    @Test func historyObserverCatchesUpAndForwardsARepeatedCounter() async throws {
        let store = try TemporaryHistoryStore()
        defer { store.remove() }
        let container = try store.makeContainer()
        let sibling = try store.makeContainer()
        let external = ModelContext(sibling)
        external.author = "where-other-process"
        let reader = SwiftDataStore(modelContainer: container)
        let source = try HistoryObserverRemoteChangeSource(
            modelContainer: container,
            localTransactionAuthor: "where-local",
            testingMakeObservations: {
                let region = SDTrackedRegion(
                    regionID: "us-TX",
                    generationID: .initial,
                    changedBy: WhereCoreTestSupport.authorID,
                )
                region.minimumDataVersion = 7
                external.insert(region)
                try external.save()
                let observer = try HistoryObserver(modelContainer: container)
                return Observations {
                    _ = observer.eventCounter
                    return 0
                }
            },
        )

        // The import landed during observer setup. No notification has reached the reader.
        await #expect(throws: StoreRecordCompatibilityError.requiresUpdate(.init(rawValue: 7))) {
            try await reader.trackedRegions()
        }
        try #require(await firstPing(source.remoteChanges, within: .seconds(5)))
        external.insert(SDTrackedRegion(
            regionID: "us-CA",
            generationID: .initial,
            changedBy: WhereCoreTestSupport.authorID,
        ))
        try external.save()
        #expect(await firstPing(source.remoteChanges, within: .seconds(5)))
        await source.finishObservingForTesting()
    }

    /// The transaction author prevents local commits from running a second,
    /// full remote reconciliation after their focused one.
    @Test func historyObserverSuppressesItsLocalTransactionAuthor() async throws {
        let store = try TemporaryHistoryStore()
        defer { store.remove() }
        let container = try store.makeContainer()
        let localAuthor = "where-local"
        let source = try HistoryObserverRemoteChangeSource(
            modelContainer: container,
            localTransactionAuthor: localAuthor,
        )
        let stream = source.remoteChanges
        let local = ModelContext(container)
        local.author = localAuthor
        local.insert(SDTrackedRegion(
            regionID: "us-TX",
            generationID: .initial,
            changedBy: WhereCoreTestSupport.authorID,
        ))
        try local.save()

        #expect(await firstPing(stream, within: .milliseconds(500)) == false)
        await source.finishObservingForTesting()
    }

    /// A separate SwiftData store (Periscope in the app) must not invalidate
    /// Where data or cause a refresh/logging feedback loop.
    @Test func historyObserverIgnoresChangeForAnotherStore() async throws {
        let whereStore = try TemporaryHistoryStore()
        defer { whereStore.remove() }
        let container = try whereStore.makeContainer()
        let otherStore = try TemporaryHistoryStore()
        defer { otherStore.remove() }
        let source = try HistoryObserverRemoteChangeSource(
            modelContainer: container,
            localTransactionAuthor: "where-local",
        )
        let stream = source.remoteChanges
        let other = try ModelContext(otherStore.makeContainer())
        other.author = "periscope"
        other.insert(SDTrackedRegion(
            regionID: "us-TX",
            generationID: .initial,
            changedBy: WhereCoreTestSupport.authorID,
        ))
        try other.save()

        #expect(await firstPing(stream, within: .milliseconds(500)) == false)
        await source.finishObservingForTesting()
    }

    /// Observation tasks must not retain the source past its owner's lifetime.
    @Test func historyObserverSourceFinishesWhenReleased() async throws {
        let store = try TemporaryHistoryStore()
        defer { store.remove() }
        let container = try store.makeContainer()
        weak var weakSource: HistoryObserverRemoteChangeSource?
        let stream: AsyncStream<Void>

        do {
            let source = try HistoryObserverRemoteChangeSource(
                modelContainer: container,
                localTransactionAuthor: "where-local",
            )
            weakSource = source
            stream = source.remoteChanges
        }

        #expect(weakSource == nil)
        #expect(await firstPing(stream, within: .milliseconds(500)) == false)
    }
}

/// Keep only the directory here. A retained container keeps SQLite files open when
/// the test's deferred cleanup unlinks them. Open each container after registering cleanup.
private struct TemporaryHistoryStore {
    private let directory: URL

    init() throws {
        directory = FileManager.default.temporaryDirectory.appending(
            path: "where-history-observer-\(UUID().uuidString)",
            directoryHint: .isDirectory,
        )
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func makeContainer() throws -> ModelContainer {
        let schema = Schema(SwiftDataStore.inspectorModelTypes)
        let configuration = ModelConfiguration(
            schema: schema,
            url: directory.appending(path: "Where.store"),
            cloudKitDatabase: .none,
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    func remove() {
        do {
            try FileManager.default.removeItem(at: directory)
        } catch {
            Issue.record("Could not remove temporary history store: \(error)")
        }
    }
}

/// Awaits the first source emission, returning `false` if none arrives within
/// `budget`. A bounded wait lets rejection tests prove silence without hanging.
private func firstPing(_ stream: AsyncStream<Void>, within budget: Duration) async -> Bool {
    await withTaskGroup(of: Bool.self) { group in
        group.addTask {
            for await _ in stream {
                return true
            }
            return false
        }
        group.addTask {
            try? await Task.sleep(for: budget)
            return false
        }
        let result = await group.next() ?? false
        group.cancelAll()
        return result
    }
}

@MainActor
extension StoreRemoteChangeSourceTests {
    /// Recreate every owner. Only the temporary file and the fixture's verified origin survive.
    @Test func offlineCorrectionAndMissedImportAcrossRestarts() async throws {
        let fixture = try TemporaryHistoryStore()
        defer { fixture.remove() }
        let installation = InstallationRecordingContext.testing
        let binding = LocalStoreBinding(
            domain: .cloud(.init(containerIdentifier: "iCloud.test", userRecordName: "account-a")),
            installation: installation.currentDevice.id,
            store: .init(),
            environment: .development,
        )
        let day = CalendarDay(year: 2025, month: 1, day: 2)
        let date = WhereCoreTestSupport.iso("2025-01-02T12:00:00-08:00")
        weak var previous: SwiftDataStore?

        enum Visit {
            case correct
            case verify
            case blocked
        }
        @MainActor func visit(_ step: Visit) async throws {
            let transport = ScriptedDataCompatibilityTransport(version: 6)
            let receipts = InMemoryDataCompatibilityReceipt()
            let coordinator = DataCompatibilityCoordinator(
                transport: transport,
                receipts: receipts,
                version: .current,
            )
            var opened: SwiftDataStore?
            var scans = 0
            coordinator.enableLocalInspection(
                evidence: .verified(binding, .init(rawValue: 6)),
                expected: binding,
                open: {
                    let store = try SwiftDataStore(modelContainer: fixture.makeContainer())
                    opened = store
                    previous = store
                    return store
                },
                afterScan: { scans += 1 },
                allowTemporaryFile: true,
            )
            let hold = RecordingRetirementSuspension()
            await transport.holdNextLookup(hold)
            let identity = Task { try await transport.domain() }
            var services: WhereServices?
            do {
                try await waitForCompatibility { await hold.isHeld }
                await coordinator.refresh { .disabled }
                switch step {
                    case .correct, .verify:
                        let admission = try coordinator.requireAccess()
                        #expect(admission.domain == binding.domain)
                        #expect(scans == 1)
                        let store = try #require(opened)
                        let session = WhereServices.forTesting(
                            store: store,
                            locationSource: ScriptedLocationSource(authorizationStatus: .denied),
                            installationContext: installation,
                            aggregator: DayAggregator(timeZone: WhereCoreTestSupport.pacific),
                            now: { date },
                        )
                        services = session
                        let report = try await session.reports.yearReport(for: day.year)
                        #expect(report.days.map(\.day) == [day])
                        if step == .correct {
                            #expect(report.totals == [.newYork: 1])
                            try await session.journal.overrideDay(
                                date: date,
                                regions: [.france],
                                audit: nil,
                            )
                        } else {
                            #expect(report.totals == [.france: 1])
                        }
                    case .blocked:
                        #expect(throws: DataCompatibilityFailure.self) {
                            try coordinator.requireAccess()
                        }
                        let reader = try ReportReader(
                            store: #require(opened),
                            aggregator: DayAggregator(timeZone: WhereCoreTestSupport.pacific),
                            attributor: RegionAttributor.shared,
                        )
                        await #expect(throws: DataCompatibilityFailure.self) {
                            try await reader.yearReport(for: day.year)
                        }
                        if case let .blocked(.updateRequired(version, _)) = coordinator.state {
                            #expect(version.rawValue == 7)
                        } else {
                            Issue
                                .record("A missed import outside the report year must block access")
                        }
                }
                #expect(await hold.isHeld)
                #expect(await transport.lookupCount == 1)
                #expect(await transport.readCount == 0)
                #expect(await transport.saveCount == 0)
                #expect(receipts.receipt == nil)
            } catch {
                await hold.release()
                await services?.shutdown()
                throw error
            }
            await hold.release()
            await services?.shutdown()
            let resolved = try await identity.value
            #expect(resolved == binding.domain)
        }

        do {
            let seed = try ModelContext(fixture.makeContainer())
            seed.insert(SDManualDay(value: DayPresence(
                day: day,
                regions: [.newYork],
                changedByDeviceID: installation.currentDevice.id,
            ), generationID: .initial))
            try seed.save()
        }
        try await visit(.correct)
        try await waitForCompatibility { previous == nil }
        try await visit(.verify)
        try await waitForCompatibility { previous == nil }
        do {
            let importer = try ModelContext(fixture.makeContainer())
            let future = SDManualDay()
            future.dayKey = CalendarDay(year: 2024, month: 12, day: 31).iso8601
            future.minimumDataVersion = 7
            importer.insert(future)
            try importer.save()
        }
        try await visit(.blocked)
        try await waitForCompatibility { previous == nil }
    }
}
