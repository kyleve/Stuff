import Foundation
import MrReviewAPI
@testable import MrReviewCore
import Testing

@MainActor
struct ReviewTestWorldTests {
    @Test func offlineCommentSyncsExactlyOnce() async throws {
        try await ReviewTestWorld.run(.lostReply) { world in
            try await checkRecovery(world, fault: .loseReply)
        }
    }

    @Test func aLostRequestDoesNotReachTheMini() async throws {
        try await ReviewTestWorld.run(.lostRequest) { world in
            try await checkRecovery(world, fault: .loseRequest)
        }
    }

    @Test func anIncompleteSuccessCannotRetireTheSend() async throws {
        try await ReviewTestWorld.run(.cutReply) { world in
            try await checkRecovery(world, fault: .cutReply)
        }
    }

    private func checkRecovery(_ world: ReviewTestWorld, fault: WorldDevice.Fault) async throws {
        let phone = world.phone
        let mac = world.mac
        let trace = world.trace
        let id = world.planID
        let send = try await world.post("Use SwiftData")
        try await world.offlineSend(send)
        #expect(phone.session.paired)
        #expect(phone.session.outbox(id).sends.map(\.mutation) == [send])
        #expect(try world.saved().isEmpty)
        #expect(mac.discussion?.threads.isEmpty == true)

        try phone.interrupt(send, with: fault)
        try await phone.reconnectThroughFirstSignal()
        try await world.settle()
        let savedBeforeRetry = fault == .loseRequest ? 0 : 1
        let box = phone.session.outbox(id)
        trace.expect(.phone, .pending, actual: box.sends.count, expected: 1, operation: .comment)
        #expect(box.receipt(for: send.id) == nil)
        #expect(phone.consumedFault)
        trace.expect(
            .mini,
            .saved,
            actual: try world.saved().count,
            expected: savedBeforeRetry,
            operation: .comment,
        )
        trace.expect(
            .mac,
            .visible,
            actual: mac.discussion?.threads.count ?? 0,
            expected: savedBeforeRetry,
            operation: .comment,
        )
        #expect(mac.clock.tick == 0)

        try await phone.advance(to: .poll)
        try await world.settle()
        let receipt = try #require(phone.session.outbox(id).receipt(for: send.id))
        #expect(receipt.replayed == (fault != .loseRequest))
        #expect(receipt.eventID == send.id)
        #expect(phone.session.outbox(id).sends.isEmpty)
        #expect(phone.retryWasComplete)
        try await phone.resumeChangeHints()
        try await world.settle()

        let expectedAttempts = savedBeforeRetry + 1
        #expect(phone.deliveredPosts == Array(repeating: send.id, count: expectedAttempts))
        let saved = try world.saved()
        trace.expect(.mini, .saved, actual: saved.count, expected: 1, operation: .comment)
        trace.expect(
            .mac,
            .visible,
            actual: mac.discussion?.threads.count ?? 0,
            expected: 1,
            operation: .comment,
        )
        for device in [mac, phone] {
            let thread = try #require(device.discussion?.threads.first)
            #expect(thread.id == receipt.recordID)
            #expect(thread.events == saved)
            #expect(thread.events.first?.action == send.action)
        }
    }

    @Test func pollingRecoversAMissedUpdate() async throws {
        try await ReviewTestWorld.run(.missedUpdate) { world in
            let original = try #require(world.phone.head)
            #expect(world.mac.head == original)
            try world.phone.missChangeHints()
            let mark = world.trace.mark()
            let next = try await world.push()
            try await world.settle()
            #expect(original != next)
            #expect(world.phone.droppedHints > 0)
            #expect(world.phone.head == original)
            #expect(world.trace.since(mark).phone.requests == 0)
            #expect(world.mac.head == next)
            #expect(world.mac.clock.tick == 0)
            #expect(world.trace.since(mark, operation: .versions).mac.requests > 0)
            world.trace.expect(
                .mac,
                .head,
                actual: world.mac.head == next ? 1 : 0,
                expected: 1,
                operation: .catalog,
            )

            try await world.phone.advance(to: .poll)
            try await world.settle()
            #expect(world.phone.head == next)
            world.trace.expect(
                .phone,
                .head,
                actual: world.phone.head == next ? 1 : 0,
                expected: 1,
                operation: .catalog,
            )
            #expect(world.trace.since(mark, operation: .versions).phone.requests > 0)
            #expect(world.trace.since(mark).phone.catalogRequests == 1)
            try await world.phone.resumeChangeHints()
        }
    }

    @Test func unchangedCatalogUsesOneConditionalRead() async throws {
        try await ReviewTestWorld.run(.unchangedCatalog, catalog: true) { world in
            let original = try #require(world.mac.head)
            let mark = world.trace.mark()
            try await world.mac.refreshCatalog()
            try await world.settle()
            let work = world.trace.since(mark)
            #expect(work.mac.requests == 1)
            #expect(work.phone.requests == 0)
            #expect(world.mac.head == original)
            #expect(work.mac.catalogRequests == 1)
            #expect(work.mac.catalogStatus == 304)
            #expect(work.mac.requestBodyBytes == 0)
            #expect(work.mac.responseBodyBytes == 0)
            #expect(work.mac.catalogPublications == 0)
            #expect(work.githubReads == 0)
            #expect(work.githubWrites == 0)
            #expect(work.saves == 0)
            try await world.mac.refreshCatalog()
            let redundant = world.trace.since(mark).mac.catalogRequests
            #expect(redundant == 2)
            world.trace.verifyBudget(redundant)

            let changed = world.trace.mark()
            let next = try await world.push()
            try await world.settle()
            #expect(world.phone.head == next)
            #expect(world.mac.head == next)
            let update = world.trace.since(changed, operation: .catalog)
            #expect(update.mac.catalogStatus == 200)
            #expect(update.mac.catalogPublications == 1)
            #expect(update.mac.responseBodyBytes > 0)
            #expect(update.phone.catalogPublications == 1)

            // A sampler would miss both changes because the rows end as they began.
            let before = world.trace.mark()
            let rows = world.mac.session.savedListings
            world.mac.session.savedListings = []
            world.mac.session.savedListings = rows
            try await world.settle()
            #expect(world.trace.since(before).mac.catalogPublications == 2)
        }
    }
}
