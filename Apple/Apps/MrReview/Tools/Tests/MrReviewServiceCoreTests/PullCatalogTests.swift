import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Synchronization
import Testing

enum Fixture {
    static let repository = "Example/Reader"
    static let series = "2026-01-01-example"
    static let id = PullID(repository: repository, number: 2)

    static func response(
        _ fields: String = "",
        viewer: String = "user",
        repo: String = "repo",
    ) -> Data {
        Data("""
        {"data":{"viewer":{"login":"owner","id":"\(viewer)"},"repository":{
        "id":"\(repo)","nameWithOwner":"\(repository)"\(fields)}}}
        """.utf8)
    }

    static func pull(
        _ number: Int,
        base: String? = nil,
        state: String = "OPEN",
        repository: String = "repo",
        extra: String = "",
    ) -> String {
        """
        {"repository":{"id":"\(repository)"},"number":\(number),"title":"PR \(number)",
        "state":"\(state)","isDraft":\(number == 2),"baseRefName":"\(base ?? "branch-\(number - 1)")",
        "headRefName":"branch-\(number)","baseRefOid":"\(String(repeating: "a", count: 40))",
        "headRefOid":"\(String(repeating: "b", count: 40))","body":"Summary"\(extra)}
        """
    }

    static func page(_ node: String, more: Bool, total: Int = 2) -> String {
        """
        {"totalCount":\(total),"nodes":[\(node)],"pageInfo":{"hasNextPage":\(more),"endCursor":"next"}}
        """
    }

    static func stack(_ item: String, position: Int, more: Bool) -> Data {
        let entry = "{\"position\":\(position),\"pullRequest\":\(item)}"
        let stack = ",\"stack\":{\"id\":\"stack\",\"entries\":\(page(entry, more: more))}"
        return response(",\"pullRequest\":\(pull(2, extra: stack))")
    }

    static let enabled = EnabledRepository(
        source: PullRepository(
            id: "repo",
            name: repository,
            account: "owner",
            registration: UUID(),
        ),
        viewerID: "user",
    )
}

@Test func pullCatalogChecksEveryPageAndKeepsDrafts() throws {
    let github = GitHubPulls { args in
        guard args.prefix(5) == ["gh", "api", "--hostname", "github.com", "graphql"],
              args.contains("owner=Example"), args.contains("name=Reader")
        else { throw Access.invalid }
        let first = !args.contains("after=next")
        let page = Fixture.page(Fixture.pull(first ? 1 : 2), more: first)
        return Fixture.response(",\"pullRequests\":\(page)")
    }
    let source = try github.identify(Fixture.repository)
    let pulls = try github.open(source).pulls
    #expect(pulls.map(\.id.number) == [1, 2])
    #expect(pulls.last?.draft == true)
}

@Test func incompleteOrTransferredRepositoryCannotLookEmpty() throws {
    let empty = ",\"pullRequests\":{\"totalCount\":0,\"nodes\":[],\"pageInfo\":{\"hasNextPage\":false}}"
    for bytes in [
        Fixture.response(empty, viewer: "replacement"),
        Fixture.response(empty, repo: "replacement"),
        Fixture.response(",\"pullRequests\":\(Fixture.page(Fixture.pull(1), more: false))"),
        Fixture
            .response(",\"pullRequests\":\(Fixture.page(Fixture.pull(1), more: true, total: 20))"),
        Fixture
            .response(
                ",\"pullRequests\":\(Fixture.page(Fixture.pull(1) + "," + Fixture.pull(1), more: false))",
            ),
    ] {
        let github = GitHubPulls { _ in bytes }
        #expect(throws: (any Error).self) { try github.open(Fixture.enabled) }
    }
}

