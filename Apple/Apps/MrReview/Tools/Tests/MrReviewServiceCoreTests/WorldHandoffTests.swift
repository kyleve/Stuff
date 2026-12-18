import Foundation
import MrReviewAPI
@testable import MrReviewCore
import Testing

@MainActor
struct ReviewTestWorldTestsHandoff {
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
                let receipt = try #require(box.receipts[send.id])
                #expect(receipt.replayed == (send == shared))
                #expect(receipt.eventID == (send == shared ? first.id : independent.id))
                #expect(box.pending.isEmpty)
                #expect(phone.session.outbox(id).pending == [first])
                let count = try world.saved().count
                #expect(count == (send == shared ? 1 : 2))
            }

            try await recover(world)
            let receipt = try #require(phone.session.outbox(id).receipts[first.id])
            #expect(receipt.recordID == mac.session.outbox(id).receipts[shared.id]?.recordID)
            #expect(receipt.recordID != mac.session.outbox(id).receipts[independent.id]?.recordID)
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
        #expect(world.phone.session.outbox(world.planID).pending == [send])
        #expect(try world.saved().map(\.id) == [send.id])
        #expect(world.mac.discussion?.threads.count == 1)
    }

    private func recover(_ world: ReviewTestWorld) async throws {
        try await world.phone.advance(to: .poll)
        try await world.settle()
        try await world.phone.resumeChangeHints()
        try await world.settle()
        #expect(world.phone.session.outbox(world.planID).pending.isEmpty)
    }
}
