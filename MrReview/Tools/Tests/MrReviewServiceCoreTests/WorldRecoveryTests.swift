import Foundation
import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Testing

@MainActor
struct ReviewTestWorldTestsRecovery {
    @Test(arguments: [true, false])
    func shortenedDraftRetiresOnlyItsRefusedAncestorsAcrossRelaunch(withSibling: Bool) async throws {
        try await ReviewTestWorld.run { world in
            let id = world.planID
            let draftID = UUID().uuidString.lowercased()
            func edit(_ text: String, after parent: ReviewDraft?) -> ReviewDraft {
                ReviewDraft(
                    draftID: draftID,
                    versionID: UUID().uuidString.lowercased(),
                    parentVersionID: parent?.versionID,
                    payload: Data(text.utf8),
                )
            }
            let root = edit("Shared", after: nil)
            try await world.mac.session.saveDraft(root, reviewID: id)
            try await world.settle()
            let phone = world.phone
            try await phone.goOffline()
            let refused = edit(String(repeating: "a", count: 1024 * 1024 + 1), after: root)
            let shorter = edit("Shorter", after: refused)
            let sibling = edit("Laptop edit", after: root)
            try await phone.session.saveDraft(refused, reviewID: id)
            try await phone.session.saveDraft(shorter, reviewID: id)
            try await world.waitForOfflineAttempt()
            if withSibling {
                try await world.mac.session.saveDraft(sibling, reviewID: id)
                try await world.settle()
            }
            try await phone.reconnectThroughFirstSignal()
            try await phone.resumeChangeHints()
            try await world.settle()
            let expected = Set(withSibling ? [shorter, sibling] : [shorter])
            #expect(Set(phone.session.outbox(id).drafts) == expected)
            #expect(phone.session.outbox(id).changes.isEmpty)
            #expect(phone.session.outbox(id).syncIssue == nil)
            try await phone.advance(to: .poll)
            try await world.settle()
            try await world.relaunchPhone()
            for device in [world.mac, world.phone] {
                let box = device.session.outbox(id)
                #expect(Set(box.drafts) == expected)
                #expect(box.changes.isEmpty && box.syncIssue == nil)
            }
        }
    }

    @Test func offlineRelaunchResumesWithoutDisturbingLaptop() async throws {
        try await ReviewTestWorld.run { world in
            let post = try await world.post("After relaunch")
            let other = world.mac.session
            let posts = try WorldPosts(world, sends: [post])
            let pairing = try #require(world.phone.session.grant?.pairing)
            try await world.offlineSend(post)
            try await world.relaunchPhone()
            #expect(world.mac.session === other)
            #expect(world.phone.session.grant?.pairing.generation == pairing.generation)
            #expect(world.phone.session.outbox(world.planID).pending.isEmpty)
            #expect(try world.saved().map(\.id) == [post.id])
            posts.verify()
        }
    }

    @Test func restartPersistsTheAcknowledgedPost() async throws {
        try await ReviewTestWorld.run { world in
            let post = try await world.post("Persisted")
            let id = world.planID
            let posts = try WorldPosts(world, sends: [post])
            try await world.phone.session.submit(post, reviewID: id)
            try await world.settle()
            let receipt = try #require(world.phone.session.outbox(id).receipts[post.id])
            try await world.restartMini()
            let discussion = try await world.mac.session.discussion(id)
            #expect(discussion.threads.map(\.id) == [receipt.recordID])
            #expect(try world.saved().map(\.id) == [receipt.eventID])
            let retry = try await #require(world.phone.session.grant).transport.send(
                reviewID: id,
                mutation: post,
            )
            #expect(retry.replayed && retry.recordID == receipt.recordID)
            posts.verify()
        }
    }

    @Test func resetRejectsRetiredWritesAndKeepsPairings() async throws {
        try await ReviewTestWorld.run { world in
            let stale = try await world.post("From the retired store")
            let retired = try #require(world.phone.session.grant)
            let id = world.planID
            try await world.restartMini(reset: true)
            await #expect(throws: ReviewClientError.replacedStore) {
                try await retired.transport.send(reviewID: id, mutation: stale)
            }
            #expect(try world.saved().isEmpty)
            for device in [world.phone, world.mac] {
                let paired = try #require(device.session.grant)
                #expect(paired.pairing.generation.service != retired.pairing.generation.service)
                #expect(device.session.reviews.contains { $0.id == id })
            }
            let fresh = try await world.post("Current")
            try await world.mac.session.submit(fresh, reviewID: id)
            try await world.settle()
            #expect(try world.saved().map(\.id) == [fresh.id])
        }
    }

    @Test func revokedDeviceCannotRestoreAReplyInFlight() async throws {
        try await ReviewTestWorld.run { world in
            let id = world.planID
            let phone = world.phone
            let grants = await world.mini.state.grants
            let grant = try #require(grants.first { $0.deviceName == phone.name.rawValue })
            let retired = try #require(phone.session.grant)
            let saved = try await world.post("Private")
            try await world.mac.session.submit(saved, reviewID: id)
            try await world.settle()
            phone.holdNextDiscussion()
            let delayed = Task { try await phone.session.discussion(id) }
            defer { delayed.cancel(); phone.releaseHeldRead() }
            try await phone.waitForHeldRead()
            _ = try await world.mini.perform(.revoke(grant.id))
            await phone.session.checkForChanges()
            #expect(!phone.session.paired)
            #expect(phone.session.reviews.isEmpty)
            phone.releaseHeldRead()
            await #expect(throws: ReviewClientError.superseded) { try await delayed.value }
            await #expect(throws: ReviewClientError.rejected) {
                try await retired.transport.discussion(reviewID: id, revision: nil)
            }
            #expect(phone.session.reviews.isEmpty)
            #expect(phone.session.outbox(id).pending.isEmpty)
            #expect(try await world.mac.session.discussion(id).threads.count == 1)
        }
    }
}