@Test func stackRequiresCompleteStableMembershipAndActualParentRefs() throws {
    enum Case: CaseIterable {
        case valid
        case moved
        case gap
        case retargeted
        case outside
    }
    for scenario in Case.allCases {
        let passes = Mutex(0)
        let github = GitHubPulls { args in
            guard args.contains(where: { $0.contains("entries(") }) else {
                return Fixture.response(",\"pullRequest\":\(Fixture.pull(2))")
            }
            if args.contains("after=next") {
                return Fixture.stack(
                    Fixture.pull(2),
                    position: scenario == .gap ? 3 : 2,
                    more: false,
                )
            }
            let count = passes.withLock { $0 += 1; return $0 }
            let number = scenario == .retargeted ? 3 : 1
            let entry = Fixture.pull(
                number,
                base: scenario == .moved && count > 1 ? "new-parent" : nil,
                repository: scenario == .outside ? "another" : "repo",
            )
            return Fixture.stack(entry, position: 1, more: true)
        }
        let metadata = try github.metadata(Fixture.enabled, number: 2)
        #expect(metadata.summary.id == Fixture.id)
        #expect(metadata.body == "Summary")
        if scenario == .valid {
            #expect(metadata.stack.map(\.id.number) == [1, 2])
            #expect(metadata.issue == nil)
            #expect(passes.withLock { $0 } == 2)
        } else {
            #expect(metadata.stack.isEmpty)
            #expect(metadata.issue != nil)
        }
    }
}

private func retargetedStack(parentState: String, childBase: String) throws -> PullMetadata {
    let parent = Fixture.pull(418, base: "main", state: parentState)
    let child = Fixture.pull(458, base: childBase)
    let entries = """
    {"position":1,"pullRequest":\(parent)},{"position":2,"pullRequest":\(child)}
    """
    let page = Fixture.page(entries, more: false)
    let stack = #","stack":{"id":"stack","entries":\#(page)}"#
    let github = GitHubPulls { args in
        let membership = args.contains { $0.contains("entries(") }
        let target = Fixture.pull(458, base: childBase, extra: membership ? stack : "")
        return Fixture.response(#","pullRequest":\#(target)"#)
    }
    return try github.metadata(Fixture.enabled, number: 458)
}

@Test func childRetargetedToMergedParentsBaseKeepsVerifiedStackHistory() throws {
    let metadata = try retargetedStack(parentState: "MERGED", childBase: "main")
    #expect(metadata.issue == nil)
    #expect(metadata.stack.map(\.id.number) == [418, 458])
    #expect(metadata.stack.map(\.state) == ["MERGED", "OPEN"])
}

@Test(arguments: [("OPEN", "main"), ("CLOSED", "main"), ("MERGED", "unrelated")])
func retargetingWithoutAMatchingMergeKeepsOnlyTheSelectedReview(
    parentState: String,
    childBase: String,
) throws {
    let metadata = try retargetedStack(parentState: parentState, childBase: childBase)
    #expect(metadata.summary.id.number == 458)
    #expect(metadata.stack.isEmpty)
    #expect(metadata.issue != nil)
}

@Test func changedAccountDuringStackReadCannotReturnEvenTheSelectedTitle() throws {
    let count = Mutex(0)
    let github = GitHubPulls { _ in
        let next = count.withLock { $0 += 1; return $0 }
        return Fixture.response(
            ",\"pullRequest\":\(Fixture.pull(2))",
            viewer: next == 1 ? "user" : "replacement",
        )
    }
    #expect(throws: GitHubPulls.AccountChanged.self) { try github.metadata(
        Fixture.enabled,
        number: 2,
    ) }
}

struct CatalogFixture {
    let root: URL
    let checkout: URL
    let library: Library
    let token: String

