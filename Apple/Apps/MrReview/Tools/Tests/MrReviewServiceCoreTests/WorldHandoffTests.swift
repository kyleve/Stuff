import Foundation
import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Testing

@MainActor
struct ReviewTestWorldTestsHandoff {
    @Test func lostPostReceiptSurvivesRetiringThePullBinding() async throws {
        try await ReviewTestWorld.run(catalog: true) { world in
            let id = world.planID
            let phone = world.phone.session
            let mini = world.mini
            _ = try await mini.perform(.catalog(.plan(
                .register,
                Fixture.repository,
                Fixture.series,
                nil,
            )))
            let review = try await phone.pullReview(Fixture.id)
            let binding = try #require(await mini.state.pulls?.bindingIDs[Fixture.series])
            let association = PullAssociation(
                id: Fixture.id,
                registration: review.repository.registration,
                comparison: review.diff.id,
                binding: binding,
                series: Fixture.series,
                checksum: nil,
                revision: nil,
            )
            let original = try await world.post("Check this change")
            let send = DiscussionMutation(action: original.action, association: association)
            try await world.settle()
            try await loseReply(world, send)
            _ = try await mini.perform(.catalog(.plan(
                .retire,
                Fixture.repository,
                Fixture.series,
                nil,
            )))
            try await recover(world)
            let receipt = try #require(phone.outbox(id).receipt(for: send.id))
            #expect(receipt.replayed && receipt.eventID == send.id)

            guard case let .post(anchor, _, handler, draft, version, _, _) = send.action else {
                Issue.record("Expected a plan post")
                return
            }
            let changed = DiscussionMutation(
                id: send.id,
                action: .post(
                    anchor: anchor,
                    body: "Different text",
                    handler: handler,
                    draftID: draft,
                    versionID: version,
                ),
                association: association,
            )
            let fresh = try await world.post("New comment")
            let transport = try #require(phone.grant).transport
            for rejected in [
                changed,
                DiscussionMutation(action: fresh.action, association: association),
            ] {
                await #expect(throws: DiscussionError.self) {
                    try await transport.send(reviewID: id, mutation: rejected)
                }
            }
            #expect(try world.saved().map(\.id) == [send.id])
        }
    }

    /// Both machines use their own operation IDs. Only the identity of the
    /// shared version determines whether a second durable post is appropriate.
    @Test func sharedVersionAndIndependentCopy() async throws {
        try await ReviewTestWorld.run(.interleaved) { world in
            let first = try await world.post("Use SwiftData")
            let shared = DiscussionMutation(action: first.action)
            let independent = try await world.post("Use SwiftData")
            let sends = [first, shared, independent]
            let posts = try WorldPosts(world, sends: sends)
            let id = world.planID
            let mac = world.mac
            let phone = world.phone
            try await loseReply(world, first)

            // The phone's send is outstanding throughout the laptop edits.
            for send in [shared, independent] {
                try world.trace.decide(.mac, .check, operation: .comment, alias: posts.alias(send))
                try await mac.session.submit(send, reviewID: id)
                try await world.settle()
                let box = mac.session.outbox(id)
                let receipt = try #require(box.receipt(for: send.id))
                #expect(receipt.replayed == (send == shared))
                #expect(receipt.eventID == (send == shared ? first.id : independent.id))
                #expect(box.sends.isEmpty)
                #expect(phone.session.outbox(id).sends.map(\.mutation) == [first])
                let count = try world.saved().count
                #expect(count == (send == shared ? 1 : 2))
            }

            try await recover(world)
            let receipt = try #require(phone.session.outbox(id).receipt(for: first.id))
            #expect(receipt.recordID == mac.session.outbox(id).receipt(for: shared.id)?.recordID)
            #expect(receipt.recordID != mac.session.outbox(id).receipt(for: independent.id)?
                .recordID)
            #expect(try world.saved().map(\.id).sorted() == [first.id, independent.id].sorted())
            for device in [phone, mac] {
                #expect(device.discussion?.threads.count == 2)
            }
            posts.verify()
        }
    }

    @Test func oneCopyThroughoutRetry() async throws {
        try await ReviewTestWorld.run(.duplicate) { world in
            let send = try await world.post("Keep the latest reply")
            let posts = try WorldPosts(world, sends: [send])
            try await loseReply(world, send)
            try await recover(world)
            let snapshot = try #require(world.mac.discussion)
            world.mac.publish(snapshot, duplicate: world.trace.injectDuplicate())
            let published = try #require(world.mac.discussion).threads.flatMap(\.events)
            #expect(published.count == 1)
            world.trace.expect(
                .mac,
                .visible,
                actual: published.count,
                expected: 1,
                operation: .comment,
                alias: try posts.alias(send),
            )
            posts.verify()
        }
    }

    private func loseReply(_ world: ReviewTestWorld, _ send: DiscussionMutation) async throws {
        try await world.offlineSend(send)
        try world.phone.interrupt(send, with: .loseReply)
        try await world.phone.reconnectThroughFirstSignal()
        try await world.settle()
        #expect(world.phone.consumedFault)
        #expect(world.phone.session.outbox(world.planID).sends.map(\.mutation) == [send])
        #expect(try world.saved().map(\.id) == [send.id])
        #expect(world.mac.discussion?.threads.count == 1)
    }

    private func recover(_ world: ReviewTestWorld) async throws {
        try await world.phone.advance(to: .poll)
        try await world.settle()
        try await world.phone.resumeChangeHints()
        try await world.settle()
        #expect(world.phone.session.outbox(world.planID).sends.isEmpty)
    }
}
