import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

private final class Remote: PullGitTransfer {
    struct State {
        var head: String
        var secondHead: String?
        var body = "Summary"
        var calls = 0
        var transfers = 0
        var beforeListing: @Sendable () throws -> Void = {}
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

    func addSecondPull() throws -> String {
        let head = try git.withLock { git in
            try git.write("another", "another PR\n")
            return try git.commit("refs/pull/3/head")
        }
        state.withLock { $0.secondHead = head }
        return head
    }

    var github: GitHubPulls {
        GitHubPulls { args in
            let snapshot = self.state.withLock { $0.calls += 1; return $0 }
            func item(_ number: Int, head: String) -> String {
                Fixture.pull(
                    number,
                    base: "branch-1",
                    extra: #","timelineItems":{"nodes":[]},"outline":null"#,
                )
                .replacingOccurrences(of: String(repeating: "a", count: 40), with: self.base)
                .replacingOccurrences(of: String(repeating: "b", count: 40), with: head)
                .replacingOccurrences(of: "Summary", with: snapshot.body)
            }
            let first = item(2, head: snapshot.head)
            if args.contains(where: { $0.contains("pullRequests(") }) {
                try snapshot.beforeListing()
                var items = [first]
                if let head = snapshot.secondHead {
                    items.append(item(3, head: head))
                }
                let page = Fixture.page(
                    items.joined(separator: ","),
                    more: false,
                    total: items.count,
                )
                return Fixture.response(",\"pullRequests\":\(page)")
            }
            return Fixture.response(",\"pullRequest\":\(first)")
        }
    }

    func fetch(root: URL, repository: String, request: PullGitFetch) throws {
        let before = state.withLock { $0.transfers += 1; return $0.beforeFetch }
        try before()
        let source = git.withLock { $0.tree.checkout }
        try FixtureTransfer(source: source, media: Data())
            .fetch(root: root, repository: repository, request: request)
    }

    func image(root _: URL, repository _: String, pointer _: Data) throws -> Data {
        throw Access.invalid
    }
}

extension CatalogFixture {
    fileprivate func reopen(remote: Remote) async throws -> Library {
        let installation = Installation(
            checkout: checkout,
            parent: root.appending(path: "private"),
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
        return reopened
    }
}

extension Library {
    /// Start on the library actor so the reader reaches the in-flight
    /// capture before the test releases the transfer.
    fileprivate func startOpening(token: String, fresh: Bool = false) -> Task<PullReview, Error> {
        Task.immediate { try await pullReview(id: Fixture.id, token: token, fresh: fresh) }
    }