    init(
        github: GitHubPulls,
        diagnostics: Diagnostics = .system,
        discussionClient: GitHubDiscussion = GitHubDiscussion(),
        model: (any AnswerModel)? = nil,
        transfer: any PullGitTransfer = GitHubTransfer(),
    ) async throws {
        root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        checkout = root.appending(path: "checkout")
        let page = checkout.appending(path: "Plans/\(Fixture.series)/README.md")
        try FileManager.default.createDirectory(
            at: page.deletingLastPathComponent(),
            withIntermediateDirectories: true,
        )
        try Data("# Example\n".utf8).write(to: page)
        let git = Process()
        git.executableURL = URL(filePath: "/usr/bin/git")
        git.arguments = ["init", "-q", checkout.path]
        try git.run()
        git.waitUntilExit()
        guard git.terminationStatus == 0 else { throw Access.unavailable }
        let installation = Installation(checkout: checkout, parent: root.appending(path: "private"))
        let lock = try #require(try installation.lock())
        let identity = try installation.open(holding: lock, register: true)
        library = try Library(
            installation: installation,
            identity: identity,
            initialPort: 8787,
            diagnostics: diagnostics,
            model: model,
            discussionClient: discussionClient,
            github: github,
            transfer: transfer,
        )
        try await library.start(port: 8787)
        let data = try await library.perform(.pair(local: true))
        let offer = try JSONDecoder().decode(PairingOffer.self, from: data)
        token = try await library.redeem(
            ReviewPairRequest(code: offer.code, deviceName: "Reader"),
            on: .local,
        ).token
        _ = try await library.perform(.catalog(.enable(Fixture.repository)))
    }
}

@Test func registrationIsExplicitRepeatableAndNeverFollowsAReplacement() async throws {
    let fixture = try await CatalogFixture(github: GitHubPulls { _ in Fixture.response() })
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let plan = try #require(await library.summaries.first)
    #expect(try await library
        .boundPlan(repository: Fixture.repository, series: Fixture.series) == nil)
    let invalid = LocalCommand.catalog(.plan(
        .register,
        Fixture.repository,
        Fixture.series,
        UUID().uuidString,
    ))
    await #expect(throws: (any Error).self) { try await library.perform(invalid) }
    #expect(try await library
        .boundPlan(repository: Fixture.repository, series: Fixture.series) == nil)
    let bind = LocalCommand.catalog(.plan(.register, Fixture.repository, Fixture.series, nil))
    let first = try await library.perform(bind)
    let version = await library.pullBindingVersion
    #expect(try await library.perform(bind) == first)
    #expect(await library.pullBindingVersion == version)
    #expect(try await library
        .boundPlan(repository: Fixture.repository, series: Fixture.series) == plan.id)
    let path = fixture.checkout.appending(path: "Plans/\(Fixture.series)")
    let copy = fixture.root.appending(path: "moved")
    try FileManager.default.moveItem(at: path, to: copy)
    try FileManager.default.copyItem(at: copy, to: path)
    try await library.refresh()
    await #expect(throws: Access.stale) { try await library.perform(bind) }
    _ = try await library.perform(.catalog(.plan(.retire, Fixture.repository, Fixture.series, nil)))
    _ = try await library.perform(bind)
    let replacement = try await library.boundPlan(
        repository: Fixture.repository,
        series: Fixture.series,
    )
    #expect(replacement != nil && replacement != plan.id)
    _ = try await library.perform(.catalog(.retire(Fixture.repository)))
    #expect(try await library.pullSources(token: fixture.token).isEmpty)
    #expect(await library.summaries.first?.id == replacement)
    await library.shutdown()
}

@Test func delayedGitHubReadRechecksTheDeviceAndRepositoryGeneration() async throws {
    for revoke in [false, true] {
        let (started, signal) = AsyncStream<Void>.makeStream()
        let release = DispatchSemaphore(value: 0)
        let github = GitHubPulls { args in
            if args.contains(where: { $0.contains("pullRequests(") }) {
                signal.yield()
                signal.finish()
                guard release.wait(timeout: .now() + 20) == .success
                else { throw Access.unavailable }
                return Fixture
                    .response(
                        ",\"pullRequests\":\(Fixture.page(Fixture.pull(1), more: false, total: 1))",
                    )
            }
            return Fixture.response()
        }
        let fixture = try await CatalogFixture(github: github)
        defer { try? FileManager.default.removeItem(at: fixture.root) }
        let library = fixture.library
        async let result = library.pullCatalog(token: fixture.token)
        for await _ in started {
            break
        }
        if revoke {
            let grant = try await library.authorize(fixture.token)
            _ = try await library.perform(.revoke(grant.id))
        } else {
            _ = try await library.perform(.catalog(.retire(Fixture.repository)))
            _ = try await library.perform(.catalog(.enable(Fixture.repository)))
        }
        release.signal()
        do {
            _ = try await result
            Issue.record("The old read returned a title after authority changed.")
        } catch let error as Access {
            #expect(error == (revoke ? .revoked : .stale))
        }
        await library.shutdown()
    }
}

