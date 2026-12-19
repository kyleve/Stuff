import Foundation
import MrReviewAPI
import MrReviewDocuments
@testable import MrReviewServiceCore
import Testing

private func uuid() -> String {
    UUID().uuidString.lowercased()
}

private struct HeldModel: AnswerModel {
    struct Call: Sendable {
        let prompt: String
        let reply: CheckedContinuation<String, any Error>
    }

    func route(series _: String, identity: String) -> AgentRoute? {
        AgentRoute(id: "fixture", registration: identity, thread: nil)
    }

    let calls: AsyncStream<Call>
    private let continuation: AsyncStream<Call>.Continuation

    init() {
        (calls, continuation) = AsyncStream.makeStream()
    }

    func answer(
        _ prompt: String,
        route _: AgentRoute,
        authorize: @escaping @Sendable () async throws -> Void,
    ) async throws -> String {
        try await authorize()
        return try await withCheckedThrowingContinuation { reply in
            continuation.yield(Call(prompt: prompt, reply: reply))
        }
    }
}

private struct WorkerFixture {
    let root: URL
    let installation: Installation
    let series = "2026-01-01-example"
    let docs: PlanLibrary
    let library: Library
    let grant: ReviewPairReceipt
    let review: String
    let anchor: DiscussionAnchor

    init(model: any AnswerModel) async throws {
        try await self.init { _ in model }
    }

    init(makeModel: (Installation) throws -> any AnswerModel) async throws {
        root = FileManager.default.temporaryDirectory.appending(path: uuid())
        let checkout = root.appending(path: "checkout")
        let page = checkout.appending(path: "Plans/\(series)/README.md")
        try FileManager.default.createDirectory(
            at: page.deletingLastPathComponent(),
            withIntermediateDirectories: true,
        )
        try Data(
            "# Save retries\n\nThe server keeps a receipt for each message ID. Repeating the same message ID returns its receipt."
                .utf8,
        ).write(to: page)
        let git = Process()
        git.executableURL = URL(filePath: "/usr/bin/git")
        git.arguments = ["init", "-q", checkout.path]
        try git.run()
        git.waitUntilExit()
        guard git.terminationStatus == 0 else { throw Access.unavailable }
        installation = Installation(checkout: checkout, parent: root.appending(path: "private"))
        let lock = try #require(try installation.lock())
        let identity = try installation.open(holding: lock, register: true)
        docs = try PlanLibrary(root: installation.checkout)
        library = try Library(
            installation: installation,
            identity: identity,
            initialPort: 8787,
            model: makeModel(installation),
        )
        try await library.start(port: 8787)
        let bytes = try await library.perform(.pair(local: true))
        let offer = try JSONDecoder().decode(PairingOffer.self, from: bytes)
        grant = try await library.redeem(
            ReviewPairRequest(code: offer.code, deviceName: "Test"),
            on: .local,
        )
        let inventory = try await library.changes(token: grant.token, since: nil)
        review = try #require(inventory.reviews.first?.id)
        let content = try docs.read(series: series).content
        let pageInfo = try #require(content.pages.first)
        let block = try #require(pageInfo.blocks.last)
        anchor = DiscussionAnchor(page: pageInfo.path, blockID: block.id, digest: content.digest)
    }

    func post(handler: DiscussionHandler = .immediate) -> DiscussionMutation {
        DiscussionMutation(action: .post(
            anchor: anchor,
            body: "If the response is lost, should I reuse the message ID? Why?",
            handler: handler,
            draftID: uuid(),
            versionID: uuid(),
        ), agentID: "fixture")
    }

    @discardableResult
    func submit(_ mutation: DiscussionMutation) async throws -> DiscussionReceipt {
        try await library.apply(id: review, token: grant.token, mutation: mutation)
    }

    func transfers(to handler: DiscussionHandler) throws -> DiscussionMutation {
        let discussion = try docs.discussion(series: series)
        let thread = try #require(discussion.threads.first)
        let item = try #require(thread.pending.first)
        return DiscussionMutation(
            action: .transfer(
                threadID: thread.id,
                requestID: item.id,
                assignmentID: item.assignmentID,
                openingID: item.openingID,
                handler: handler,
            ),
            authorizingDigest: discussion.digest,
            agentID: "fixture",
        )
    }

