import Foundation
import RegionKit
import SwiftData
import Testing
@_spi(Testing) @testable import WhereCore

/// Candidate records and delivery schedules. Only the coordinator, policy reads and
/// manual-day storage below are production code. There is no real cloud service here.
@MainActor
struct CompatibilityPublicationTests {
    private let phone = RecordingDeviceID(rawValue: UUID())
    private let tablet = RecordingDeviceID(rawValue: UUID())
    private let v6 = DataModelVersion(rawValue: 6)
    private let v7 = DataModelVersion(rawValue: 7)

    private struct Publication: Hashable {
        let domain: DataCompatibilityDomain
        let author: RecordingDeviceID?
        let version: DataModelVersion
    }

    /// A publication set sampled from the mirror is a lower bound. Feed its maximum to
    /// the production gate as if it were authoritative to exhibit the false admission.
    @Test(arguments: [true, false])
    func freshReaderNeedsEvidenceBeyondPartialImports(v7Committed: Bool) async throws {
        let remote = ScriptedDataCompatibilityTransport(version: 6)
        let account = await remote.currentDomain
        let six = Publication(domain: account, author: tablet, version: v6)
        let seven = Publication(domain: account, author: phone, version: v7)
        let imported: Set = [six]
        let complete = v7Committed ? imported.union([seven]) : imported
        let observed = try #require(imported.map(\.version).max())
        let actual = try #require(complete.map(\.version).max())
        await remote.setVersion(actual.rawValue)

        let partial = DataCompatibilityCoordinator(
            transport: ScriptedDataCompatibilityTransport(version: observed.rawValue),
            receipts: InMemoryDataCompatibilityReceipt(),
            version: v6,
        )
        await partial.refresh { .disabled }
        #expect(partial.state.allowsStore)
        let authoritative = DataCompatibilityCoordinator(
            transport: remote,
            receipts: InMemoryDataCompatibilityReceipt(),
            version: v6,
        )
        await authoritative.refresh { .disabled }
        #expect(authoritative.state.allowsStore == !v7Committed)
        #expect(await remote.saveCount == 0)
    }

