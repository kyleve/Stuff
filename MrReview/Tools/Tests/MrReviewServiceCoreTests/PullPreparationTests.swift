import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

private final class Remote: PullGitTransfer {
    struct State {
        var head: String
        var body = "Summary"
        var calls = 0
        var transfers = 0
        var beforeFetch: @Sendable () throws -> Void = {}
    }

    let state: Mutex<State>
    let git: Mutex<GitFixture>
    let base: String

    init() throws {
        let git = try GitFixture()
        try git.write("file", "old\n")
        base = try git.commit("refs/heads/branch-1")
        try git.write("file", "new\n")
        state = try Mutex(State(head: git.commit("refs/pull/2/head")))
        self.git = Mutex(git)
    }

    var github: GitHubPulls {
        GitHubPulls { args in
            let snapshot = self.state.withLock { $0.calls += 1; return $0 }
            let item = Fixture.pull(2, extra: #","timelineItems":{"nodes":[]},"outline":null"#)
                .replacingOccurrences(of: String(repeating: "a", count: 40), with: self.base)
                .replacingOccurrences(of: String(repeating: "b", count: 40), with: snapshot.head)
                .replacingOccurrences(of: "Summary", with: snapshot.body)
            if args.contains(where: { $0.contains("pullRequests(") }) {
                let page = Fixture.page(item, more: false, total: 1)
                return Fixture.response(",\"pullRequests\":\(page)")
            }
            return Fixture.response(",\"pullRequest\":\(item)")
        }
    }

    func fetch(root: URL, repository: String, base: String, number: Int) throws {
        let before = state.withLock { $0.transfers += 1; return $0.beforeFetch }
        try before()
        let source = git.withLock { $0.tree.checkout }
        try FixtureTransfer(source: source, media: Data())
            .fetch(root: root, repository: repository, base: base, number: number)
    }

    func image(root _: URL, repository _: String, pointer _: Data) throws -> Data {
        throw Access.invalid
    }
}

extension Library {
    fileprivate func completePreparation() async {
        await preparation.worker?.value
    }
}

@Test func discoveryPreparesBeforeOpeningAndReusesExactCommitsAcrossEditsAndRestart() async throws {
    let remote = try Remote()
    let fixture = try await CatalogFixture(github: remote.github, transfer: remote)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    await library.observePulls()
    await library.completePreparation()
    #expect(remote.state.withLock { $0.transfers } == 1)
    let initialCalls = remote.state.withLock { $0.calls }
    let first = try await library.pullReview(id: Fixture.id, token: token)
    let second = try await library.pullReview(id: Fixture.id, token: token)
    #expect(first.diff.id == second.diff.id)
    #expect(remote.state.withLock { $0.calls } == initialCalls)

    remote.state.withLock { $0.body = "Revised" }
    await library.observePulls(now: .now.advanced(by: .seconds(120)))
    let revised = try await library.pullReview(id: Fixture.id, token: token)
    #expect(revised.metadata.body == "Revised")
    #expect(first.diff.id != revised.diff.id)
    #expect(first.diff.files == revised.diff.files)
    #expect(remote.state.withLock { $0.calls } == initialCalls + 1)
    #expect(remote.state.withLock { $0.transfers } == 1)
    await library.shutdown()

    let installation = Installation(
        checkout: fixture.checkout,
        parent: fixture.root.appending(path: "private"),
    )
    let lock = try #require(try installation.lock())
    let reopened = try Library(
        installation: installation,
        identity: installation.open(holding: lock, register: false),
        initialPort: 8787,
        github: remote.github,
        transfer: remote,
    )
    try await reopened.start(port: 8787)
    let restored = try await reopened.pullReview(id: Fixture.id, token: token)
    #expect(restored.diff.id == revised.diff.id)
    #expect(remote.state.withLock { $0.calls } == initialCalls + 2)
    #expect(remote.state.withLock { $0.transfers } == 1)
    await reopened.shutdown()
}

@Test(.timeLimit(.minutes(1)))
func aBlockedNewHeadLeavesPinnedReadsAvailableAndSharesItsTransfer() async throws {
    let remote = try Remote()
    let fixture = try await CatalogFixture(github: remote.github, transfer: remote)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    let original = try await library.pullReview(id: Fixture.id, token: token)
    let pin = PullDestination(
        id: Fixture.id,
        registration: original.repository.registration,
        comparison: original.diff.id,
        fileID: nil,
        side: nil,
        lines: nil,
    )
    let head = try remote.git.withLock { git in
        try git.write("file", "third\n")
        return try git.commit("refs/pull/2/head")
    }
    let (began, signal) = AsyncStream<Void>.makeStream()
    let release = DispatchSemaphore(value: 0)
    defer { release.signal() }
    remote.state.withLock {
        $0.head = head
        $0.beforeFetch = {
            signal.finish()
            guard release.wait(timeout: .now() + 20) == .success else { throw Access.unavailable }
        }
    }
    await library.observePulls(now: .now.advanced(by: .seconds(120)))
    for await _ in began {}
    async let desktop = library.pullReview(id: Fixture.id, token: token)
    async let phone = library.pullReview(id: Fixture.id, token: token)
    #expect(try await library.pinnedReview(pin, token: token).diff.id == original.diff.id)
    release.signal()
    let updated = try await desktop
    #expect(updated.diff.head == head)
    #expect(try await phone.diff.id == updated.diff.id)
    #expect(remote.state.withLock { $0.transfers } == 2)
    await library.shutdown()
}

@Test(.timeLimit(.minutes(1)))
func retirementWhilePreparingRejectsTheLateReadEvenAfterReenabling() async throws {
    let remote = try Remote()
    let fixture = try await CatalogFixture(github: remote.github, transfer: remote)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let (began, signal) = AsyncStream<Void>.makeStream()
    let release = DispatchSemaphore(value: 0)
    defer { release.signal() }
    remote.state.withLock {
        $0.beforeFetch = {
            signal.finish()
            guard release.wait(timeout: .now() + 20) == .success else { throw Access.unavailable }
        }
    }
    async let late = library.pullReview(id: Fixture.id, token: fixture.token)
    for await _ in began {}
    _ = try await library.perform(.catalog(.retire(Fixture.repository)))
    _ = try await library.perform(.catalog(.enable(Fixture.repository)))
    remote.state.withLock { $0.beforeFetch = {} }
    release.signal()
    do {
        _ = try await late
        Issue.record("Disclosed a retired comparison")
    } catch let error as Access {
        // The reader may resume between retirement and re-enabling.
        #expect(error == .stale || error == .missing)
    }
    _ = try await library.pullReview(id: Fixture.id, token: fixture.token)
    #expect(remote.state.withLock { $0.transfers } == 2)
    await library.shutdown()
}

@Test func failedPreparationIsRetriedOnTheNextUnchangedInventory() async throws {
    let remote = try Remote()
    remote.state.withLock { $0.beforeFetch = { throw Access.unavailable } }
    let fixture = try await CatalogFixture(github: remote.github, transfer: remote)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    await fixture.library.observePulls()
    await fixture.library.completePreparation()
    remote.state.withLock { $0.beforeFetch = {} }
    await fixture.library.observePulls(now: .now.advanced(by: .seconds(120)))
    await fixture.library.completePreparation()
    #expect(remote.state.withLock { $0.transfers } == 2)
    _ = try await fixture.library.pullReview(id: Fixture.id, token: fixture.token)
    #expect(remote.state.withLock { $0.transfers } == 2)
    await fixture.library.shutdown()
}

@Test(.timeLimit(.minutes(1)))
func aLateTransferCannotSelectAnOlderDescriptionAfterRediscovery() async throws {
    let remote = try Remote()
    let fixture = try await CatalogFixture(github: remote.github, transfer: remote)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let (began, signal) = AsyncStream<Void>.makeStream()
    let release = DispatchSemaphore(value: 0)
    defer { release.signal() }
    remote.state.withLock {
        $0.beforeFetch = {
            signal.finish()
            guard release.wait(timeout: .now() + 20) == .success else { throw Access.unavailable }
        }
    }
    await library.observePulls()
    // Wait for the transfer to start and invalidate the original selection.
    for await _ in began {}
    remote.state.withLock { $0.body = "New description"; $0.beforeFetch = {} }
    await library.observePulls(now: .now.advanced(by: .seconds(120)))
    release.signal()
    await library.completePreparation()
    let current = try await library.pullReview(id: Fixture.id, token: fixture.token)
    #expect(current.metadata.body == "New description")
    #expect(remote.state.withLock { $0.transfers } == 1)
    await library.shutdown()
}

@Test(arguments: [true, false])
func currentOpenRepairsDamagedComparisonsWithoutRedirectingPinnedReads(remove: Bool) async throws {
    let remote = try Remote()
    let fixture = try await CatalogFixture(github: remote.github, transfer: remote)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    await library.observePulls()
    await library.completePreparation()
    let review = try await library.pullReview(id: Fixture.id, token: token)
    let pin = PullDestination(
        id: Fixture.id,
        registration: review.repository.registration,
        comparison: review.diff.id,
        fileID: nil,
        side: nil,
        lines: nil,
    )
    let directory = await library.files(review.repository).directory
    let file = directory.appending(path: review.diff.id)
    if remove {
        try FileManager.default.removeItem(at: file)
    } else {
        try Data("damaged".utf8).write(to: file, options: .atomic)
    }
    await #expect(throws: remove ? Access.missing : Access.stale) {
        try await library.pinnedReview(pin, token: token)
    }
    #expect(remote.state.withLock { $0.transfers } == 1)
    let repaired = try await library.pullReview(id: Fixture.id, token: token)
    #expect(repaired.diff.id == review.diff.id)
    #expect(remote.state.withLock { $0.transfers } == 2)
    #expect(try await library.pinnedReview(pin, token: token).diff.id == review.diff.id)
    await library.shutdown()
}