    fileprivate func completePreparation() async {
        await preparation.worker?.value
    }
}

@Test(.timeLimit(.minutes(1)))
func chatOpenRequiresAListingStartedAfterTheTapEvenDuringAPoll() async throws {
    let remote = try Remote()
    let fixture = try await CatalogFixture(github: remote.github, transfer: remote)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    await library.observePulls()
    let first = try await library.pullReview(id: Fixture.id, token: token)

    // Hold an observation that has already seen the old head. A normal inbox
    // open can still use that head, but the tap must wait for a later read.
    let (began, signal) = AsyncStream<Void>.makeStream()
    let release = DispatchSemaphore(value: 0)
    defer { release.signal() }
    remote.state.withLock {
        $0.beforeListing = {
            signal.finish()
            guard release.wait(timeout: .now() + 20) == .success else { throw Access.unavailable }
        }
    }
    async let poll: Void = library.observePulls(now: .now.advanced(by: .seconds(120)))
    for await _ in began {}
    let next = try remote.git.withLock { git in
        try git.write("file", "third\n")
        return try git.commit("refs/pull/2/head")
    }
    remote.state.withLock {
        $0.head = next
        $0.beforeListing = {}
    }
    #expect(try await library.pullReview(id: Fixture.id, token: token).diff.head == first.diff.head)
    let opening = await library.startOpening(token: token, fresh: true)
    release.signal()
    await poll
    #expect(try await opening.value.diff.head == next)
    #expect(try await library.pullReview(id: Fixture.id, token: token).diff.head == next)
    await library.shutdown()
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

    let reopened = try await fixture.reopen(remote: remote)
    let restored = try await reopened.pullReview(id: Fixture.id, token: token)
    #expect(restored.diff.id == revised.diff.id)
    #expect(remote.state.withLock { $0.calls } == initialCalls + 2)
    #expect(remote.state.withLock { $0.transfers } == 1)
    await reopened.shutdown()
}

@Test func directOpenSharesTheInitialFetchWithDiscovery() async throws {
    let remote = try Remote()
    let head = try remote.addSecondPull()
    let fixture = try await CatalogFixture(github: remote.github, transfer: remote)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library

    // PR 2 is listed first. Fetching PR 3 brings in its ancestor PR 2 as well.
    let selected = PullID(repository: Fixture.repository, number: 3)
    let opened = try await library.pullReview(id: selected, token: fixture.token)
    #expect(opened.diff.head == head)
    await library.completePreparation()
    #expect(await library.preparation.ready.count == 2)
    #expect(remote.state.withLock { $0.transfers } == 1)
    await library.shutdown()
}

@Test(.timeLimit(.minutes(1)))
func openingAnotherPullFinishesWhileTheSpeculativeTransferIsBlocked() async throws {
    let remote = try Remote()
    let head = try remote.addSecondPull()
    let (began, signal) = AsyncStream<Void>.makeStream()
    let release = DispatchSemaphore(value: 0)
    defer { release.signal() }
    remote.state.withLock {
        $0.beforeFetch = {
            signal.finish()
            guard release.wait(timeout: .now() + 20) == .success else {
                Issue.record("Opening PR 3 waited for the speculative fetch of PR 2")
                throw Access.unavailable
            }
        }
    }
    let fixture = try await CatalogFixture(github: remote.github, transfer: remote)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    await library.observePulls()
    for await _ in began {}
    remote.state.withLock { $0.beforeFetch = {} }
    let selected = PullID(repository: Fixture.repository, number: 3)
    let opened = try await library.pullReview(id: selected, token: fixture.token)
    #expect(opened.diff.head == head)
    release.signal()
    await library.completePreparation()
    #expect(remote.state.withLock { $0.transfers } == 2)
    await library.shutdown()
}

@Test func discoveryWarmsOnlyTheFirstTextPatchIncludingAfterRestart() async throws {
    let remote = try Remote()
    let head = try remote.git.withLock { git in
        try git.write("a.png", "image")
        try git.write("binary", "binary\0bytes")
        try git.write("empty", "")
        try git.write("last", "later text\n")
        return try git.commit("refs/pull/2/head")
    }
    remote.state.withLock { $0.head = head }
    let fixture = try await CatalogFixture(github: remote.github, transfer: remote)
    defer { try? FileManager.default.removeItem(at: fixture.root) }

    func check(_ library: Library) async throws {
        await library.observePulls()
        await library.completePreparation()
        let source = try await library.pullSource(id: Fixture.id, token: fixture.token)
        let files = await library.files(source)
        let comparison = try #require(await library.preparation.ready.values.first)
        let pin = try files.read(comparison, id: Fixture.id)
        #expect(pin.diff.files.map(\.path) == ["a.png", "binary", "empty", "file", "last"])
        for file in pin.diff.files {
            let target = PullRead(
                id: Fixture.id,
                registration: source.registration,
                comparison: comparison,
                fileID: file.id,
            )
            // A miss must be observable without accidentally warming the cache.
            func cached() throws -> PullPatch {
                try files.patches.read(target, context: 3) { throw Access.missing }
            }
            if file.path == "file" {
                #expect(try cached().lines.map(\.kind) == [.header, .deletion, .addition])
            } else {
                #expect(throws: Access.missing) { try cached() }
            }
        }
        await library.shutdown()
    }
    try await check(fixture.library)
    let reopened = try await fixture.reopen(remote: remote)
    try await check(reopened)
    #expect(remote.state.withLock { $0.transfers } == 1)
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
    let opening = await library.startOpening(token: fixture.token)
    release.signal()
    let current = try await opening.value
    await library.completePreparation()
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
    #expect(remote.state.withLock { $0.transfers } == 1)
    #expect(try await library.pinnedReview(pin, token: token).diff.id == review.diff.id)
    await library.shutdown()
}

@Test(.timeLimit(.minutes(1)))
func cancellationWhileWaitingForACaptureLanePreventsTheNextTransfer() async throws {
    let captures = PullCaptures(label: "test")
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