@Test func pauseKeepsTheReviewAndDraftWhileItsPageIsMissing() async throws {
    let fixture = try await CatalogFixture(github: GitHubPulls { _ in Fixture.response() })
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let id = try #require(await library.summaries.first?.id)
    let draft = ReviewDraft(
        draftID: UUID().uuidString.lowercased(),
        versionID: UUID().uuidString.lowercased(),
        parentVersionID: nil,
        payload: Data("unfinished".utf8),
    )
    _ = try await library.apply(id: id, token: fixture.token, change: .save(draft))
    let paused = try await library.perform(.maintenance(.pause(Fixture.series)))
    let status = try #require(JSONSerialization.jsonObject(with: paused) as? [String: Any])
    let pauseID = try #require((status["pauseID"] as? String).flatMap(UUID.init(uuidString:)))
    let page = fixture.checkout.appending(path: "Plans/\(Fixture.series)/README.md")
    try FileManager.default.removeItem(at: page)
    let inventory = try await library.changes(token: fixture.token, since: nil)
    #expect(inventory.reviews.first?.id == id)
    #expect(inventory.reviews.first?.issue?.contains("Paused") == true)
    await #expect(throws: (any Error).self) {
        try await library.apply(
            id: id,
            token: fixture.token,
            change: .remove(draftID: draft.draftID, versionID: draft.versionID),
        )
    }
    try Data("# Restored".utf8).write(to: page)
    _ = try await library.perform(.maintenance(.resume(Fixture.series, pauseID)))
    #expect(try await library.drafts(id: id, token: fixture.token) == [draft])
    await library.shutdown()
}

@Test(.timeLimit(
    .minutes(1),
)) func discoveryStartsBeforeSubscriptionAndReportsBodyEditsPushesAndFailures() async throws {
    let count = Mutex(0)
    let github = GitHubPulls { args in
        guard args.contains(where: { $0.contains("pullRequests(") && $0.contains("body") }) else {
            return Fixture.response()
        }
        let pass = count.withLock { $0 += 1; return $0 }
        if pass == 4 {
            throw Access.unavailable
        }
        var item = Fixture.pull(2)
        if pass >= 2 {
            item = item.replacingOccurrences(of: "Summary", with: "Revised")
        }
        if pass >= 3 {
            item = item.replacingOccurrences(
                of: String(repeating: "b", count: 40),
                with: String(repeating: "c", count: 40),
            )
        }
        return Fixture.response(",\"pullRequests\":\(Fixture.page(item, more: false, total: 1))")
    }
    let fixture = try await CatalogFixture(github: github)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    await library.observePulls()
    #expect(count.withLock { $0 } == 1)
    async let desktop = library.pullCatalog(token: token)
    async let phone = library.pullCatalog(token: token)
    let initial = try await desktop
    #expect(try await phone == initial)
    let original = try #require(initial.first?.pulls.first)
    var first = try await library.subscribe(token: token).makeAsyncIterator()
    var second = try await library.subscribe(token: token).makeAsyncIterator()
    _ = await first.next()
    _ = await second.next()
    for pass in 2 ... 5 {
        await library.observePulls(now: .now.advanced(by: .seconds(120)))
        #expect(await first.next() != nil)
        #expect(await second.next() != nil)
        let listings = try await library.pullCatalog(token: token)
        let listing = try #require(listings.first)
        #expect(count.withLock { $0 } == pass)
        if pass == 4 {
            #expect(listing.issue != nil)
            #expect(listing.pulls.isEmpty)
            #expect(listing.details == nil)
        } else {
            #expect(listing.issue == nil)
            let latest = try #require(listing.pulls.first)
            #expect(latest.bodyDigest != original.bodyDigest)
            #expect((latest.head == original.head) == (pass == 2))
        }
    }
    await library.shutdown()
}