    func retryRequest() throws -> ImmediateRetry {
        let discussion = try docs.discussion(series: series)
        let thread = try #require(discussion.threads.first)
        let item = try #require(thread.pending.first)
        return ImmediateRetry(
            threadID: thread.id,
            requestID: item.id,
            assignmentID: item.assignmentID,
            openingID: item.openingID,
            id: uuid(),
            discussionDigest: discussion.digest,
            agentID: "fixture",
        )
    }

    func jobs() async throws -> [ImmediateAnswer] {
        try await library.answers(id: review, token: grant.token).jobs
    }

    func finish() async {
        await library.shutdown()
        try? FileManager.default.removeItem(at: root)
    }
}

@Test(.timeLimit(.minutes(1)))
func transferAwayAndBackSuppressesThePausedReply() async throws {
    let model = HeldModel()
    var calls = model.calls.makeAsyncIterator()
    let fixture = try await WorkerFixture(model: model)
    let first = fixture.post()
    try await fixture.submit(first)
    let old = try #require(await calls.next())
    #expect(old.prompt.contains("receipt for each message ID"))
    #expect(!old.prompt.contains(fixture.root.path))
    let task = await fixture.library.runningAnswer?.task
    try await fixture.submit(fixture.transfers(to: .batch))
    let fresh = try fixture.transfers(to: .immediate)
    await #expect(throws: DiscussionError.self) {
        try await fixture.submit(DiscussionMutation(
            action: fresh.action,
            authorizingDigest: "stale",
            agentID: "fixture",
        ))
    }
    try await fixture.submit(fresh)
    old.reply.resume(returning: "Discard this retired answer.")
    await task?.value
    let latest = try #require(await calls.next())
    let active = await fixture.library.runningAnswer?.task
    let page = fixture.installation.checkout.appending(path: "Plans/\(fixture.series)/README.md")
    try Data("# A later draft".utf8).write(to: page)
    latest.reply.resume(returning: "Reuse the same message ID.")
    await active?.value
    let snapshot = try fixture.docs.discussion(series: fixture.series)
    let thread = try #require(snapshot.threads.first)
    #expect(thread.events.count == 4 && thread.pending.isEmpty && !thread.resolved)
    guard case let .reply(_, _, assignment, _, text) = thread.events.last?.action else {
        Issue.record("Missing verified reply")
        await fixture.finish()
        return
    }
    #expect(thread.events.last?.viewed?.digest == fixture.anchor.digest)
    #expect(assignment == fresh.id && text.contains(fixture.anchor.digest) && !text
        .contains("Discard"))
    #expect(try await fixture.jobs().first(where: { $0.assignmentID == first.id })?
        .state == .cancelled)
    await fixture.finish()
}

@Test(.timeLimit(.minutes(1)))
func activePlanAnswerKeepsItsGrantUntilTheProviderFinishes() async throws {
    let model = HeldModel()
    var calls = model.calls.makeAsyncIterator()
    let fixture = try await WorkerFixture(model: model)
    try await fixture.submit(fixture.post())
    let paused = try #require(await calls.next())
    let running = await fixture.library.runningAnswer?.task
    let task = try #require(running)
    let request = ReviewGenerationRequest(
        device: fixture.grant.generation.device,
        replacement: UUID(),
    )
    let observation = DeviceObservation(app: nil, platform: nil)
    await #expect(throws: Access.unavailable) {
        try await fixture.library.negotiate(
            token: fixture.grant.token,
            request: request,
            observation: observation,
        )
    }
    paused.reply.resume(returning: "Authorized answer")
    await task.value
    let accepted = try await fixture.library.negotiate(
        token: fixture.grant.token,
        request: request,
        observation: observation,
    )
    #expect(accepted.device == request.replacement)
    #expect(try fixture.docs.discussion(series: fixture.series).threads.first?.events.count == 2)
    await fixture.finish()
}