@Test(.timeLimit(.minutes(1)))
func cancellationWhileWaitingForIncomingRefsPreventsTheNextTransfer() async throws {
    let captures = PullCaptures()
    let (began, signal) = AsyncStream<Void>.makeStream()
    let release = DispatchSemaphore(value: 0)
    defer { release.signal() }
    async let first: Void = captures.run {
        signal.finish()
        guard release.wait(timeout: .now() + 20) == .success else { throw Access.unavailable }
    }
    for await _ in began {}
    let second = Task.immediate {
        try await captures.run {
            Issue.record("Started a transfer after cancellation")
        }
    }
    second.cancel()
    release.signal()
    try await first
    await #expect(throws: CancellationError.self) { try await second.value }
}

@Test(.timeLimit(.minutes(1)))
func aScheduledProbeCannotPublishStackMembershipWithdrawnDuringTheDiscussionRead() async throws {
    let remote = try Remote()
    let listed = Mutex(true)
    let github = GitHubPulls { args in
        if !listed.withLock({ $0 }), args.contains(where: { $0.contains("pullRequests(") }) {
            return Fixture.response(",\"pullRequests\":\(Fixture.page("", more: false, total: 0))")
        }
        return try remote.github.invoke(args)
    }
    let (began, signal) = AsyncStream<Void>.makeStream()
    let release = DispatchSemaphore(value: 0)
    defer { release.signal() }
    let client = GitHubDiscussion(graph: { _ in
        signal.finish()
        guard release.wait(timeout: .now() + 20) == .success else { throw Access.unavailable }
        throw Access.missing
    }, rest: { _ in throw Access.invalid })
    let fixture = try await CatalogFixture(
        github: github,
        discussionClient: client,
        transfer: remote,
    )
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let source = try #require(try await library.pullSources(token: fixture.token).first)
    await library.observePulls()
    let check = Task {
        try await library.checkInbox(
            .init(source: source, number: Fixture.id.number, membership: true),
            token: fixture.token,
            useInventory: true,
        )
    }
    for await _ in began {}
    listed.withLock { $0 = false }
    await library.observePulls(now: .now.advanced(by: .seconds(120)))
    release.signal()
    try await check.value
    let details = await library.state.inbox?.details
    let detail = try #require(details?.values.first)
    #expect(detail.membershipChecked == nil)
    #expect(detail.inaccessible)
    await library.shutdown()
}