@Test func accessFailureInvalidatesOtherPinnedReadsInTheRepository() async throws {
    // Keep the lease valid so only the other PR's denial can invalidate it.
    let instant = ContinuousClock.now
    let denied = Mutex(false)
    let calls = Mutex(0)
    let github = GitHubPulls { _ in
        calls.withLock { $0 += 1 }
        if denied.withLock({ $0 }) {
            throw Access.denied
        }
        return Fixture.response(",\"pullRequest\":\(Fixture.pull(1))")
    }
    let discovery = PullDiscovery(github: github, accessTime: { instant })
    try await discovery.verify(Fixture.enabled, number: 1)
    try await discovery.verify(Fixture.enabled, number: 1)
    #expect(calls.withLock { $0 } == 1)

    denied.withLock { $0 = true }
    await #expect(throws: Access.denied) { try await discovery.verify(Fixture.enabled, number: 2) }
    await #expect(throws: Access.denied) { try await discovery.verify(Fixture.enabled, number: 1) }
    #expect(calls.withLock { $0 } == 3)
}

@Test func aSlowAccessCheckDoesNotExtendTheLease() async throws {
    let start = ContinuousClock.now
    let clock = Mutex(start)
    let github = GitHubPulls { _ in
        try clock.withLock { now in
            guard now == start else { throw Access.denied }
            now = start.advanced(by: .seconds(30))
        }
        return Fixture.response(",\"pullRequest\":\(Fixture.pull(1))")
    }
    let discovery = PullDiscovery(github: github, accessTime: { clock.withLock { $0 } })
    try await discovery.verify(Fixture.enabled, number: 1)
    await #expect(throws: Access.denied) { try await discovery.verify(Fixture.enabled, number: 1) }
}

@Test func pinnedReaderSurvivesBodyEditsAndRejectsRetiredLinks() async throws {
    let git = try GitFixture()
    let directory = "Plans/\(Fixture.series)"
    try FileManager.default.createDirectory(
        at: git.tree.checkout.appending(path: directory),
        withIntermediateDirectories: true,
    )
    try git.write(directory + "/README.md", "one\n")
    let base = try git.commit("refs/heads/branch-1")
    try git.write(directory + "/README.md", "two\n")
    let head = try git.commit("refs/pull/2/head")
    let body = Mutex("First proposal")
    let github = GitHubPulls { _ in
        let item = Fixture.pull(2)
            .replacingOccurrences(of: String(repeating: "a", count: 40), with: base)
            .replacingOccurrences(of: String(repeating: "b", count: 40), with: head)
            .replacingOccurrences(of: "Summary", with: body.withLock { $0 })
        return Fixture.response(",\"pullRequest\":\(item)")
    }
    let fixture = try await CatalogFixture(
        github: github,
        transfer: FixtureTransfer(source: git.tree.checkout, media: Data()),
    )
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    let register = LocalCommand.catalog(.plan(.register, Fixture.repository, Fixture.series, nil))
    _ = try await library.perform(register)
    let first = try await library.pullReview(id: Fixture.id, token: token)
    let plan = try #require(first.plans.first?.destination)
    let association = try #require(plan.association)
    #expect(ReviewDestination(url: plan.url) == plan)
    try await library.checkAssociation(association, reviewID: plan.reviewID, token: token)
    let documents = await library.documents
    let revision = try documents.record(
        series: Fixture.series,
        request: documents.prepare(series: Fixture.series),
        title: "Named review",
        author: "Reviewer",
        explanation: "Capture README.md before the next edit.",
    )
    let historical = ProgressReview.plan(ReviewDestination(
        reviewID: plan.reviewID,
        pageID: plan.pageID,
        revision: revision.id,
        association: association,
    ))
    #expect(try await !library.progress(historical, token: token).current)
    #expect(try await library.progress(.plan(plan), token: token).current)
    let file = try #require(first.diff.files.first)
    let link = PullDestination(
        id: Fixture.id,
        registration: first.repository.registration,
        comparison: first.diff.id,
        fileID: file.id,
        side: .new,
        lines: 1 ... 1,
    )
    let read = PullRead(
        id: link.id,
        registration: link.registration,
        comparison: link.comparison,
        fileID: file.id,
    )
    body.withLock { $0 = "Revised proposal" }
    let latest = try await library.pullReview(id: Fixture.id, token: token)
    #expect(latest.diff.id != first.diff.id)
    #expect(latest.metadata.body == "Revised proposal")
    #expect(try await library.pinnedReview(link, token: token).metadata.body == "First proposal")
    let patch = try await library.pullPatch(read, context: 3, token: token)
    #expect(patch.lines.map(\.kind) == [.header, .deletion, .addition])
    await #expect(throws: Access.self) { try await library.pullPatch(
        read,
        context: 3,
        token: "invalid",
    ) }
    _ = try await library.perform(.catalog(.plan(.retire, Fixture.repository, Fixture.series, nil)))
    _ = try await library.perform(register)
    #expect(try await library
        .boundPlan(repository: Fixture.repository, series: Fixture.series) == plan.reviewID)
    await #expect(throws: Access.stale) {
        try await library.checkAssociation(association, reviewID: plan.reviewID, token: token)
    }
    await #expect(throws: Access.stale) {
        try await library.progress(historical, token: token)
    }
    let delayed = DiscussionMutation(
        action: .resolve(threadID: "old", expected: "old"),
        association: association,
    )
    do {
        _ = try await library.apply(id: plan.reviewID, token: token, mutation: delayed)
        Issue.record("A retired PR destination accepted a queued operation.")
    } catch let DiscussionError.conflict(reason) {
        #expect(reason.contains("reopen"))
    }
    _ = try await library.perform(.catalog(.retire(Fixture.repository)))
    _ = try await library.perform(.catalog(.enable(Fixture.repository)))
    await #expect(throws: Access.stale) { try await library.pinnedReview(link, token: token) }
    await #expect(throws: Access.stale) {
        try await library.pullPatch(read, context: 3, token: token)
    }
    await library.shutdown()
}

