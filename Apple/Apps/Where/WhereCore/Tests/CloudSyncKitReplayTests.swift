import Foundation
import RegionKit
import Testing
@testable import WhereCore

struct CloudSyncKitReplayTests {
    /// Fixed IDs distinguish a merge from picking one writer's whole revision.
    private static func id(_ suffix: UInt8) -> UUID {
        UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, suffix))
    }

    private let firstID = PlannedStay.ID(rawValue: id(1))
    private let nextID = PlannedStay.ID(rawValue: id(2))

    private func march(_ day: Int) -> CalendarDay {
        CalendarDay(year: 2026, month: 3, day: day)
    }

    private func trip(_ region: Region, through end: Int) throws -> PlannedStay {
        try PlannedStayTestSupport.stay(
            id: firstID,
            region: region,
            arrival: march(1),
            departure: march(end),
        )
    }

    @Test func wholeStayControlLosesThePhoneDestination() throws {
        let spain = try #require(Region(rawValue: "es"))
        let phone = try PlannedStayRecord(
            id: Self.id(11),
            stayID: firstID,
            value: trip(spain, through: 10),
            updatedAt: Date(timeIntervalSince1970: 32400),
            changedByDeviceID: RecordingDeviceID(rawValue: Self.id(21)),
        )
        let tablet = try PlannedStayRecord(
            id: Self.id(12),
            stayID: firstID,
            value: trip(.france, through: 12),
            updatedAt: Date(timeIntervalSince1970: 36000),
            changedByDeviceID: RecordingDeviceID(rawValue: Self.id(22)),
        )
        let intended = try trip(spain, through: 12)
        for records in [[phone, tablet], [tablet, phone]] {
            let selected = try #require(records.sorted { PlannedStayRecord.newer($0, than: $1) }
                .first)
            #expect(selected == tablet)
            #expect(selected.value?.region == .france)
            #expect(selected.value != intended)
        }
    }

    private typealias Field = CloudSyncReplica.Field
    private typealias Edit = CloudSyncReplica.Edit
    private typealias Value = CloudSyncReplica.Value

    private let destination = Field.region(1)
    private let departure = Field.departure(1)
    private let arrival = Field.arrival(2)

    private func window(_ day: Int) -> Value {
        .window(.init(exact: march(day)))
    }

    /// The two object numbers map to stable stay IDs in the real preview, not array positions.
    private func preview(from old: Int, to new: Int, ending: Int = 22) throws -> [Field: Value] {
        let original = try trip(.france, through: old)
        let neighbor = try PlannedStayTestSupport.stay(
            id: nextID,
            region: .ontario,
            arrival: march(old),
            departure: march(ending),
        )
        let move = try PlannedStayEdit(
            replacing: original,
            with: trip(.france, through: new),
            in: [original, neighbor],
        )
        let next = try #require(move.next)
        #expect(next.id == nextID)
        return [departure: .window(move.updated.departure), arrival: .window(next.arrival)]
    }

    private func installed(
        _ writer: Int,
        scope: CloudSyncReplica.Scope = .init(account: 1, generation: 1),
    ) throws -> CloudSyncReplica {
        var origin = CloudSyncReplica(writer: 0, scope: scope)
        var reader = CloudSyncReplica(writer: writer, scope: scope)
        let initial = try origin.save(
            [destination: .region(.france), departure: window(10), arrival: window(10)],
            at: 0,
        )
        for edit in initial {
            try reader.receive(edit)
        }
        return reader
    }

    private func copy<T: Codable>(_ value: T) throws -> T {
        try JSONDecoder().decode(T.self, from: JSONEncoder().encode(value))
    }

    /// The fixture supplies positive baseline evidence only after delivering the current
    /// records. The reader gets no prior queue, previous snapshots or missing intermediate edits.
    private func fresh(_ source: CloudSyncReplica) throws -> CloudSyncReplica {
        var reader = CloudSyncReplica(writer: 3, verified: false)
        for field in source.current.keys.sorted() {
            for edit in source.current[field] ?? [] {
                try reader.receive(copy(edit))
                #expect(reader.winner(field) == nil)
            }
        }
        reader = try copy(reader)
        reader.verified = true
        #expect(reader.staged.isEmpty)
        return reader
    }

    private func orders(_ edits: [Edit]) -> [[Edit]] {
        guard !edits.isEmpty else { return [[]] }
        return edits.indices.flatMap { index -> [[Edit]] in
            var rest = edits
            let first = rest.remove(at: index)
            return orders(rest).map { [first] + $0 }
        }
    }

    private func deliver(_ edit: Edit, to reader: inout CloudSyncReplica) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let packet = try encoder.encode(edit)
        try reader.receive(packet)
        let count = reader.applications
        try reader.receive(packet)
        #expect(reader.applications == count)
    }

    @Test func independentFieldsKeepBothAuthorsInEitherOrder() throws {
        let spain = try #require(Region(rawValue: "es"))
        var phone = try installed(1)
        var tablet = try installed(2)
        let a = try phone.save([destination: .region(spain)], at: 900)
        let b = try tablet.save([departure: window(12)], at: 1000)
        for queue in orders(a + b) {
            var readers = try [phone, tablet, installed(3)]
            for edit in queue {
                for index in readers.indices {
                    try deliver(edit, to: &readers[index])
                }
            }
            try readers.append(fresh(readers[0]))
            for reader in try copy(readers) {
                #expect(reader.winner(destination) == a.first)
                #expect(reader.winner(departure) == b.first)
                #expect(reader.winner(destination)?.value == .region(spain))
                #expect(reader.winner(departure)?.value == window(12))
                #expect(reader.winner(destination)?.commit == .init(writer: 1, sequence: 1))
                #expect(reader.winner(departure)?.commit == .init(writer: 2, sequence: 1))
                #expect(reader.winner(destination)?.time == 900)
                #expect(reader.winner(departure)?.time == 1000)
            }
        }
    }

    @Test func consolidationPreservesOriginalTimeAndTheUnreplacedMember() throws {
        let spain = try #require(Region(rawValue: "es"))
        let italy = try #require(Region(rawValue: "it"))
        let portugal = try #require(Region(rawValue: "pt"))
        var phone = try installed(1)
        var tablet = try installed(2)
        try phone.save([destination: .region(spain)], at: 900)
        try phone.save([destination: .region(italy), departure: window(12)], at: 1000)
        try phone.save([destination: .region(portugal)], at: 1100)
        try tablet.save([departure: window(14)], at: 1030)
        let separate = phone.pending
        phone = try copy(phone)
        phone.consolidate()
        phone = try copy(phone)
        try #require(separate.count == 4)
        try #require(phone.pending.count == 2)
        let start = try #require(phone.pending.first { $0.field == departure })
        let end = try #require(phone.pending.first { $0.field == destination })
        #expect(start.value == window(12))
        #expect(end.value == .region(portugal))
        #expect(start.commit == .init(writer: 1, sequence: 2))
        #expect(end.commit == .init(writer: 1, sequence: 3))
        #expect(start.time == 1000)
        #expect(end.time == 1100)

        // A broken combiner resets the time on every included field.
        var broken = try installed(1)
        try broken.save([departure: window(12), destination: .region(portugal)], at: 1100)
        try deliver(#require(tablet.pending.first), to: &broken)
        #expect(broken.winner(departure)?.value == window(12))

        // The tablet's correction can arrive between the two consolidated edits.
        let combinedOrders = orders(phone.pending + tablet.pending)
        try #require(combinedOrders.count == 6)
        let separateOrders = [separate + tablet.pending, tablet.pending + separate]
        for queue in separateOrders + combinedOrders {
            for var reader in try [phone, tablet, installed(3)] {
                for edit in queue {
                    try deliver(edit, to: &reader)
                }
                for snapshot in try [copy(reader), fresh(reader)] {
                    #expect(snapshot.staged.isEmpty)
                    #expect(snapshot.winner(destination) == end)
                    #expect(snapshot.winner(departure) == tablet.pending.first)
                    #expect(snapshot.winner(departure)?.time == 1030)
                    #expect(snapshot.winner(departure)?.value == window(14))
                }
            }
        }

        var missingDependency = end
        missingDependency.inherited = nil
        var control = try installed(2)
        try deliver(missingDependency, to: &control)
        #expect(control.winner(destination)?.value == .region(portugal))
        #expect(control.winner(departure)?.value == window(10))
        for queue in orders(separate) {
            var reader = try installed(2)
            for edit in queue {
                try deliver(edit, to: &reader)
            }
            #expect(reader.winner(departure) == start)
            #expect(reader.winner(destination) == end)
        }
        for queue in orders(phone.pending) {
            var partial = try installed(2)
            try deliver(queue[0], to: &partial)
            partial = try copy(partial)
            #expect(partial.missing == [.init(field: queue[1].field, commit: start.commit)])
            #expect(partial.winner(departure)?.value == window(10))
            #expect(partial.winner(destination)?.value == .region(.france))
            try deliver(queue[1], to: &partial)
            #expect(partial.missing.isEmpty)
            #expect(partial.winner(departure) == start)
            #expect(partial.winner(destination) == end)
            let restored = try fresh(partial)
            #expect(restored.winner(departure) == start)
            #expect(restored.winner(destination) == end)
        }
    }

    @Test func retainingConcurrentEditsSurvivesAllSixDeliveryOrdersAfterClockRollback() throws {
        var phone = try installed(1)
        var tablet = try installed(2)
        let spain = try #require(Region(rawValue: "es"))
        let portugal = try #require(Region(rawValue: "pt"))
        let italy = try #require(Region(rawValue: "it"))
        let a = try phone.save([destination: .region(spain)], at: 1610)
        let b = try tablet.save([destination: .region(portugal)], at: 1605)
        let c = try phone.save([destination: .region(italy)], at: 1600)
        let queues = orders(a + b + c)
        #expect(queues.count == 6)
        var losses = 0
        for queue in queues {
            var single = try installed(3)
            for edit in queue {
                try single.receive(edit)
                single.current[destination] = try [#require(single.winner(destination))]
            }
            if single.winner(destination)?.value != .region(portugal) {
                losses += 1
            }
            for var reader in try [phone, tablet, installed(3)] {
                for edit in queue {
                    try deliver(edit, to: &reader)
                }
                let restarted = try copy(reader)
                #expect(restarted.winner(destination) == b.first)
                #expect(restarted.winner(destination)?.value == .region(portugal))
                #expect(restarted.current[destination]?.count == 2)
                let latest = try fresh(restarted)
                #expect(latest.winner(destination) == b.first)
            }
        }
        // A then B (or B then A) loses B before C arrives. B then C (or C
        // then B) loses C's evidence of A, so a late A can win again.
        #expect(losses == 4)
        phone.consolidate()
        #expect(phone.pending == c)
        for queue in orders(phone.pending + b) {
            var reader = try installed(3)
            for edit in queue {
                try deliver(edit, to: &reader)
            }
            #expect(reader.winner(destination) == b.first)
        }
    }

    private func pair(_ reader: CloudSyncReplica) -> [Value?] {
        [reader.winner(departure)?.value, reader.winner(arrival)?.value]
    }

    private func both(_ day: Int) -> [Value?] {
        [window(day), window(day)]
    }

    @Test func onlyCompleteLinkedMovesBecomeVisible() throws {
        struct Delivery {
            let edit: Edit
            let expectedDay: Int
        }

        var phone = try installed(1)
        let first = try phone.save(preview(from: 10, to: 12), at: 900)
        let second = try phone.save(preview(from: 12, to: 14), at: 1000)
        try #require(first.map(\.field) == [departure, arrival])
        try #require(second.map(\.field) == [departure, arrival])
        phone = try copy(phone)
        phone.consolidate()
        phone = try copy(phone)
        try #require(phone.pending == second)
        for i in [0, 1] {
            let j = 1 - i
            let schedules: [[Delivery]] = [
                [
                    .init(edit: first[i], expectedDay: 10),
                    .init(edit: second[j], expectedDay: 10),
                    .init(edit: second[i], expectedDay: 14),
                    .init(edit: first[j], expectedDay: 14),
                ],
                [
                    .init(edit: first[i], expectedDay: 10),
                    .init(edit: second[i], expectedDay: 10),
                    .init(edit: second[j], expectedDay: 14),
                    .init(edit: first[j], expectedDay: 14),
                ],
                [
                    .init(edit: first[i], expectedDay: 10),
                    .init(edit: second[i], expectedDay: 10),
                    .init(edit: first[j], expectedDay: 12),
                    .init(edit: second[j], expectedDay: 14),
                ],
                [
                    .init(edit: first[i], expectedDay: 10),
                    .init(edit: first[j], expectedDay: 12),
                    .init(edit: second[i], expectedDay: 12),
                    .init(edit: second[j], expectedDay: 14),
                ],
                [
                    .init(edit: phone.pending[i], expectedDay: 10),
                    .init(edit: phone.pending[j], expectedDay: 14),
                ],
            ]
            for schedule in schedules {
                var tablet = try installed(2)
                for step in schedule {
                    try deliver(step.edit, to: &tablet)
                    #expect(pair(tablet) == both(step.expectedDay))
                    tablet = try copy(tablet)
                    #expect(pair(tablet) == both(step.expectedDay))
                }
                #expect(tablet.staged.isEmpty)
                let showsFirstMove = schedule.contains { $0.expectedDay == 12 }
                #expect(tablet.applications == (showsFirstMove ? 3 : 2))
                let latest = try fresh(tablet)
                #expect(pair(latest) == both(14))
                #expect(pair(phone) == pair(latest))
            }
        }
    }

    @Test func laterRegionDoesNotChangeTheEndpointGroup() throws {
        var phone = try installed(1)
        let move = try phone.save(preview(from: 10, to: 12), at: 900)
        let spain = try #require(Region(rawValue: "es"))
        let region = try phone.save([destination: .region(spain)], at: 1000)
        phone.consolidate()
        for queue in orders(phone.pending) {
            var tablet = try installed(2)
            for edit in queue {
                try deliver(edit, to: &tablet)
                #expect(pair(tablet) == both(10) || pair(tablet) == both(12))
            }
            for reader in try [copy(tablet), fresh(tablet)] {
                #expect(reader.winner(destination) == region.first)
                #expect(reader.winner(departure) == move.first)
                #expect(reader.winner(arrival) == move.last)
                #expect(pair(reader) == both(12))
            }
        }
    }

    @Test func simultaneousMovesUseOneTieBreakForAllMembers() throws {
        var phone = try installed(1)
        var tablet = try installed(2)
        let a = try phone.save(preview(from: 10, to: 12), at: 1200)
        let b = try tablet.save(preview(from: 10, to: 14), at: 1200)
        try #require(a.map(\.field) == [departure, arrival])
        try #require(b.map(\.field) == [departure, arrival])
        let spain = try #require(Region(rawValue: "es"))
        let region = try phone.save([destination: .region(spain)], at: 1210)
        // Independent per-edit ranks deliberately favor opposite authors.
        struct RankedEdit {
            let rank: Int
            let edit: Edit
        }
        let ranked = [
            RankedEdit(rank: 4, edit: a[0]),
            RankedEdit(rank: 1, edit: a[1]),
            RankedEdit(rank: 2, edit: b[0]),
            RankedEdit(rank: 3, edit: b[1]),
        ]
        let mixed = [departure, arrival].map { field in
            ranked.filter { $0.edit.field == field }.max { $0.rank < $1.rank }?.edit.value
        }
        #expect(mixed == [window(12), window(14)])
        let queues = orders(a + b)
        #expect(queues.count == 24)
        for queue in queues {
            for var reader in try [phone, tablet, installed(3)] {
                for edit in queue + region {
                    try deliver(edit, to: &reader)
                    #expect([both(10), both(12), both(14)].contains(pair(reader)))
                }
                for snapshot in try [copy(reader), fresh(reader)] {
                    #expect(snapshot.winner(departure) == b.first)
                    #expect(snapshot.winner(arrival) == b.last)
                    #expect(snapshot.winner(destination) == region.first)
                    #expect(pair(snapshot) == both(14))
                }
            }
        }
    }

    @Test func dateWindowHasOneRevision() throws {
        func range(_ start: Int, _ end: Int) throws -> Value {
            try .window(.init(earliest: march(start), latest: march(end)))
        }
        var phone = CloudSyncReplica(writer: 1)
        var tablet = CloudSyncReplica(writer: 2)
        let initial = try phone.save([departure: range(10, 14)], at: 800)
        try tablet.receive(#require(initial.first))
        let a = try phone.save([departure: range(11, 14)], at: 900)
        let b = try tablet.save([departure: range(10, 15)], at: 1000)
        let expected = try range(10, 15)
        for queue in orders(a + b) {
            for var reader in [phone, tablet, CloudSyncReplica(writer: 3)] {
                for edit in queue {
                    try deliver(edit, to: &reader)
                }
                let restored = try fresh(reader)
                #expect(restored.winner(departure)?.value == expected)
                #expect(restored.winner(departure) == b.first)
            }
        }
    }

    @Test func draftUsesItsOwnBaselineAndASavedReversionIsANewEdit() throws {
        let spain = try #require(Region(rawValue: "es"))
        let italy = try #require(Region(rawValue: "it"))
        var phone = try installed(1)
        var tablet = try installed(2)
        let baseline = try [
            destination: #require(phone.winner(destination)),
            departure: #require(phone.winner(departure)),
        ]
        var draft = baseline.mapValues(\.value)
        draft[destination] = .region(spain)
        draft[destination] = .region(.france)
        let remote = try tablet.save([departure: window(12)], at: 845)
        try phone.receive(#require(remote.first))
        let count = phone.applications
        for _ in 0 ..< 2 {
            let unchanged = try phone.save(draft: draft, relativeTo: baseline, at: 900)
            #expect(unchanged.isEmpty)
            #expect(phone.sequence == 0)
            #expect(phone.applications == count)
            #expect(phone.pending.isEmpty)
            #expect(phone.winner(departure) == remote.first)
        }

        draft[destination] = .region(spain)
        let chosen = try phone.save(draft: draft, relativeTo: baseline, at: 900)
        #expect(chosen.map(\.field) == [destination])
        #expect(phone.winner(departure) == remote.first)
        let repeated = try phone.save([destination: .region(spain)], at: 905)
        #expect(repeated.isEmpty)
        let intervening = try tablet.save([destination: .region(italy)], at: 1000)
        let reverted = try phone.save([destination: .region(.france)], at: 1100)
        #expect(phone.sequence == 2)
        #expect(reverted.first?.seen[1] == 1)
        phone.consolidate()
        #expect(phone.pending == reverted)
        for queue in orders(chosen + intervening + reverted) + orders(phone.pending + intervening) {
            for var reader in try [phone, tablet, installed(3)] {
                for edit in queue {
                    try deliver(edit, to: &reader)
                }
                let latest = try fresh(reader)
                #expect(latest.winner(destination) == reverted.first)
            }
        }
        let badge = Field(object: 3, column: 3)
        try phone.save([badge: .opaque(Data([1]))], at: 1110)
        let omitted = try phone.save([:], at: 1120)
        #expect(omitted.isEmpty)
        let cleared = try phone.save([badge: .clear], at: 1130)
        #expect(cleared.count == 1)
        let restored = try fresh(phone)
        #expect(restored.winner(badge)?.value == .clear)
    }

    @Test func aDraftCannotSettleANewerRevisionWithTheSameValue() throws {
        var phone = try installed(1)
        var tablet = try installed(2)
        let original = try #require(phone.winner(destination))
        let spain = try #require(Region(rawValue: "es"))
        let italy = try #require(Region(rawValue: "it"))
        let draft = [destination: Value.region(spain)]
        try tablet.save([destination: .region(italy)], at: 900)
        let restored = try #require(try tablet.save([destination: .region(.france)], at: 930).first)
        try deliver(restored, to: &phone)
        try #require(phone.winner(destination)?.value == original.value)
        let before = phone.applications
        #expect(throws: CloudSyncReplica.Failure.staleDraft) {
            try phone.save(draft: draft, relativeTo: [destination: original], at: 1000)
        }
        #expect(phone.winner(destination) == restored)
        #expect(phone.applications == before)
        #expect(phone.pending.isEmpty)
        #expect(phone.sequence == 0)
    }

    @Test func interruptedDeliveryAndRetryMatchTheThreeModelControls() throws {
        var phone = try copy(installed(1))
        var tablet = try installed(2)
        try phone.save(preview(from: 10, to: 12), at: 900)
        phone = try copy(phone)
        let sent = phone.upload()
        try #require(sent.edits.map(\.field) == [departure, arrival])
        var inbox = try copy(sent.edits)
        try #require(inbox == sent.edits)
        let early = [inbox[0].value, tablet.winner(arrival)?.value]
        #expect(early == [window(12), window(10)])

        // The phone still shows the move, but acknowledging the volatile inbox
        // leaves no queued transfer when the tablet restarts before staging it.
        var lost = phone
        lost.acknowledge(sent)
        inbox.removeAll()
        lost = try copy(lost)
        tablet = try copy(tablet)
        #expect(lost.pending.isEmpty && inbox.isEmpty)
        #expect(pair(lost) == both(12))
        #expect(tablet.staged.isEmpty)
        #expect(pair(tablet) == both(10))

        let retry = try copy(phone.upload())
        try #require(retry.edits == sent.edits)
        inbox = [sent.edits[0], retry.edits[0], sent.edits[1]]
        let before = tablet.applications
        try tablet.receive(inbox[0])
        #expect(pair(tablet) == both(10))
        try tablet.receive(inbox[2])
        #expect(pair(tablet) == both(12))
        tablet = try copy(tablet)
        // A receiver counting each complete match as a new effect would reuse
        // the saved arrival to publish again when the duplicate departure arrives.
        let brokenEffects = inbox.filter { edit in
            edit.field == departure && edit.commit == tablet.winner(arrival)?.commit
        }
        #expect(brokenEffects.count == 2)
        try tablet.receive(inbox[1])
        #expect(tablet.applications == before + 1)
        #expect(tablet.staged.isEmpty)
        phone = try copy(phone)
        phone.acknowledge(retry)
        phone = try copy(phone)
        #expect(phone.pending.isEmpty)
        #expect(pair(tablet) == pair(phone))
    }

    @Test func changedRetryCannotReplaceAStagedMoveOrRaiseItsRequiredVersion() throws {
        var phone = try installed(1)
        let move = try phone.save(preview(from: 10, to: 12), at: 900)
        let first = try #require(move.first { $0.field == departure })
        let sibling = try #require(move.first { $0.field == arrival })
        var tablet = try installed(2)
        try deliver(first, to: &tablet)
        tablet = try copy(tablet)
        let before = tablet.applications
        try #require(tablet.staged == [first])

        // A higher minimum takes the envelope-only path before value decoding.
        var changedDate = first
        changedDate.value = window(15)
        var changedMinimum = first
        changedMinimum.minimum = tablet.reader + 1
        for retry in [changedDate, changedMinimum] {
            let packet = try JSONEncoder().encode(retry)
            #expect(throws: CloudSyncReplica.Failure.reusedIdentity) {
                try tablet.receive(packet)
            }
            #expect(tablet.required == 6)
            #expect(tablet.incompatible.isEmpty)
            #expect(tablet.staged == [first])
            #expect(tablet.applications == before)
            #expect(pair(tablet) == both(10))
        }

        try deliver(sibling, to: &tablet)
        #expect(tablet.staged.isEmpty)
        #expect(tablet.applications == before + 1)
        #expect(pair(tablet) == both(12))
    }

    @Test func delayedReceiptRetiresOnlyTheProvenEditsInTheOriginalStore() throws {
        var phone = try installed(1)
        var tablet = try installed(2)
        try phone.save(preview(from: 10, to: 12), at: 900)
        let sent = try copy(phone.upload())
        let originalDeparture = try #require(sent.edits.first { $0.field == departure })
        for edit in sent.edits {
            try deliver(edit, to: &tablet)
        }
        let latest = try phone.save(preview(from: 12, to: 14), at: 1100)
        phone = try copy(phone)
        var consolidated = phone
        consolidated.consolidate()
        let retry = try copy(consolidated.upload())
        for edit in retry.edits {
            try deliver(edit, to: &tablet)
        }
        tablet = try copy(tablet)
        let count = tablet.applications
        for edit in sent.edits + retry.edits {
            try deliver(edit, to: &tablet)
        }
        #expect(tablet.applications == count)
        #expect(pair(tablet) == both(14))
        for var source in [phone, consolidated] {
            source.acknowledge(sent)
            source = try copy(source)
            #expect(source.pending == latest)
            source.acknowledge(retry)
            source = try copy(source)
            #expect(source.pending.isEmpty)
        }

        var replacement = CloudSyncReplica(writer: 1, store: 2)
        replacement.pending = sent.edits
        replacement.acknowledge(sent)
        #expect(replacement.pending == sent.edits)
        for scope in [
            CloudSyncReplica.Scope(account: 2, generation: 1),
            .init(account: 1, generation: 2),
        ] {
            // Hold the original revisions, writer and store fixed. Only the
            // account or generation should distinguish these two receipts.
            var other = try installed(1, scope: scope)
            let pending = try other.save(preview(from: 10, to: 12), at: 900)
            other.acknowledge(sent)
            #expect(other.pending == pending)
            #expect(throws: CloudSyncReplica.Failure.wrongScope) {
                try other.receive(originalDeparture)
            }
            #expect(other.staged.isEmpty)
        }
        // A superseded edit no longer has a retained payload to compare. Reject
        // the entire replay, even an altered minimum, without reviving that ID.
        var stale = originalDeparture
        stale.minimum = 8
        stale.value = window(15)
        let admission = try tablet.receive(JSONEncoder().encode(stale))
        #expect(admission == .obsolete)
        #expect(tablet.required == 6)
        #expect(pair(tablet) == both(14))
        var altered = try #require(latest.first { $0.field == departure })
        altered.value = window(15)
        #expect(throws: CloudSyncReplica.Failure.reusedIdentity) {
            try tablet.receive(altered)
        }
    }

    @Test func olderWriterCanPatchColorWithoutDecodingTheBadge() throws {
        let color = Field(object: 3, column: 1)
        let badge = Field(object: 3, column: 2)
        let bytes = Data([0, 255, 127, 128, 0])
        var newer = CloudSyncReplica(writer: 1)
        var older = CloudSyncReplica(writer: 2, reader: 6)
        let initial = try newer.save([color: .scalar(1), badge: .opaque(bytes)], at: 900)
        for edit in initial.reversed() {
            try deliver(edit, to: &older)
        }
        older = try copy(older)
        let patch = try older.save([color: .scalar(2)], at: 1000)
        #expect(older.pending.map(\.field) == [color])
        let original = try #require(initial.first { $0.field == badge })
        let latest = try fresh(older)
        #expect(latest.winner(badge) == original)
        for queue in orders(initial + patch) + orders([original] + patch) {
            for var reader in [newer, older, CloudSyncReplica(writer: 3)] {
                for edit in queue {
                    try deliver(edit, to: &reader)
                }
                let restarted = try copy(reader)
                #expect(restarted.winner(color) == patch.first)
                #expect(restarted.winner(badge) == original)
                #expect(restarted.winner(badge)?.value == .opaque(bytes))
            }
        }
    }

    @Test func incompatibleDeleteRaceRetainsBothInputsAndBlocksTheOldReader() throws {
        let newYork = Field(object: 3, column: 0)
        let bytes = Data([7, 0, 255])
        var old = CloudSyncReplica(writer: 1, reader: 6)
        var new = CloudSyncReplica(writer: 2)
        let start = try old.save([newYork: .scalar(1)], at: 800)
        try new.receive(#require(start.first))
        let tombstone = try old.save([newYork: .deleted], at: 1000)
        let changed = try new.save([newYork: .opaque(bytes)], at: 900, minimum: 7)
        let v7 = try #require(changed.first)
        let deletion = try #require(tombstone.first)
        for queue in orders(tombstone + changed) {
            for var reader in [old, new, CloudSyncReplica(writer: 3)] {
                for edit in queue {
                    try deliver(edit, to: &reader)
                }
                reader = try copy(reader)
                // Only the test oracle decodes the quarantined payload as v7.
                let held = try reader.incompatible.values.map { try JSONDecoder().decode(
                    Edit.self,
                    from: $0,
                ) }
                let evidence = (reader.current[newYork] ?? []) + reader.staged + held
                #expect(Set(evidence) == Set([v7, deletion]))
                #expect(reader.required == 7)
                if reader.reader == 6 {
                    #expect(reader.winner(newYork) == nil)
                    #expect(held == [v7])
                    #expect(throws: CloudSyncReplica.Failure.unavailable) {
                        try reader.save([newYork: .deleted], at: 1100)
                    }
                } else {
                    // Keep the unresolved behavior of the original experiment.
                    // This replica does not implement the later deletion policy.
                    #expect(reader.staged.count == 1)
                }
            }
        }
        var unseen = CloudSyncReplica(writer: 4, reader: 6)
        try unseen.save([destination: .region(.france)], at: 800)
        var payload = try #require(JSONSerialization
            .jsonObject(with: JSONEncoder().encode(v7)) as? [String: Any])
        payload["value"] = ["unknownV7Type": 42]
        let packet = try JSONSerialization.data(withJSONObject: payload)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(Edit.self, from: packet)
        }
        let decision = try unseen.receive(packet)
        #expect(decision == .incompatible)
        unseen = try copy(unseen)
        #expect(unseen.winner(destination) == nil)
        let repeated = try unseen.receive(packet)
        #expect(repeated == .duplicate)
        #expect(throws: CloudSyncReplica.Failure.reusedIdentity) {
            try unseen.receive(JSONEncoder().encode(v7))
        }
        var downgraded = v7
        downgraded.minimum = 6
        #expect(throws: CloudSyncReplica.Failure.reusedIdentity) {
            try unseen.receive(downgraded)
        }
        #expect(Array(unseen.incompatible.values) == [packet])
        #expect(unseen.staged.isEmpty)
    }

    @Test func lateDeleteIsBoundToTheOldIdentity() throws {
        let original = Field(object: 3, column: 0)
        let replacement = Field(object: 4, column: 0)
        var phone = CloudSyncReplica(writer: 1)
        let initial = try phone.save([original: .scalar(1)], at: 800)
        let deletion = try phone.save([original: .deleted], at: 900)
        let recreated = try phone.save([replacement: .scalar(1)], at: 1000)
        phone.consolidate()
        for queue in orders(initial + deletion + recreated) + orders(phone.pending) {
            var reader = CloudSyncReplica(writer: 2)
            for edit in queue + deletion + initial {
                try deliver(edit, to: &reader)
            }
            for snapshot in try [copy(reader), fresh(reader)] {
                #expect(snapshot.winner(original) == deletion.first)
                #expect(snapshot.winner(replacement) == recreated.first)
            }
        }
    }

    @Test func individuallyValidDatesCanProduceAnInvalidStay() throws {
        let start = Field.arrival(1)
        var phone = CloudSyncReplica(writer: 1)
        var tablet = CloudSyncReplica(writer: 2)
        let seed = try phone.save([start: window(1), departure: window(10)], at: 800)
        for edit in seed {
            try tablet.receive(edit)
        }
        let late = try phone.save([start: window(9)], at: 900)
        let early = try tablet.save([departure: window(8)], at: 1000)
        let unrelated = try phone.save([.region(2): .region(.ontario)], at: 1100)
        try #require(late.map(\.field) == [start])
        try #require(early.map(\.field) == [departure])
        for queue in orders(late + early) {
            var reader = CloudSyncReplica(writer: 3)
            for edit in seed + queue {
                try deliver(edit, to: &reader)
            }
            reader = try copy(reader)
            #expect(reader.staged == [queue[1]])
            let expected = queue[0].field == start ? [window(9), window(10)] : [
                window(1),
                window(8),
            ]
            #expect(reader.winner(start)?.value == expected[0])
            #expect(reader.winner(departure)?.value == expected[1])
            try deliver(#require(unrelated.first), to: &reader)
            #expect(reader.winner(.region(2)) == unrelated.first)
            #expect(reader.staged == [queue[1]])
        }
    }

    @Test func localCorrectionRechecksStagedDatesWithoutAnotherDelivery() throws {
        let start = Field.arrival(1)
        var phone = CloudSyncReplica(writer: 1)
        var tablet = CloudSyncReplica(writer: 2)
        let seed = try phone.save([start: window(1), departure: window(10)], at: 800)
        for edit in seed {
            try tablet.receive(edit)
        }
        let late = try #require(try phone.save([start: window(9)], at: 900).first)
        let early = try #require(try tablet.save([departure: window(8)], at: 1000).first)
        try deliver(early, to: &phone)
        try deliver(late, to: &tablet)
        try #require(phone.staged == [early])
        try #require(tablet.staged == [late])

        // The phone already has the tablet's departure. Its own correction
        // must unblock that edit even if the phone receives nothing else.
        phone = try copy(phone)
        let correction = try #require(try phone.save([start: window(5)], at: 1100).first)
        try deliver(correction, to: &tablet)
        for reader in try [copy(phone), copy(tablet)] {
            #expect(reader.staged.isEmpty)
            #expect(reader.winner(start) == correction)
            #expect(reader.winner(departure) == early)
        }
        let applied = phone.applications
        try deliver(early, to: &phone)
        #expect(phone.applications == applied)
        #expect(phone.winner(departure) == early)
    }

    @Test func aValidMoveCanDependOnAnEndpointThatWasLaterReplaced() throws {
        let firstArrival = Field.arrival(1)
        let lastDeparture = Field.departure(2)
        var seed = CloudSyncReplica(writer: 0)
        let initial = try seed.save([
            firstArrival: window(1),
            departure: window(10),
            arrival: window(10),
            lastDeparture: window(20),
        ], at: 800)
        var phone = CloudSyncReplica(writer: 1)
        var tablet = CloudSyncReplica(writer: 2)
        for edit in initial {
            try phone.receive(edit)
            try tablet.receive(edit)
        }
        try phone.save([lastDeparture: window(24)], at: 900)
        try phone.save(preview(from: 10, to: 22, ending: 24), at: 1000)
        try phone.save([firstArrival: window(21), lastDeparture: window(25)], at: 1100)
        let separate = phone.pending
        phone.consolidate()
        #expect(phone.pending.count == 4)

        // Membership alone strands both commits. The linked move would give
        // 22–20 on stay 2. The outer endpoints alone would give 21–10 on stay 1.
        var blocked = tablet
        for var edit in phone.pending {
            edit.inherited = nil
            try deliver(edit, to: &blocked)
        }
        blocked = try copy(blocked)
        #expect(blocked.staged.count == 4)
        #expect(blocked.missing.isEmpty)
        #expect(pair(blocked) == both(10))
        #expect(blocked.applications == 1)

        for queue in [separate] + orders(phone.pending) {
            var reader = tablet
            for edit in queue {
                try deliver(edit, to: &reader)
                reader = try copy(reader)
                #expect(pair(reader) == both(10) || pair(reader) == both(22))
            }
            for snapshot in try [reader, fresh(reader)] {
                #expect(snapshot.staged.isEmpty)
                #expect(snapshot.winner(firstArrival)?.value == window(21))
                #expect(pair(snapshot) == both(22))
                #expect(snapshot.winner(lastDeparture)?.value == window(25))
            }
        }
    }

    // MARK: - Counterexamples to the phase 01 candidate

    /// These traces reject the replica's grouping rule. The stalled results
    /// characterize that experiment, never the behavior Where should adopt.
    @Test func separateDeliveryCanStrandAValidStayAfterClockRollback() throws {
        let start = Field.arrival(1)
        var origin = CloudSyncReplica(writer: 0)
        let seed = try origin.save([start: window(1), departure: window(10)], at: 0)
        var phone = CloudSyncReplica(writer: 1)
        var tablet = CloudSyncReplica(writer: 2)
        var reader = CloudSyncReplica(writer: 3)
        for edit in seed {
            try phone.receive(edit)
            try tablet.receive(edit)
            try reader.receive(edit)
        }
        let short = try phone.save([departure: window(5)], at: 900)
        let final = try phone.save([start: window(2), departure: window(3)], at: 930)
        let first = try tablet.save([start: window(4)], at: 1000)
        let replacement = try tablet.save([start: window(8)], at: 800)

        // The 08:00 edit supersedes 10:00 by observation. The phone's
        // independent 09:30 arrival then wins by time.
        phone.consolidate()
        tablet.consolidate()
        let combined = orders(phone.pending + tablet.pending)
        try #require(combined.count == 6)
        for queue in combined {
            var latest = reader
            for edit in queue {
                try deliver(edit, to: &latest)
            }
            latest = try copy(latest)
            #expect(latest.staged.isEmpty)
            #expect(latest.winner(start)?.value == window(2))
            #expect(latest.winner(departure)?.value == window(3))
        }

        // Starting at 4–5, one group alone gives 8–5 and the other 4–3.
        for edit in short + first + replacement + final {
            try deliver(edit, to: &reader)
        }
        reader = try copy(reader)
        #expect(reader.missing.isEmpty)
        #expect(reader.staged == replacement + final)
        #expect(reader.winner(start)?.value == window(4))
        #expect(reader.winner(departure)?.value == window(5))
    }

    @Test func twoIndependentRepairsCanStrandFourDatesEvenWithOrderedClocks() throws {
        let firstArrival = Field.arrival(1)
        let lastDeparture = Field.departure(2)
        var origin = CloudSyncReplica(writer: 0)
        let seed = try origin.save([
            firstArrival: window(1),
            departure: window(10),
            arrival: window(10),
            lastDeparture: window(20),
        ], at: 800)
        var phone = CloudSyncReplica(writer: 1)
        var tablet = CloudSyncReplica(writer: 2)
        for edit in seed {
            try phone.receive(edit)
            try tablet.receive(edit)
        }
        // These stays can have a gap. Neither author requests a linked move.
        try tablet.save([departure: window(7), arrival: window(16)], at: 900)
        try phone.save([firstArrival: window(8), lastDeparture: window(15)], at: 1000)
        try phone.save([departure: window(9)], at: 1100)
        try phone.save([arrival: window(11)], at: 1200)
        for edit in tablet.pending {
            try deliver(edit, to: &phone)
        }
        #expect(phone.staged.isEmpty)
        #expect(phone.winner(firstArrival)?.value == window(8))
        #expect(pair(phone) == [window(9), window(11)])
        #expect(phone.winner(lastDeparture)?.value == window(15))

        // Each inner date brings in the outer pair but misses the other repair.
        // Every group the tablet tries reverses at least one stay.
        let queues = orders(phone.pending)
        try #require(queues.count == 24)
        for queue in queues {
            var reader = tablet
            for edit in queue {
                try deliver(edit, to: &reader)
            }
            reader = try copy(reader)
            #expect(reader.missing.isEmpty)
            #expect(reader.staged == queue)
            #expect(reader.winner(firstArrival)?.value == window(1))
            #expect(pair(reader) == [window(7), window(16)])
            #expect(reader.winner(lastDeparture)?.value == window(20))
        }
    }
}
