import Foundation
import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Synchronization
import Testing

@MainActor
struct ReviewTestWorldTestsLifecycle {
    private enum Failure: Error {
        case setup
        case refused
    }

    @Test func failedStartupReleasesTheFirstStore() async throws {
        try await WorldDirectory.run { fixture in
            let trace = try WorldRecording(.control)
            do {
                try await ReviewTestWorld.withResources(
                    trace,
                    parent: fixture.url,
                    beforeCheckpoint: {
                        throw Failure.setup
                    },
                ) { _ in Issue.record("Started after setup failed") }
                Issue.record("Setup failure did not escape")
            } catch Failure.setup {}
            #expect(trace.since(0).saves == 0)
            #expect(try WorldDirectory.Footprint(in: fixture.url).entries == 0)
        }
    }

    @Test func settleTracksWorkScheduledByAnEditor() async throws {
        try await ReviewTestWorld.run { world in
            let draft = Self.draft("online")
            try await world.phone.session.saveDraft(draft, reviewID: world.planID)
            try await world.settle()
            #expect(world.mac.session.outbox(world.planID).drafts == [draft])
            #expect(world.phone.clock.tick == 0)
        }
    }

    @Test func countOnlyCommittedCheckpoints() async throws {
        let reject = Mutex(false)
        try await ReviewTestWorld.run(beforeCheckpoint: {
            if reject.withLock({ $0 }) {
                throw Failure.refused
            }
        }) { world in
            let mini = world.mini
            try world.repository.createPull()
            let mark = world.trace.mark()
            reject.withLock { $0 = true }
            do {
                _ = try await mini.perform(.catalog(.enable(Fixture.repository)))
                Issue.record("A rejected save succeeded")
            } catch Failure.refused {}
            #expect(world.trace.since(mark).saves == 0)
            #expect(await mini.enabledSources.isEmpty)
            reject.withLock { $0 = false }
            _ = try await mini.perform(.catalog(.enable(Fixture.repository)))
            try await world.settle()
            #expect(await mini.enabledSources.count == 1)
            #expect(world.trace.since(mark).saves > 0)
            #expect(world.trace.since(mark).githubReads >= 2)
        }
    }

    @Test func cancellingABlockedSaveLeavesAnIdenticalReviewAlone() async throws {
        try await WorldDirectory.run { fixture in
            let parent = fixture.url
            try await ReviewTestWorld.run(parent: parent) { active in
                let draft = Self.draft("second")
                try await active.phone.goOffline()
                try await active.phone.session.saveDraft(draft, reviewID: active.planID)
                try await active.waitForOfflineAttempt()

                let interrupted = Task { @MainActor in
                    try await ReviewTestWorld.withResources(
                        WorldRecording(.control),
                        parent: parent,
                    ) { other in
                        #expect(active.planID == other.planID)
                        #expect(other.phone.session.outbox(other.planID).drafts.isEmpty)
                        let first = Self.draft("first")
                        other.phone.blockDraftDelivery()
                        try await other.phone.session.saveDraft(first, reviewID: other.planID)
                        try await other.phone.waitForBlockedDraft()
                        #expect(other.phone.session.outbox(other.planID).drafts == [first])
                        withUnsafeCurrentTask { $0?.cancel() }
                        try Task.checkCancellation()
                    }
                }
                do {
                    try await interrupted.value
                    Issue.record("Expected cancellation during a blocked draft")
                } catch is CancellationError {}
                #expect(active.phone.session.outbox(active.planID).drafts == [draft])
                try await active.phone.reconnectThroughFirstSignal()
                try await active.phone.resumeChangeHints()
                try await active.settle()
                #expect(active.mac.session.outbox(active.planID).drafts == [draft])
            }
            try await ReviewTestWorld.run(parent: parent) { fresh in
                #expect(fresh.phone.session.outbox(fresh.planID).drafts.isEmpty)
                #expect(fresh.mac.session.outbox(fresh.planID).drafts.isEmpty)
            }
            #expect(try WorldDirectory.Footprint(in: parent).entries == 0)
        }
    }

    private static func draft(_ text: String) -> ReviewDraft {
        ReviewDraft(
            draftID: UUID().uuidString.lowercased(),
            versionID: UUID().uuidString.lowercased(),
            parentVersionID: nil,
            payload: Data(text.utf8),
        )
    }

    @Test func watchdogAndCancelledWaitersCannotAdvanceTime() async throws {
        let activity = WorldActivity()
        let clock = WorldClock(activity)
        let waiting = Task { try await clock.wait(.poll, .seconds(15)) }
        try await activity.until { clock.waiting(.poll) }
        waiting.cancel()
        do {
            try await waiting.value
            Issue.record("Waiter was not cancelled")
        } catch is CancellationError {}
        do {
            try await activity.until(timeout: .zero) { false }
            Issue.record("Watchdog missed a blocked delivery")
        } catch WorldActivity.Failure.stalled {}
        #expect(clock.timers == 0)
        #expect(clock.tick == 0)
    }

    @Test func watchdogReleasesBlockedDelivery() async throws {
        try await ReviewTestWorld.run { world in
            world.phone.blockDraftDelivery()
            try await world.phone.session.saveDraft(Self.draft("held"), reviewID: world.planID)
            try await world.phone.waitForBlockedDraft()
            do {
                try await world.monitored(timeout: .zero) { try await world.settle() }
                Issue.record("A blocked save completed before the watchdog")
            } catch WorldActivity.Failure.stalled {}
        }
    }

    @Test func teardownReportsAnUnusedFault() async throws {
        try await withKnownIssue("One scripted drop is deliberately left unused") {
            try await ReviewTestWorld.withResources(WorldRecording(.control)) { world in
                let send = try await world.post("Unsent")
                try world.phone.interrupt(send, with: .loseReply)
            }
        } matching: { issue in
            issue.error == nil && issue.sourceLocation?.fileName == "WorldDevice.swift"
        }
    }
}