@Test func deniedRegistrationSurvivesRestartAndNeedsAnExplicitNewGeneration() async throws {
    let viewer = Mutex("user")
    let github = GitHubPulls { args in
        let identity = viewer.withLock { $0 }
        if args.contains(where: { $0.contains("pullRequests(") }) {
            return Fixture.response(
                ",\"pullRequests\":\(Fixture.page(Fixture.pull(2), more: false, total: 1))",
                viewer: identity,
            )
        }
        return Fixture.response(viewer: identity)
    }
    let fixture = try await CatalogFixture(github: github)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let token = fixture.token
    let library = fixture.library
    let original = try #require(try await library.pullSources(token: token).first)
    _ = try await library.perform(.catalog(.plan(
        .register,
        Fixture.repository,
        Fixture.series,
        nil,
    )))
    viewer.withLock { $0 = "replacement" }
    let denied = try #require(try await library.pullCatalog(token: token).first)
    #expect(denied.denied && denied.pulls.isEmpty && denied.issue != nil)
    #expect(denied.details == nil)
    #expect(try await library.pullSources(token: token).isEmpty)
    await #expect(throws: Access.denied) {
        try await library.pullSource(id: Fixture.id, token: token)
    }
    await library.shutdown()
    let installation = Installation(
        checkout: fixture.checkout,
        parent: fixture.root.appending(path: "private"),
    )
    let lock = try #require(try installation.lock())
    let identity = try installation.open(holding: lock, register: false)
    let reopened = try Library(
        installation: installation,
        identity: identity,
        initialPort: 8787,
        github: github,
    )
    try await reopened.start(port: 8787)
    viewer.withLock { $0 = "user" }
    #expect(try await reopened.pullSources(token: token).isEmpty)
    #expect(try await reopened.pullCatalog(token: token).first?.denied == true)
    _ = try await reopened.perform(.catalog(.enable(Fixture.repository)))
    let replacement = try #require(try await reopened.pullSources(token: token).first)
    #expect(original.registration != replacement.registration)
    #expect(try await reopened
        .boundPlan(repository: Fixture.repository, series: Fixture.series) != nil)
    #expect(try await reopened.pullCatalog(token: token).first?.pulls.first?.id == Fixture.id)
    await reopened.shutdown()
}