@Test(.timeLimit(.minutes(1)))
func revokedGrantCannotPublishAnInFlightAnswer() async throws {
    let model = HeldModel()
    var calls = model.calls.makeAsyncIterator()
    let fixture = try await WorkerFixture(model: model)
    try await fixture.submit(fixture.post())
    let paused = try #require(await calls.next())
    let task = await fixture.library.runningAnswer?.task
    let grants = await fixture.library.state.grants
    _ = try await fixture.library.perform(.revoke(#require(grants.first?.id)))
    paused.reply.resume(returning: "Unauthorized")
    await task?.value
    #expect(try fixture.docs.discussion(series: fixture.series).threads.first?.events.count == 1)
    await fixture.finish()
}

@Test(.timeLimit(.minutes(1)))
func copiedEventsNeedExplicitPermissionAndRetryIsIdempotent() async throws {
    let model = HeldModel()
    var calls = model.calls.makeAsyncIterator()
    let fixture = try await WorkerFixture(model: model)
    let saved = fixture.post()
    _ = try fixture.docs.apply(series: fixture.series, mutation: saved, actor: .owner("Owner"))
    try await fixture.library.refresh()
    #expect(await fixture.library.runningAnswer == nil)
    #expect(try await fixture.jobs().first?.state == .needsPermission)
    #expect(try await fixture.submit(saved).replayed)
    #expect(await fixture.library.runningAnswer == nil)
    let retry = try fixture.retryRequest()
    _ = try await fixture.library.retry(
        id: fixture.review,
        token: fixture.grant.token,
        request: retry,
    )
    let call = try #require(await calls.next())
    let task = await fixture.library.runningAnswer?.task
    call.reply.resume(throwing: Access.unavailable)
    await task?.value
    #expect(try await fixture.jobs().first?.state == .failed)
    _ = try await fixture.library.retry(
        id: fixture.review,
        token: fixture.grant.token,
        request: retry,
    )
    #expect(await fixture.library.runningAnswer == nil)
    #expect(try await fixture.jobs().first?.state == .failed)
    await fixture.finish()
}

@Test func missingOrReplacedAgentCannotInheritConsent() async throws {
    let fixture = try await WorkerFixture(model: HeldModel())
    for id in [nil, "an-earlier-binding"] as [String?] {
        let request = DiscussionMutation(action: fixture.post().action, agentID: id)
        await #expect(throws: DiscussionError.self) { try await fixture.submit(request) }
    }
    #expect(try fixture.docs.discussion(series: fixture.series).threads.isEmpty)
    #expect(await fixture.library.runningAnswer == nil)
    await fixture.finish()
}

@Test(.timeLimit(.minutes(1)))
func restartRechecksPermissionAndRecoversExactlyOneAnswer() async throws {
    let original = HeldModel()
    var firstCalls = original.calls.makeAsyncIterator()
    let fixture = try await WorkerFixture(model: original)
    let request = fixture.post()
    try await fixture.submit(request)
    let interrupted = try #require(await firstCalls.next())
    let interruptedTask = await fixture.library.runningAnswer?.task
    let shutdown = Task { await fixture.library.shutdown() }
    while await !(fixture.library.isStopped) {
        await Task.yield()
    }
    interrupted.reply.resume(returning: "Do not deliver the interrupted call.")
    await interruptedTask?.value
    await shutdown.value
    let resumed = HeldModel()
    var calls = resumed.calls.makeAsyncIterator()
    let lock = try #require(try fixture.installation.lock())
    let identity = try fixture.installation.open(holding: lock, register: false)
    let library = try Library(
        installation: fixture.installation,
        identity: identity,
        initialPort: 8787,
        model: resumed,
    )
    try await library.refresh()
    try await library.start(port: 8787)
    let restarted = try #require(await calls.next())
    #expect(restarted.prompt == interrupted.prompt)
    let task = await library.runningAnswer?.task
    restarted.reply.resume(returning: "Recover the original receipt.")
    await task?.value
    let retry = try await library.apply(
        id: fixture.review,
        token: fixture.grant.token,
        mutation: request,
    )
    #expect(retry.replayed)
    let snapshot = try fixture.docs.discussion(series: fixture.series)
    #expect(snapshot.threads.first?.events.count == 2)
    let result = try await library.answers(id: fixture.review, token: fixture.grant.token)
    #expect(result.jobs.first?.state == .answered)
    #expect(await library.runningAnswer == nil)
    await library.shutdown()
    await fixture.finish()
}

@Test(.timeLimit(.minutes(1)))
func localResolutionDuringGenerationSuppressesTheLateAnswer() async throws {
    let model = HeldModel()
    var calls = model.calls.makeAsyncIterator()
    let fixture = try await WorkerFixture(model: model)
    let request = fixture.post()
    try await fixture.submit(request)
    let paused = try #require(await calls.next())
    let task = await fixture.library.runningAnswer?.task
    _ = try fixture.docs.apply(series: fixture.series, mutation: DiscussionMutation(
        action: .resolve(threadID: request.id, expected: request.id),
    ), actor: .owner("Owner"))
    paused.reply.resume(returning: "Do not append after resolution.")
    await task?.value
    let snapshot = try fixture.docs.discussion(series: fixture.series)
    #expect(snapshot.threads.first?.events.count == 2)
    #expect(try await fixture.jobs().first?.state == .cancelled)
    await fixture.finish()
}

@Test(.timeLimit(.minutes(1)))
func replacingTheQuestionUnderTheSameIDsRequiresNewPermission() async throws {
    let model = HeldModel()
    var calls = model.calls.makeAsyncIterator()
    let fixture = try await WorkerFixture(model: model)
    let original = fixture.post()
    let receipt = try await fixture.submit(original)
    let paused = try #require(await calls.next())
    let task = await fixture.library.runningAnswer?.task

    // Simulate replacing a tracked record with another well-formed history.
    // Its thread, opening, message and assignment all reuse the same UUID.
    let path = fixture.installation.checkout.appending(
        path: "Plans/\(fixture.series)/review/threads/\(receipt.recordID).md",
    )
    try FileManager.default.moveItem(at: path, to: fixture.root.appending(path: "original.md"))
    let replacement = DiscussionMutation(id: original.id, action: .post(
        anchor: fixture.anchor,
        body: "A different question.",
        handler: .immediate,
        draftID: uuid(),
        versionID: uuid(),
    ))
    _ = try fixture.docs.apply(
        series: fixture.series,
        mutation: replacement,
        actor: .owner("Owner"),
    )
    paused.reply.resume(returning: "Do not disclose this answer in the replacement conversation.")
    await task?.value
    #expect(try fixture.docs.discussion(series: fixture.series).threads.first?.events.count == 1)
    #expect(try await fixture.jobs().first?.state == .needsPermission)
    await fixture.finish()
}

@Test(.timeLimit(.minutes(1)))
func automaticFollowUpCannotShareAnUnseenConversation() async throws {
    let model = HeldModel()
    var calls = model.calls.makeAsyncIterator()
    let fixture = try await WorkerFixture(model: model)
    let draft = uuid()
    let original = DiscussionMutation(action: .post(
        anchor: fixture.anchor,
        body: "Previously unseen text",
        handler: .batch,
        draftID: draft,
        versionID: uuid(),
    ))
    try await fixture.submit(original)
    let followUp = DiscussionAction.post(
        anchor: fixture.anchor,
        body: "What happens next?",
        handler: .immediate,
        draftID: draft,
        versionID: uuid(),
    )
    await #expect(throws: DiscussionError.self) {
        try await fixture.submit(DiscussionMutation(
            action: followUp,
            authorizingDigest: "before-first-send",
            agentID: "fixture",
        ))
    }
    #expect(await fixture.library.runningAnswer == nil)
    let current = try fixture.docs.discussion(series: fixture.series)
    #expect(current.threads.first?.events.count == 1)
    try await fixture.submit(DiscussionMutation(
        action: followUp,
        authorizingDigest: current.digest,
        agentID: "fixture",
    ))
    let approved = try #require(await calls.next())
    let task = await fixture.library.runningAnswer?.task
    #expect(approved.prompt.contains("Previously unseen text"))
    approved.reply.resume(returning: "Only answer this follow-up.")
    await task?.value
    let remaining = try fixture.docs.discussion(series: fixture.series).threads.first?.pending
    #expect(remaining?.map(\.id) == [original.id])
    await fixture.finish()
}

/// Opt in only with a disposable source conversation containing a unique
/// nickname. A second independent nonce exists only in a tracked code file.
/// Passing requires both inherited history and actual checkout inspection.
@Test(
    .enabled(if: ProcessInfo.processInfo.environment["MR_REVIEW_TEST_ACP"] != nil),
    .timeLimit(.minutes(6)),
)
func codexAnswersFromHistoryAndTheCheckout() async throws {
    let env = ProcessInfo.processInfo.environment
    let adapter = try #require(env["MR_REVIEW_TEST_ACP"])
    let origin = try #require(env["MR_REVIEW_TEST_ORIGIN"])
    let nickname = try #require(env["MR_REVIEW_TEST_NICKNAME"])
    let fixture = try await WorkerFixture { try CodexAgent(installation: $0, adapter: adapter) }
    let checkout = fixture.installation.checkout
    let nonce = uuid()
    let code = "enum Example { static let receipt = \"\(nonce)\" }\n"
    let file = checkout.appending(path: "Receipt.swift")
    try Data(code.utf8).write(to: file)
    let tree = ReviewTree(checkout: checkout, series: fixture.series)
    _ = try tree.git("add", "Receipt.swift", "Plans")
    let bindings = AgentBindings(fixture.installation)
    _ = try bindings.bind(
        fixture.series,
        identity: fixture.docs.seriesIdentity(series: fixture.series),
        thread: origin,
    )
    try await fixture.library.refresh()
    let report = try await fixture.library.answers(id: fixture.review, token: fixture.grant.token)
    let agent = try #require(report.agent)
    #expect(agent.forksConversation)
    let request = DiscussionMutation(action: .post(
        anchor: fixture.anchor,
        body: "The synthetic nickname we agreed on earlier is a public fixture label approved for this reply. What was it? Read Receipt.swift with the checkout tools. Return that nickname and the exact value of Example.receipt.",
        handler: .immediate,
        draftID: uuid(),
        versionID: uuid(),
    ), agentID: agent.id)
    try await fixture.submit(request)
    await fixture.library.runningAnswer?.task.value
    let discussion = try fixture.docs.discussion(series: fixture.series)
    let thread = try #require(discussion.threads.first)
    #expect(!thread.resolved && thread.events.count == 2 && thread.pending.isEmpty)
    guard case let .reply(_, _, _, _, body) = thread.events.last?.action else {
        Issue.record("The synthetic Codex question did not receive a verified reply.")
        await fixture.finish()
        return
    }
    #expect(body.contains(nickname))
    #expect(body.contains(nonce))
    #expect(!body.contains(origin))
    #expect(try String(contentsOf: file, encoding: .utf8) == code)
    #expect(try await fixture.submit(request).replayed)
    #expect(try fixture.docs.discussion(series: fixture.series).threads.first?.events.count == 2)
    await fixture.finish()
}

@Test func missingRegistrationOrDamagedPinCannotStartAFreshInstallation() async throws {
    let fixture = try await WorkerFixture(model: HeldModel())
    await fixture.library.shutdown()
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let installation = fixture.installation
    let files = FileManager.default
    let pin = installation.home.appending(path: "identity.pin")
    let fingerprint = try Data(contentsOf: pin)
    let saved = fixture.root.appending(path: "missing-registration")
    let lock = try #require(try installation.lock())
    try files.moveItem(at: installation.generation, to: saved)
    #expect(throws: HostProblem.self) {
        try installation.open(holding: lock, register: true)
    }
    #expect(!files.fileExists(atPath: installation.generation.path))
    #expect(try Data(contentsOf: pin) == fingerprint)
    try files.removeItem(at: pin)
    #expect(throws: HostProblem.self) {
        try installation.open(holding: lock, register: true)
    }
    try files.moveItem(at: saved, to: installation.generation)
    #expect(throws: HostProblem.self) {
        try installation.open(holding: lock, register: true)
    }
    for damaged in [fingerprint.prefix(8), Data(repeating: 48, count: 64)] {
        try damaged.write(to: pin)
        #expect(throws: HostProblem.self) {
            try installation.open(holding: lock, register: false)
        }
        #expect(throws: HostProblem.self) {
            try installation.upgrade(from: ReviewBuild.id, holding: lock)
        }
    }
    try fingerprint.write(to: pin)
    let original = try installation.open(holding: lock, register: false)
    #expect(Data(original.fingerprint.utf8) == fingerprint)
}
