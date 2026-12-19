import Foundation
import MrReviewDocuments
@testable import MrReviewServiceCore
import Testing

@Suite(.timeLimit(.minutes(1)))
struct ACPConnectionTests {
    @Test(arguments: [true, false])
    func onlyTheFinalReplyFromTheRequestedSessionReturns(fork: Bool) async throws {
        let peer = try ACPPeerFixture()
        defer { peer.remove() }
        let prompt = "Why keep both copies?\nInclude the café example."
        let answer = try await peer.agent().run(
            prompt,
            origin: fork ? peer.thread : nil,
            batch: false,
        ) {
            // The peer checks that the client has no capabilities, refuses tool
            // approval and file writes, and selects the read-only profile.
            let methods = try peer.read("methods")
            #expect(methods == "initialize\nsession/\(fork ? "fork" : "new")\nsession/set_mode\n")
        }
        #expect(try peer.read("prompt") == prompt)
        #expect(answer == "One answer.")
    }

    @Test(arguments: [
        "old",
        "no-fork",
        "failed-fork",
        "wrong-session",
        "unsafe-mode",
        "mode-changed",
    ])
    func anUnsafeOrUnavailableForkNeverFallsBack(_ scenario: String) async throws {
        let peer = try ACPPeerFixture(scenario)
        defer { peer.remove() }
        let error = await #expect(throws: HostProblem.self) {
            try await peer.agent().run("private", origin: peer.thread, batch: false) {
                Issue.record("A failed fork reached the disclosure check.")
            }
        }
        #expect(error?.message.contains("private detail") == false)
        let methods = try peer.read("methods")
        #expect(!methods.contains("session/new"))
        #expect(!methods.contains("session/resume"))
        #expect(!methods.contains("session/prompt"))
    }

    @Test func revocationAfterOpeningPreventsDisclosure() async throws {
        let peer = try ACPPeerFixture()
        defer { peer.remove() }
        await #expect(throws: Access.self) {
            try await peer.agent()
                .run("private", origin: peer.thread, batch: false) { throw Access.revoked }
        }
        let methods = try peer.read("methods")
        #expect(methods.contains("session/set_mode"))
        #expect(!methods.contains("session/prompt"))
    }

    @Test(arguments: [
        "wrong-id",
        "unfinished",
        "truncated",
        "oversize",
        "progress-only",
        "replay-only",
    ])
    func aPartialAnswerCannotBecomeAReply(_ scenario: String) async throws {
        let peer = try ACPPeerFixture(scenario)
        defer { peer.remove() }
        await #expect(throws: HostProblem.self) {
            try await peer.agent().run("question", origin: peer.thread, batch: false) {}
        }
        #expect(try peer.read("prompt") == "question")
    }

    @Test func cancellationReachesTheExactForkWhileThePeerIsSilent() async throws {
        let peer = try ACPPeerFixture("cancel")
        defer { peer.remove() }
        let job = Task {
            try await peer.agent().run("question", origin: peer.thread, batch: false) {}
        }
        defer { job.cancel() }
        try await peer.waitFor("prompt")
        job.cancel()
        await #expect(throws: CancellationError.self) { try await job.value }
        #expect(try peer.read("cancelled") == "11111111-1111-4111-8111-111111111111")
    }

    @Test func privateBindingNeedsAnExplicitOriginAndTracksTheCheckoutBranch() async throws {
        let peer = try ACPPeerFixture()
        defer { peer.remove() }
        await #expect(throws: HostProblem.self) { try await peer.command("bind", "--current") }
        let data = try await AgentCommand.run(
            ["agent", "bind", peer.path, "--current"],
            installation: peer.installation,
            environment: ["CODEX_THREAD_ID": peer.thread],
        )
        let bound = try JSONDecoder().decode(AgentRoute.self, from: data)
        #expect(bound.thread == peer.thread)
        let agent = try peer.agent()
        let first = try #require(agent.route(series: peer.series, identity: bound.registration))
        #expect(first.publicAgent.forksConversation)
        let publicBytes = try JSONEncoder().encode(first.publicAgent)
        #expect(!String(decoding: publicBytes, as: UTF8.self).contains(peer.thread))
        let tree = ReviewTree(checkout: peer.checkout, series: peer.series)
        #expect(try String(decoding: tree.git("status", "--porcelain"), as: UTF8.self) ==
            "?? Plans/\n")
        let otherAdapter = try CodexAgent(
            installation: peer.installation,
            adapter: "/usr/bin/true",
            environment: peer.environment,
        )
        let changed = try #require(otherAdapter.route(
            series: peer.series,
            identity: bound.registration,
        ))
        #expect(changed.id != first.id)
        _ = try await peer.bind()
        let second = try #require(agent.route(series: peer.series, identity: bound.registration))
        #expect(second.id != first.id)
        _ = try tree.git("symbolic-ref", "HEAD", "refs/heads/another-branch")
        let show = try await peer.command("show")
        #expect(try JSONDecoder().decode(AgentRoute?.self, from: show) == nil)
        _ = try await peer.command("bind", "--fresh")
        let fresh = try await peer.command("show")
        let route = try JSONDecoder().decode(AgentRoute.self, from: fresh)
        #expect(!route.publicAgent.forksConversation)
        let request = try peer.preview()
        await #expect(throws: HostProblem.self) { try await peer.batch(request) }
        _ = try await peer.command("unbind")
        #expect(agent.route(series: peer.series, identity: route.registration) == nil)
    }

    @Test func busyWriterKeepsTheManualHandoffAvailableAndDoesNotConsumeTheRequest() async throws {
        let peer = try ACPPeerFixture("busy")
        defer { peer.remove() }
        _ = try await peer.bind()
        let request = try peer.preview()
        let busy = await #expect(throws: HostProblem.self) { try await peer.batch(request) }
        #expect(busy?.message.contains("Paste") == true)
        #expect(try peer.read("methods") == "initialize\nsession/resume\n")
        try peer.write("scenario", "answer")
        let result = try await peer.batch(request)
        #expect(result["request"] == request)
        #expect(result["agentResponse"] == "One answer.")
        let prompt = try peer.read("prompt")
        #expect(prompt.contains(request))
        #expect(prompt.contains("Publish this reviewed series only"))
        #expect(prompt.contains("does not authorize implementation or sign-off"))
    }

    @Test func resumeRejectsADifferentConversation() async throws {
        let peer = try ACPPeerFixture("wrong-session")
        defer { peer.remove() }
        _ = try await peer.bind()
        let request = try peer.preview()
        await #expect(throws: HostProblem.self) { try await peer.batch(request) }
        #expect(try peer.read("methods") == "initialize\nsession/resume\n")
    }

    @Test(arguments: [true, false])
    func changesDuringResumeRequireAnotherDecision(rebind: Bool) async throws {
        let peer = try ACPPeerFixture("pause")
        defer { peer.remove() }
        _ = try await peer.bind()
        let request = try peer.preview()
        let job = Task { try await peer.batch(request) }
        defer { job.cancel() }
        try await peer.waitFor("paused")
        if rebind {
            // Reconnecting to the very same conversation still changes consent.
            _ = try await peer.bind()
        } else {
            try Data("# Changed\n".utf8)
                .write(to: peer.checkout.appending(path: peer.path + "/README.md"))
        }
        try peer.write("continue")
        if rebind {
            await #expect(throws: Access.self) { try await job.value }
        } else {
            let error = await #expect(throws: HostProblem.self) { try await job.value }
            #expect(error?.message.contains("preview") == true)
        }
        #expect(try !peer.read("methods").contains("session/prompt"))
    }

    @Test func twoOverlappingDispatchesSendOnlyOnePrompt() async throws {
        let peer = try ACPPeerFixture("pause")
        defer { peer.remove() }
        _ = try await peer.bind()
        let request = try peer.preview()
        let first = Task { try await peer.batch(request) }
        defer { first.cancel() }
        try await peer.waitFor("paused")

        // Both callers passed the initial check. Let the second reserve and
        // deliver the work before the first finishes opening its conversation.
        try peer.write("scenario", "answer")
        let delivered = try await peer.batch(request)
        try peer.write("continue")
        #expect(delivered["request"] == request)
        let error = await #expect(throws: HostProblem.self) { try await first.value }
        #expect(error?.message.contains("already") == true)
        let methods = try peer.read("methods").split(separator: "\n")
        #expect(methods.filter { $0 == "session/prompt" }.count == 1)
    }

    @Test func losingTheReplyAndResettingTheBindingCannotDispatchTheSameWorkAgain() async throws {
        let peer = try ACPPeerFixture("truncated")
        defer { peer.remove() }
        _ = try await peer.bind()
        let request = try peer.preview()
        await #expect(throws: HostProblem.self) { try await peer.batch(request) }
        let prompt = try peer.read("prompt")
        #expect(prompt.contains(request))
        #expect(prompt.contains("Publish this reviewed series only"))
        #expect(prompt.contains("does not authorize implementation or sign-off"))
        try AgentBindings(peer.installation).reset()
        _ = try await peer.bind()
        try peer.write("scenario", "answer")
        await #expect(throws: HostProblem.self) { try await peer.batch(request) }
        let methods = try peer.read("methods").split(separator: "\n")
        #expect(methods.filter { $0 == "session/prompt" }.count == 1)
    }
}