@Test func denialOnDirectOpenBeforeInventoryAlsoWithdrawsTheSource() async throws {
    let github = GitHubPulls { args in
        if args.contains(where: { $0.contains("pullRequest(") }) {
            return Data(
                #"{"errors":[{"type":"NOT_FOUND","path":["repository"]}],"data":{"repository":null}}"#
                    .utf8,
            )
        }
        return Fixture.response()
    }
    let fixture = try await CatalogFixture(github: github)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    await #expect(throws: Access.denied) {
        try await fixture.library.pullMetadata(id: Fixture.id, token: fixture.token)
    }
    #expect(try await fixture.library.pullSources(token: fixture.token).isEmpty)
    #expect(try await fixture.library.pullCatalog(token: fixture.token).first?.denied == true)
    await fixture.library.shutdown()
}

@Test func unavailableGitHubDoesNotProveLossOfAccess() {
    for failure in [
        #"{"errors":[{"type":"RATE_LIMITED"}]}"#,
        #"{"errors":[{"type":"NOT_FOUND","path":["repository","pullRequest"]}]}"#,
        #"{"message":"API rate limit exceeded"}"#,
        "timed out",
    ] {
        #expect(!GitHubPulls.denied(Data(failure.utf8)))
    }
    #expect(GitHubPulls
        .denied(Data(#"{"errors":[{"type":"FORBIDDEN","path":["repository"]}]}"#.utf8)))
    #expect(GitHubPulls.denied(Data(#"{"message":"Bad credentials"}"#.utf8)))
}

@Test(arguments: [false, true])
func switchingGitHubAccountsWithdrawsTheOtherEnabledRepositoriesToo(partial: Bool) async throws {
    let github = GitHubPulls { args in
        if args.contains("name=Second") {
            return Data(
                #"{"data":{"viewer":{"login":"owner","id":"user"},"repository":{"id":"another","nameWithOwner":"Example/Second"}}}"#
                    .utf8,
            )
        }
        if args.contains(where: { $0.contains("pullRequest(") }) {
            if partial {
                return Data("""
                {"data":{"viewer":{"id":"replacement","login":"owner"},"repository":null},
                 "errors":[{"type":"NOT_FOUND","path":["repository"]}]}
                """.utf8)
            }
            return Fixture.response(",\"pullRequest\":\(Fixture.pull(2))", viewer: "replacement")
        }
        return Fixture.response()
    }
    let fixture = try await CatalogFixture(github: github)
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    _ = try await fixture.library.perform(.catalog(.enable("Example/Second")))
    #expect(try await fixture.library.pullSources(token: fixture.token).count == 2)
    await #expect(throws: Access.denied) {
        try await fixture.library.verifyPullAccess(id: Fixture.id, token: fixture.token)
    }
    #expect(try await fixture.library.pullSources(token: fixture.token).isEmpty)
    await fixture.library.shutdown()
}

@Test func pullListingKeepsCategoryCountsAndFocusWithoutOpeningTheComparison() async throws {
    let focus = (1 ... 10).map { "- Check step \($0)" }.joined(separator: "\n")
    let body = """
    ## Change counts

    | Category | Files | Lines added | Lines deleted | Binary files |
    | --- | ---: | ---: | ---: | ---: |
    | App code | 1 | 5 | 2 | 0 |
    | Snapshots added | 1 | 0 | 0 | 1 |
    | **Total** | 2 | 5 | 2 | 1 |

    ## Review focus

    \(focus)
    """
    let encoded = try String(decoding: JSONEncoder().encode(body), as: UTF8.self)
    let github = GitHubPulls { args in
        guard args.contains(where: { $0.contains("pullRequests(") }) else {
            return Fixture.response()
        }
        let item = Fixture.pull(2, extra: #","changedFiles":2,"additions":8,"deletions":2"#)
            .replacingOccurrences(of: #""Summary""#, with: encoded)
        return Fixture.response(",\"pullRequests\":\(Fixture.page(item, more: false, total: 1))")
    }
    let host = try await CatalogFixture(github: github)
    defer { try? FileManager.default.removeItem(at: host.root) }
    let listing = try #require(await host.library.pullCatalog(token: host.token).first)
    let details = try #require(listing.details?[2])
    #expect(details.changes?.categories.map(\.category) == ["App code", "Snapshots added"])
    #expect(details.changes?.total.additions == 5)
    #expect(details.changes?.total.binary == 1)
    #expect(details.focus.first == "Check step 1")
    #expect(details.focusCount == 10)
    #expect(details.focus.count < 10)
    await host.library.shutdown()
}

@Test func listingTotalsNeverChangePinnedComparisonInputs() throws {
    func inventory(_ counts: String) throws -> GitHubPulls.Inventory {
        let github = GitHubPulls { _ in
            let item = Fixture.pull(2, extra: #","timelineItems":{"nodes":[]}"# + counts)
            let page = Fixture.page(item, more: false, total: 1)
            return Fixture.response(",\"pullRequests\":\(page)")
        }
        return try github.open(Fixture.enabled)
    }
    let partial = try inventory(#","changedFiles":1,"deletions":2"#)
    let complete = try inventory(#","changedFiles":1,"deletions":2,"additions":0"#)
    #expect(partial.details[2]?.changes == nil)
    #expect(complete.details[2]?.changes?.total.additions == 0)
    let pin = try #require(complete.metadata[2])
    #expect(partial.metadata[2] == pin)
}

@Test func onlyCompleteConsistentStackOutlinesCanPrepareAComparison() throws {
    let timeline = #","timelineItems":{"nodes":[]}"#
    let stack = #","outline":{"id":"s","entries":{"totalCount":2,"nodes":[{"position":1,"pullRequest":{"number":1,"repository":{"id":"repo"}}},{"position":2,"pullRequest":{"number":2,"repository":{"id":"repo"}}}]}}"#
    for consistent in [true, false] {
        let github = GitHubPulls { args in
            guard args.contains(where: { $0.contains("outline: stack") })
            else { throw Access.invalid }
            let first = Fixture.pull(1, extra: timeline + stack)
            let second = Fixture.pull(2, extra: timeline + (consistent ? stack : ""))
            let page = Fixture.page(first + "," + second, more: false)
            return Fixture.response(",\"pullRequests\":\(page)")
        }
        let inventory = try github.open(Fixture.enabled)
        #expect(inventory.pulls.count == 2)
        for number in [1, 2] {
            #expect(inventory.details[number]?.stack == (consistent ? [1, 2] : []))
        }
        if consistent {
            #expect(inventory.metadata[2]?.stack == inventory.pulls)
            #expect(inventory.metadata[1]?.stack == inventory.pulls)
        } else {
            #expect(inventory.metadata.isEmpty)
        }
    }
}

@Test func unavailableStackFieldKeepsTheListingButRequiresTargetedOpening() throws {
    let github = GitHubPulls { args in
        if args.contains(where: { $0.contains("outline: stack") }) {
            return Data(#"{"errors":[{"extensions":{"fieldName":"stack"}}]}"#.utf8)
        }
        guard args.contains(where: {
            $0.contains("changedFiles") && $0.contains("additions") && $0.contains("deletions")
        }) else { throw Access.invalid }
        let fields = #","timelineItems":{"nodes":[]},"changedFiles":3,"additions":11,"deletions":0"#
        let item = Fixture.pull(2, extra: fields).replacingOccurrences(
            of: "Summary",
            with: #"## Change counts\n\nPending\n\n## Review focus\n\n- Check drafts"#,
        )
        return Fixture.response(",\"pullRequests\":\(Fixture.page(item, more: false, total: 1))")
    }
    let inventory = try github.open(Fixture.enabled)
    #expect(inventory.pulls.map(\.id) == [Fixture.id])
    #expect(inventory.metadata.isEmpty)
    let details = try #require(inventory.details[2])
    #expect(details.stack.isEmpty)
    #expect(details.focus == ["Check drafts"])
    #expect(details.changes == PullChangeCounts(
        categories: [],
        total: PullChangeCount(category: "Total", files: 3, additions: 11, deletions: 0),
    ))
}
