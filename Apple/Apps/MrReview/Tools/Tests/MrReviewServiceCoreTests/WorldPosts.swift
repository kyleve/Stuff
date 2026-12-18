import Foundation
import MrReviewAPI
import MrReviewDocuments
import Testing

/// Observations come from the saved checkout and from the same snapshots the
/// reader publishes. Inspecting an observation must never cause another pull.
@MainActor
final class WorldPosts {
    private let trace: WorldRecording
    private let checkout: URL
    private var labels = [String: WorldRecording.Alias]()
    private var drafts = [String: Int]()
    private var versions = [String: Int]()
    private var acknowledged = Set<Int>()
    private var seen = [WorldRecording.Device: Set<Int>]()

    init(_ world: ReviewTestWorld, sends: [DiscussionMutation]) throws {
        trace = world.trace
        checkout = world.repository.checkout
        for send in sends {
            guard case let .post(_, _, _, draft, version, _, _) = send.action else {
                throw WorldActivity.Failure.unexpectedWork
            }
            let draftLabel = drafts[draft] ?? drafts.count + 1
            let versionLabel = versions[version] ?? versions.count + 1
            drafts[draft] = draftLabel
            versions[version] = versionLabel
            labels[send.id] = trace.label(
                "post-" + send.id,
                draft: draftLabel,
                version: versionLabel,
            )
        }
        world.phone.posts = self
        world.mac.posts = self
    }

    func alias(_ send: DiscussionMutation) throws -> WorldRecording.Alias {
        try #require(labels[send.id])
    }

    func acknowledged(_ send: DiscussionMutation, receipt: DiscussionReceipt) throws {
        let label = try alias(send)
        let discussion = try PlanLibrary(root: checkout).discussion(series: Fixture.series)
        let saved = discussion.threads.flatMap(\.events)
        let record = try #require(discussion.threads.first { $0.id == receipt.recordID })
        let event = try #require(record.events.first { $0.id == receipt.eventID })
        #expect(event.action == send.action)
        #expect(send.id == event.id || receipt.replayed)
        #expect(labels[event.id]?.version == label.version)
        try acknowledged.insert(#require(label.version))
        for version in acknowledged.sorted() {
            let copies = count(version, in: saved)
            trace.expect(
                .mini,
                .saved,
                actual: copies,
                expected: 1,
                operation: .comment,
                alias: labels[event.id]?.version == version ? label : labelForVersion(version),
            )
        }
    }

    private func labelForVersion(_ version: Int) -> WorldRecording.Alias? {
        labels.values.filter { $0.version == version }.min { $0.operation < $1.operation }
    }

    private func count(_ version: Int, in events: [DiscussionEvent]) -> Int {
        // A duplicate could carry an operation ID that no device sent.
        events.count { event in
            guard case let .post(_, _, _, _, id, _, _) = event.action else { return false }
            return versions[id] == version
        }
    }

    func published(_ events: [DiscussionEvent], on device: WorldRecording.Device) {
        for version in versions.values.sorted() {
            let copies = count(version, in: events)
            // A read already in flight may still precede a save. Once this
            // reader displays a post in this scenario it cannot disappear.
            if copies > 0 {
                seen[device, default: []].insert(version)
            }
            guard seen[device]?.contains(version) == true else { continue }
            let label = labelForVersion(version)
            if copies != 1 {
                trace.expect(
                    device,
                    .visible,
                    actual: copies,
                    expected: 1,
                    operation: .comment,
                    alias: label,
                )
            } else {
                trace.measure(device, .visible, value: copies, operation: .comment, alias: label)
            }
        }
    }

    func verify() {
        let expected = Set(versions.values)
        #expect(!expected.isEmpty)
        #expect(acknowledged == expected)
        for device in [WorldRecording.Device.phone, .mac] {
            #expect(seen[device] == expected)
        }
    }
}