    /// Represent a new reset interpretation with today's valid reset fields. Without
    /// a marker a v6 reader has no way to distinguish this effect from a v6 reset.
    @Test(arguments: [true, false], [true, false])
    func globalResetNeedsEvidenceWhenDeliveryIsReordered(
        payloadFirst: Bool,
        marked: Bool,
    ) async throws {
        let transport = ScriptedDataCompatibilityTransport(version: 6)
        let gate = DataCompatibilityCoordinator(
            transport: transport,
            receipts: InMemoryDataCompatibilityReceipt(),
            version: v6,
        )
        await gate.refresh { .disabled }
        try #require(gate.state.allowsStore)
        let store = try SwiftDataStore.inMemory()
        #expect(try await store.dataGeneration().id == .initial)
        await transport.setVersion(7)
        if !payloadFirst {
            await gate.refresh { .disabled }
        }
        let reset = WhereDataGeneration(
            id: .init(rawValue: UUID()),
            parentIDs: [.initial],
            revision: 1,
            changedAt: .now,
            changedByDeviceID: phone,
            reason: .accountReset,
        )
        let context = ModelContext(store.modelContainer)
        let row = SDWhereDataGeneration(value: reset)
        row.minimumDataVersion = marked ? 7 : nil
        context.insert(row)
        try context.save()
        #expect(gate.state.allowsStore == payloadFirst)
        if payloadFirst {
            if marked {
                await #expect(throws: StoreRecordCompatibilityError.requiresUpdate(v7)) {
                    try await store.dataGeneration()
                }
            } else {
                #expect(try await store.dataGeneration().id == reset.id)
            }
            await gate.refresh { .disabled }
        }
        #expect(gate.state.allowsStore == false)
    }

    @Test func mutablePublishersCanLoseTheMaximum() async throws {
        let store = try SwiftDataStore.inMemory()
        let publisher = phone
        let remover = tablet
        let account = DataCompatibilityDomain.cloud(.init(
            containerIdentifier: "iCloud.test",
            userRecordName: "account-a",
        ))
        let six = Publication(domain: account, author: nil, version: v6)
        let seven = Publication(domain: account, author: phone, version: v7)
        let profile = RecordingDeviceProfile(
            id: phone,
            systemName: "Phone",
            kind: .phone,
            registeredAt: Date(timeIntervalSince1970: 1_730_000_000),
            registrationGenerationID: .initial,
        )
        try await store.perform {
            try await store.addRecordingDeviceProfile(profile)
            try await store.setRecordingDeviceCheckIn(.init(
                deviceID: publisher,
                revision: 1,
                lastSeenAt: .now,
                status: .recording,
            ))
        }
        let immutable = Set([six, seven, seven, six])
        let resolver = RecordingDevicePolicyResolver(store: store, currentDeviceID: phone)
        let before = try await resolver.snapshot()
        #expect(before.checkIns.map(\.id) == [phone])
        let live = [phone: v7]
        let legacy = six.version
        #expect(max(legacy, live.values.max() ?? legacy) == v7)

        // A stale whole-profile replacement carries the older maximum with a new nickname.
        let stale = Publication(domain: account, author: phone, version: v6)
        var profiles = [phone: seven]
        try await store.perform {
            try await store.setRecordingDeviceNickname("Renamed", for: publisher)
        }
        profiles[phone] = stale
        #expect(try await store.recordingDeviceProfiles().first?.nickname == "Renamed")
        #expect(profiles.values.map(\.version).max() == v6)
        try await store.perform {
            try await store.addRecordingDeviceRemoval(.init(
                id: .init(rawValue: UUID()),
                deviceID: publisher,
                removedAt: .now,
                removedByDeviceID: remover,
            ))
        }
        let retired = try await Set(resolver.snapshot().removals.map(\.deviceID))
        let remaining = live.filter { !retired.contains($0.key) }
        #expect(max(legacy, remaining.values.max() ?? legacy) == v6)
        try await store.perform {
            _ = try await store.rotateDataGeneration(
                reason: .accountReset,
                changedBy: remover,
                at: .now,
            )
        }
        #expect(immutable.count == 2)
        #expect(immutable.map(\.version).max() == v7)
        #expect(immutable.first { $0.version == v7 }?.author == publisher)
        #expect(immutable.first { $0.version == v6 }?.author == nil)
    }

    /// Exercise the proposal's registration prerequisite against real store evidence. The
    /// test grants restricted enrollment access after a synthetic authoritative empty read.
    @Test func enrollmentRequiresLiveAuthority() async throws {
        let store = try SwiftDataStore.inMemory()
        let resolver = RecordingDevicePolicyResolver(store: store, currentDeviceID: phone)
        let profile = RecordingDeviceProfile(
            id: phone,
            systemName: "Phone",
            kind: .phone,
            registeredAt: Date(timeIntervalSince1970: 1_730_000_000),
            registrationGenerationID: .initial,
        )
        let remote = ScriptedDataCompatibilityTransport(version: nil)
        let receipts = InMemoryDataCompatibilityReceipt()
        let gate = DataCompatibilityCoordinator(transport: remote, receipts: receipts, version: v6)
        func refresh(consented: Bool, permission: LocationAuthorizationStatus) async {
            await gate.refresh {
                let policy = try await resolver.snapshot()
                guard consented, policy.profiles.contains(profile),
                      policy.currentDeviceResetBarrier == nil,
                      !policy.removals.contains(where: { $0.deviceID == profile.id })
                else { return .disabled }
                return permission == .always ? .recording(profile.id) : .permissionRequired
            }
        }
        await refresh(consented: true, permission: .always)
        #expect(gate.state.allowsStore == false)
        for _ in 0 ..< 2 {
            try await store.perform { try await store.addRecordingDeviceProfile(profile) }
            await refresh(consented: false, permission: .always)
            await refresh(consented: true, permission: .denied)
        }
        #expect(try await store.recordingDeviceProfiles() == [profile])
        #expect(await remote.saveCount == 0)
        let lost = DataCompatibilityTransportError.unavailable(URLError(.networkConnectionLost))
        await remote.setSaveError(lost)
        await refresh(consented: true, permission: .always)
        #expect(gate.state.allowsStore == false)
        #expect(await remote.remote?.version == v6)
        await refresh(consented: true, permission: .always)
        #expect(gate.state.allowsStore)
        #expect(await remote.saveCount == 1)

        let remover = tablet
        try await store.perform {
            try await store.addRecordingDeviceRemoval(.init(
                id: .init(rawValue: UUID()),
                deviceID: profile.id,
                removedAt: .now,
                removedByDeviceID: remover,
            ))
        }
        let upgrade = DataCompatibilityCoordinator(
            transport: remote,
            receipts: receipts,
            version: v7,
        )
        await upgrade.refresh {
            let policy = try await resolver.snapshot()
            return policy.removals.contains { $0.deviceID == profile.id }
                ? .disabled : .recording(profile.id)
        }
        #expect(upgrade.state.allowsStore == false)
        #expect(await remote.saveCount == 1)
    }

    @Test func upgradedOfflineViewerCannotCertifyAnUpgrade() async throws {
        let remote = ScriptedDataCompatibilityTransport(version: 6)
        let receipts = InMemoryDataCompatibilityReceipt()
        let original = DataCompatibilityCoordinator(
            transport: remote,
            receipts: receipts,
            version: v6,
        )
        await original.refresh { .disabled }
        let established = try #require(receipts.receipt)
        let offline = DataCompatibilityTransportError.unavailable(URLError(.notConnectedToInternet))
        await remote.setReadError(offline)
        let upgraded = DataCompatibilityCoordinator(
            transport: remote,
            receipts: receipts,
            version: v7,
        )
        await upgraded.refresh { .disabled }
        #expect(upgraded.state.allowsStore == false)
        #expect(await remote.saveCount == 0)
        #expect(await remote.remote?.version == v6)

        // Candidate: retain a previously verified local floor separately from build support.
        let local = try SwiftDataStore.inMemory()
        let edit = DayPresence(
            day: .init(year: 2026, month: 3, day: 15),
            regions: [.newYork],
            changedByDeviceID: tablet,
        )
        try established.requireAccess(version: v6)
        try await local.perform { try await local.setManualDay(edit) }
        #expect(try await local.allManualDays() == [edit])
        #expect(throws: DataCompatibilityFailure.self) {
            try established.requireAccess(version: v7)
        }
    }

    @Test func attributionRequiresMatchingEvidence() {
        let account = DataCompatibilityDomain.cloud(.init(
            containerIdentifier: "iCloud.test",
            userRecordName: "account-a",
        ))
        let other = DataCompatibilityDomain.cloud(.init(
            containerIdentifier: "iCloud.test",
            userRecordName: "account-b",
        ))
        let winning = Publication(domain: account, author: phone, version: v7)
        let stale = Publication(domain: account, author: tablet, version: v6)
        let foreign = Publication(domain: other, author: tablet, version: v7)
        let tied = Publication(domain: account, author: tablet, version: v7)
        let legacy = Publication(domain: account, author: nil, version: v7)

        func publisher(
            in records: Set<Publication>,
            active: Set<RecordingDeviceID>,
        ) -> RecordingDeviceID? {
            let matches = records.filter { $0.domain == account && $0.version == v7 }
            guard matches.count == 1, let author = matches.first?.author,
                  active.contains(author) else { return nil }
            return author
        }
        let active = Set([phone, tablet])
        #expect(publisher(in: [foreign, stale], active: active) == nil)
        #expect(publisher(in: [legacy, stale], active: active) == nil)
        #expect(publisher(in: [winning, foreign, stale], active: active) == phone)
        #expect(publisher(in: [winning, tied], active: active) == nil)
        #expect(publisher(in: [winning], active: [tablet]) == nil)
    }

    /// Distinguish a stale authorization callback from revocation after dispatch. The
    /// coordinator acts on the sampled status and cannot recall a dispatched request.
    @Test(arguments: [true, false])
    func permissionCanChangeDuringPublication(beforeDispatch: Bool) async throws {
        let transport = ScriptedDataCompatibilityTransport(version: 6)
        let gate = DataCompatibilityCoordinator(
            transport: transport,
            receipts: InMemoryDataCompatibilityReceipt(),
            version: v7,
        )
        let hold = RecordingRetirementSuspension()
        if !beforeDispatch {
            await transport.holdNextAdvance(hold)
        }
        let location = ScriptedLocationSource(authorizationStatus: .always)
        let task = Task {
            await gate.refresh {
                let permission = await location.currentAuthorization()
                if beforeDispatch {
                    await hold.hold()
                }
                return permission == .always ? .recording(phone) : .permissionRequired
            }
        }
        try await waitForCompatibility { await hold.isHeld }
        location.emitAuthorization(.denied)
        #expect(await location.currentAuthorization() == .denied)
        #expect(await transport.saveCount == (beforeDispatch ? 0 : 1))
        #expect(await transport.remote?.version == v6)
        await hold.release()
        await task.value
        #expect(await transport.remote?.version == v7)
    }

    /// A v7-only region is deliberately opaque to this build. Deletion travels as a
    /// tombstone in the proposed revision log. Today's manual-day deletion is physical.
    private struct Revision: Hashable {
        let day: CalendarDay
        let author: RecordingDeviceID
        let regions: [String]?
        let minimum: DataModelVersion

        /// Simulate a remote whole-row replacement, bypassing Where's client checks.
        /// The fixture has exactly one logical day per store, keyed by generation and day.
        @MainActor
        func replace(in store: SwiftDataStore) throws {
            let context = ModelContext(store.modelContainer)
            let existing = try context.fetch(FetchDescriptor<SDManualDay>()).first
            if let regions {
                let row = existing ?? SDManualDay()
                row.generationID = WhereDataGenerationID.initial.rawValue
                row.dayKey = day.iso8601
                row.changedByDeviceID = author.rawValue
                row.regionRaws = regions
                row.minimumDataVersion = minimum.rawValue
                if existing == nil {
                    context.insert(row)
                }
            } else if let existing {
                context.delete(existing)
            }
            try context.save()
        }
    }

    @Test(arguments: [true, false], [true, false])
    func disconnectedChangesNeedAtomicRevisions(delete: Bool, olderFirst: Bool) async throws {
        let day = CalendarDay(year: 2026, month: 3, day: 15)
        let original = DayPresence(day: day, regions: [.newYork], changedByDeviceID: phone)
        let older = try SwiftDataStore.inMemory()
        let newer = try SwiftDataStore.inMemory()
        for client in [older, newer] {
            try await client.perform { try await client.setManualDay(original) }
            #expect(try await client.allManualDays() == [original])
        }
        let edited = DayPresence(day: day, regions: [.california], changedByDeviceID: phone)
        try await older.perform {
            if delete {
                try await older.clearManualDay(day)
            } else {
                try await older.setManualDay(edited)
            }
        }
        let local = try await older.allManualDays()
        #expect(local == (delete ? [] : [edited]))
        let old = Revision(
            day: day,
            author: phone,
            regions: local.first?.regions.map(\.rawValue),
            minimum: v6,
        )
        let future = Revision(day: day, author: tablet, regions: ["test-only-v7"], minimum: v7)
        try future.replace(in: newer)
        let order = olderFirst ? [old, future] : [future, old]
        let fresh = try SwiftDataStore.inMemory()
        for client in [older, newer, fresh] {
            for revision in order {
                try revision.replace(in: client)
            }
            let context = ModelContext(client.modelContainer)
            let rows = try context.fetch(FetchDescriptor<SDManualDay>())
            if delete, !olderFirst {
                #expect(rows.isEmpty)
            } else {
                let raw = try #require(rows.first)
                #expect(rows.count == 1)
                #expect(raw.dayKey == day.iso8601)
                #expect(raw.changedByDeviceID == (olderFirst ? tablet : phone).rawValue)
                #expect(raw.minimumDataVersion == (olderFirst ? 7 : 6))
                #expect(raw
                    .regionRaws == (olderFirst ? ["test-only-v7"] : [Region.california.rawValue]))
            }
        }

        // The same committed revisions reach both peers and a clean reader. A retry has
        // the same identity. Keep conflicting edits and tombstones for explicit resolution.
        for initial in [Set([old]), Set([future]), Set<Revision>()] {
            var received = initial
            for revision in order + order {
                received.insert(revision)
            }
            #expect(received == [old, future])
            #expect(received.map(\.minimum).max() == v7)
            #expect(received.filter { $0.regions == nil }.count == (delete ? 1 : 0))
        }
    }

    @Test(arguments: [true, false])
    func splitFieldsDefeatLocalValidation(futurePayload: Bool) throws {
        let store = try SwiftDataStore.inMemory()
        let day = CalendarDay(year: 2026, month: 3, day: 15)
        let mixed = Revision(
            day: day,
            author: futurePayload ? tablet : phone,
            regions: futurePayload ? ["test-only-v7"] : [Region.newYork.rawValue],
            minimum: futurePayload ? v6 : v7,
        )
        try mixed.replace(in: store)
        let context = ModelContext(store.modelContainer)
        let raw = try #require(try context.fetch(FetchDescriptor<SDManualDay>()).first)
        if futurePayload {
            // An old minimum lets the old decoder silently discard an unknown value.
            _ = try raw.checkedMinimum()
            let decoded = try #require(raw.toValue())
            #expect(decoded.day == day)
            #expect(decoded.changedByDeviceID == tablet)
            #expect(decoded.regions.isEmpty)
        } else {
            // Raising only the minimum does not recover the discarded v7 payload.
            #expect(throws: StoreRecordCompatibilityError.requiresUpdate(v7)) {
                try raw.checkedMinimum()
            }
        }
        #expect(raw.regionRaws == (futurePayload ? ["test-only-v7"] : [Region.newYork.rawValue]))
        #expect(raw.minimumDataVersion == (futurePayload ? 6 : 7))
    }
}
