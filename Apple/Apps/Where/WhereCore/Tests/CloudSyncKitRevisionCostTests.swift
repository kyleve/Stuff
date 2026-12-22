import Foundation
import RegionKit
import Testing
@testable import WhereCore

struct CloudSyncKitRevisionCostTests {
    private typealias Field = CloudSyncReplica.Field
    private typealias Value = CloudSyncReplica.Value

    // Fixed-width decimal IDs, UTC seconds and scalars leave sequence numbers free to grow.
    private let target = Field(object: 100_000, column: 1000)
    private let epoch = 1_800_000_000
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return encoder
    }()

    @Test func acknowledgedEditsRetainOnlyTheLastRevision() throws {
        var replica = CloudSyncReplica(writer: 1)
        for i in 0 ..< 100 {
            try replica.save([target: .scalar(10 + i % 2)], at: epoch + i)
            replica.acknowledge(replica.upload())
        }
        #expect(replica.pending.isEmpty)
        #expect(replica.current[target]?.map(\.time) == [epoch + 99])
        #expect(replica.winner(target)?.seen.count == 1)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["CLOUD_SYNC_BENCHMARK"] == "1"))
    func measureRevisionCosts() throws {
        let process = ProcessInfo.processInfo
        #if DEBUG
            let build = "Debug"
        #else
            let build = "non-Debug"
        #endif
        try emit([
            "build": build,
            "model": process.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? "unknown",
            "os": process.operatingSystemVersionString,
            "seed": "fixed-\(epoch)",
        ])
        try acknowledged("repeat", checkpoints: [1, 100, 10000, 100_000]) { _ in target }
        try repeatedStay()
        try acknowledged("distinct", checkpoints: [100_000]) {
            Field(object: target.object + $0, column: target.column)
        }
        for width in [3, 1000] {
            // Seed fields separately so a wider object does not imply a wider commit.
            try acknowledged("width", checkpoints: [width]) {
                Field(object: target.object, column: target.column + $0)
            }
        }
        for count in [1, 2, 8] {
            try concurrentWriters(count)
        }
        for objects in [1, 10000] {
            try offline(objects: objects)
        }
    }

    private func repeatedStay() throws {
        func window(_ day: Int) -> Value {
            .window(.init(exact: CalendarDay(year: 2026, month: 3, day: day)))
        }
        let date = Field.departure(target.object)
        var replica = CloudSyncReplica(writer: 1)
        try replica.save([
            .region(target.object): .region(.france),
            .arrival(target.object): window(1),
            date: window(10),
        ], at: epoch - 1)
        replica.acknowledge(replica.upload())
        var uploaded = 0
        var i = 0
        for count in [1, 100, 10000, 100_000] {
            while i < count {
                let sent = try replica.save([date: window(11 + i % 2)], at: epoch + i)
                uploaded += try encoder.encode(sent).count
                replica.acknowledge(replica.upload())
                i += 1
            }
            #expect(replica.pending.isEmpty)
            #expect(replica.winner(date)?.inherited?.count == 2)
            try report(
                "stay-\(count)",
                replica,
                versions: 3,
                uploaded: uploaded,
                field: date,
                change: window(14),
            )
        }
    }

    private func acknowledged(
        _ workload: String,
        checkpoints: [Int],
        field: (Int) -> Field,
    ) throws {
        var replica = CloudSyncReplica(writer: 1)
        var uploaded = 0
        var i = 0
        for count in checkpoints {
            while i < count {
                let sent = try replica.save([field(i): .scalar(10 + i % 2)], at: epoch + i)
                uploaded += try encoder.encode(sent).count
                replica.acknowledge(replica.upload())
                i += 1
            }
            #expect(replica.pending.isEmpty)
            let fields = field(0) == field(count - 1) ? 1 : count
            try report("\(workload)-\(count)", replica, versions: fields, uploaded: uploaded)
        }
    }

    private func concurrentWriters(_ count: Int) throws {
        var writers = (1 ... count).map { CloudSyncReplica(writer: $0) }
        var reader = CloudSyncReplica(writer: 9)
        var uploaded = 0
        var merges = [Duration]()
        for i in 0 ..< 10000 {
            let writer = i % count
            // Alternate per writer. Global alternation would make even writer counts no-op.
            let value = Value.scalar(10 + 2 * writer + (i / count) % 2)
            let sent = try writers[writer].save([target: value], at: epoch + i)
            let edit = try #require(sent.first)
            uploaded += try encoder.encode(sent).count
            writers[writer].acknowledge(writers[writer].upload())
            let start = ContinuousClock.now
            try reader.receive(edit)
            if i >= 9900 {
                merges.append(start.duration(to: .now))
            }
        }
        #expect(reader.winner(target)?.time == epoch + 9999)
        try report(
            "writers-\(count)",
            reader,
            versions: count,
            uploaded: uploaded,
            merge: Timing(merges),
        )
    }

    private func offline(objects: Int) throws {
        var replica = CloudSyncReplica(writer: 1)
        let name = "offline-\(objects)"
        for i in 0 ..< 10000 {
            let field = Field(object: target.object + i % objects, column: target.column)
            try replica.save([field: .scalar(10 + i % 2)], at: epoch + i)
        }
        #expect(replica.pending.count == 10000)
        try report("\(name)-before", replica, versions: objects, uploaded: 0)
        replica.consolidate()
        #expect(replica.pending.count == objects)
        try report("\(name)-combined", replica, versions: objects, uploaded: 0)

        // Lose the first acknowledgement. The same upload must survive a restart.
        let sent = replica.upload()
        let first = try encoder.encode(sent.edits)
        replica = try JSONDecoder().decode(CloudSyncReplica.self, from: encoder.encode(replica))
        let retry = try encoder.encode(replica.pending)
        #expect(first == retry)
        let uploaded = first.count + retry.count
        try report("\(name)-retry", replica, versions: objects, uploaded: uploaded)
        replica.acknowledge(sent)
        #expect(replica.pending.isEmpty)
        try report("\(name)-drained", replica, versions: objects, uploaded: uploaded)
    }

    private struct Row: Encodable {
        let workload: String
        let versions, pendingCount, uploadedBytes, plainBytes, replicaBytes: Int
        let valueBytes, groupBytes, revisionBytes, pendingBytes, bookkeepingBytes: Int
        let tombstoneBytes = 0 // Only live scalars in these workloads.
        let processPeakRSSBytes: Int?
        let lookup, save, plainLookup, plainSave: Timing
        let merge: Timing?
    }

    private func report(
        _ workload: String,
        _ replica: CloudSyncReplica,
        versions: Int,
        uploaded: Int,
        merge: Timing? = nil,
        field: Field? = nil,
        change: Value = .scalar(99),
    ) throws {
        let target = field ?? target
        var usage = rusage()
        let peak = getrusage(RUSAGE_SELF, &usage) == 0 ? usage.ru_maxrss : nil
        var values = 0, groups = 0, revisions = 0, retained = 0
        for candidates in replica.current.values {
            for edit in candidates {
                retained += 1
                values += try encoder.encode(edit.value).count
                groups += try encoder.encode(edit.members).count
                if let inherited = edit.inherited {
                    groups += try encoder.encode(inherited).count
                }
                revisions += try encoder.encode(edit).count
            }
        }
        #expect(retained == versions)
        // Partition the actual replica encoding. Field keys, framing, empty containers
        // and replica-wide state remain in bookkeeping. An upload is a separate metric.
        let pending = try replica.pending.isEmpty ? 0 : encoder.encode(replica.pending).count
        let total = try encoder.encode(replica).count
        let overhead = total - revisions - pending
        #expect(overhead >= 0)
        let baseline = replica.current.compactMapValues { $0.max { $0.time < $1.time }?.value }
        let expected = try #require(baseline[target])
        let changes = [target: change]
        var lookups = [Duration](), saves = [Duration]()
        var plainLookups = [Duration](), plainSaves = [Duration]()
        for _ in 0 ..< 100 {
            // Detach shared buffers before starting the clock. Every save sees the same
            // checkpoint, including the unacknowledged queue in the offline runs.
            var sample = replica
            sample.current.reserveCapacity(replica.current.count)
            sample.pending.reserveCapacity(replica.pending.count)
            var plain = baseline
            plain.reserveCapacity(baseline.count)

            var start = ContinuousClock.now
            let actual = sample.winner(target)?.value
            lookups.append(start.duration(to: .now))
            start = .now
            let original = plain[target]
            plainLookups.append(start.duration(to: .now))
            start = .now
            let edits = try sample.save(changes, at: epoch + 100_000)
            saves.append(start.duration(to: .now))
            start = .now
            plain[target] = change
            plainSaves.append(start.duration(to: .now))
            #expect(actual == expected)
            #expect(original == expected)
            #expect(edits.first?.value == plain[target])
        }
        try emit(Row(
            workload: workload,
            versions: retained,
            pendingCount: replica.pending.count,
            uploadedBytes: uploaded,
            plainBytes: encoder.encode(baseline).count,
            replicaBytes: total,
            valueBytes: values,
            groupBytes: groups,
            revisionBytes: revisions - values - groups,
            pendingBytes: pending,
            bookkeepingBytes: overhead,
            processPeakRSSBytes: peak,
            lookup: Timing(lookups),
            save: Timing(saves),
            plainLookup: Timing(plainLookups),
            plainSave: Timing(plainSaves),
            merge: merge,
        ))
    }

    private struct Timing: Encodable {
        let medianMS, p95MS: Double

        init(_ samples: [Duration]) {
            precondition(samples.count == 100)
            let sorted = samples.map {
                Double($0.components.seconds) * 1000 + Double($0.components.attoseconds) / 1e15
            }.sorted()
            medianMS = (sorted[49] + sorted[50]) / 2
            p95MS = sorted[94]
        }
    }

    private func emit(_ report: some Encodable) throws {
        let line = try String(decoding: encoder.encode(report), as: UTF8.self)
        print("CLOUD_SYNC_COST \(line)")
    }
}
