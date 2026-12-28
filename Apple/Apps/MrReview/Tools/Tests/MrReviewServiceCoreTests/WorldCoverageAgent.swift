import Foundation
import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Synchronization
import Testing

/// The first attempt fails. The retry stays in flight while the Mac sends
/// the request to the batch. Only a new assignment can install an answer.
final class WorldCoverageAgent: AnswerModel {
    private let attempts = Mutex(0)
    private let codeAttempts = Mutex(0)
    let started = AsyncStream.makeStream(of: Void.self)
    let release = AsyncStream.makeStream(of: Void.self)

    func route(series _: String, identity: String) -> AgentRoute? {
        AgentRoute(id: "agent", registration: identity, thread: "test")
    }

    func answer(
        _ prompt: String,
        route: AgentRoute,
        authorize: @escaping @Sendable () async throws -> Void,
    ) async throws -> String {
        try await authorize()
        #expect(route.id == "agent")
        #expect(prompt.contains("Check the diagram"))
        let attempt = attempts.withLock {
            $0 += 1
            return $0
        }
        switch attempt {
            case 1: throw URLError(.timedOut)
            case 2:
                started.continuation.yield()
                for await _ in release.stream {}
                return "Superseded response"
            case 3: return "Current response"
            default:
                Issue.record("Unexpected agent request")
                throw WorldActivity.Failure.unexpectedWork
        }
    }

    func codeAnswer(
        _ prompt: String,
        route: AgentRoute,
        authorize: @escaping @Sendable () async throws -> Void,
    ) async throws -> String {
        try await authorize()
        codeAttempts.withLock { $0 += 1 }
        #expect(route.id == "agent")
        #expect(prompt.contains("Explain this"))
        return "Private explanation"
    }

    func verify(_ fixture: WorldAction.Fixture) {
        #expect(attempts.withLock { $0 } == (fixture == .agent ? 3 : 0))
        #expect(codeAttempts.withLock { $0 } == (fixture == .comparison ? 1 : 0))
    }
}

extension WorldChecks {
    func agent(_ model: WorldCoverageAgent) async throws {
        defer { model.release.continuation.finish() }
        let id = world.planID
        let phone = try #require(world.phone.session.grant)
        let mac = try #require(world.mac.session.grant)
        let answers = try await phone.transport.answers(reviewID: id, retry: nil)
        let agent = try #require(answers.agent)
        let post = try await world.post("Check the diagram")
        guard case let .post(anchor, body, _, draft, version, _, _) = post.action else {
            throw ReviewClientError.invalidResponse
        }
        let immediate = DiscussionMutation(action: .post(
            anchor: anchor,
            body: body,
            handler: .immediate,
            draftID: draft,
            versionID: version,
        ), agentID: agent.id)
        let receipt = try await send(.ask) { try await $0.send(reviewID: id, mutation: immediate) }
        #expect(receipt.eventID == immediate.id)
        await world.mini.runningAnswer?.task.value
        let failed = try await mac.transport.answers(reviewID: id, retry: nil)
        let job = try #require(failed.jobs.first)
        #expect(job.state == .failed)
        let discussion = try await mac.transport.discussion(reviewID: id, revision: nil)
        let retry = ImmediateRetry(
            threadID: job.threadID,
            requestID: job.requestID,
            assignmentID: job.assignmentID,
            openingID: job.openingID,
            id: UUID().uuidString.lowercased(),
            discussionDigest: discussion.digest,
            agentID: agent.id,
        )
        let accepted = try await send(.retryAnswer) { try await $0.answers(
            reviewID: id,
            retry: retry,
        ) }
        #expect(accepted.jobs.first?.requestID == immediate.id)
        var ready = model.started.stream.makeAsyncIterator()
        _ = try #require(await ready.next())
        let held = try #require(await world.mini.runningAnswer?.task)
        let batch = DiscussionMutation(action: .transfer(
            threadID: job.threadID,
            requestID: job.requestID,
            assignmentID: job.assignmentID,
            openingID: job.openingID,
            handler: .batch,
        ))
        let transferred = try await send(.toBatch, with: mac.pairing) { try await $0.send(
            reviewID: id,
            mutation: batch,
        ) }
        #expect(transferred.eventID == batch.id)
        model.release.continuation.finish()
        await held.value
        let next = try await phone.transport.discussion(reviewID: id, revision: nil)
        #expect(next.threads.first?.events.map(\.id) == [immediate.id, batch.id])
        #expect(next.threads.first?.pending.first?.handler == .batch)
        let transfer = DiscussionMutation(action: .transfer(
            threadID: job.threadID,
            requestID: job.requestID,
            assignmentID: batch.id,
            openingID: job.openingID,
            handler: .immediate,
        ), authorizingDigest: next.digest, agentID: agent.id)
        let newOwner = try await send(.toImmediate) { try await $0.send(
            reviewID: id,
            mutation: transfer,
        ) }
        #expect(newOwner.eventID == transfer.id)
        await world.mini.runningAnswer?.task.value
        try await world.settle()
        let saved = try world.saved()
        #expect(saved.count == 4)
        let reply = try #require(saved.last)
        guard case let .reply(_, _, assignment, _, text) = reply.action else {
            throw ReviewClientError.invalidResponse
        }
        #expect(assignment == transfer.id && text.contains("Current response"))
        #expect(world.mac.discussion?.threads.first?.latest == reply.id)
        #expect(world.phone.discussion?.threads.first?.latest == reply.id)
    }
}
