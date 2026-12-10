import Foundation
import MrReviewAPI
import MrReviewDocuments
@testable import MrReviewServiceCore
import Synchronization
import Testing

/// Use real commits and a controllable GitHub boundary. Moving only the
/// simulated remote head reproduces a push whose acknowledgement was lost.
private final class PublicationFixture {
    let url: String
    var unresolved = false
    let tree: ReviewTree
    let base: String
    var head: String
    var comment = false

    init(tree: ReviewTree, number: Int = 8) throws {
        url = "https://github.com/example/project/pull/\(number)"
        self.tree = tree
        base = try tree.reference("HEAD")
        head = base
    }

    func invoke(_ args: [String]) throws -> Data {
        let value: [String: Any]
        if args.contains("graphql") {
            let query = try #require(args.first { $0.hasPrefix("query=") })
            let field = query.contains("reviewThreads(") ? "reviewThreads" : query
                .contains("reviews(") ? "reviews" : "comments"
            let nested = query.contains("node(id:")
            let root = nested ? "node" : "resource"
            var nodes: [[String: Any]] = comment && field == "comments" ? [[
                "id": "c",
                "url": url + "#new",
                "body": "Please revisit",
            ]] : []
            if unresolved, field == "reviewThreads" {
                nodes = [["id": "t", "isResolved": false, "isOutdated": true, "path": "file"]]
            } else if unresolved, nested {
                nodes = [["id": "reply", "url": url + "#discussion_r1", "body": "Please revisit"]]
            }
            let page: [String: Any] = [
                "totalCount": nodes.count,
                "nodes": nodes,
                "pageInfo": ["hasNextPage": false],
            ]
            value = ["data": [root: [field: page]]]
        } else if args.last?.contains("/compare/") == true {
            value = ["merge_base_commit": ["sha": base]]
        } else if args.last?.contains("/git/commits/") == true {
            let id = try String(#require(args.last).suffix(40))
            value = try ["sha": id, "tree": ["sha": tree.reference(id + "^{tree}")]]
        } else {
            value = ["html_url": url, "base": ["sha": base], "head": ["sha": head]]
        }
        return try JSONSerialization.data(withJSONObject: value)
    }
}

@Test func clearanceRequiresTheExactSuccessorAndFreshFeedback() throws {
    let root = URL.temporaryDirectory.resolvingSymlinksInPath().appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let series = "2026-12-06-check"
    let folder = root.appending(path: "Plans/" + series)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try Data("# Reviewed\n".utf8).write(to: folder.appending(path: "README.md"))
    let tree = ReviewTree(checkout: root, series: series)
    _ = try tree.git("init", "-q")
    func commit() throws {
        _ = try tree.git("add", "Plans")
        _ = try tree.git(
            "-c",
            "user.name=Fixture",
            "-c",
            "user.email=test@example.invalid",
            "commit",
            "--no-gpg-sign",
            "-m",
            "Review",
        )
    }
    try commit()
    let remote = try PublicationFixture(tree: tree)
    let home = root.appending(path: "private")
    let command = try ClearanceCommand(checkout: root, home: home, series: series) {
        try GitHubReview(
            url: $0,
            invoke: remote.invoke,
        )
    }
    let snapshot = try command.library.withReviewScope(series: series) { $0 }
    let comparison = try command.githubClient(remote.url).inspect().comparison
    let request = ReviewRequest(
        registration: snapshot.registration,
        checkoutEvidence: "Designated fixture",
        fingerprint: snapshot.fingerprint,
        scope: "series",
        criteria: [.init(
            criterion: "Read offline",
            guidanceIDs: [],
            source: "README.md",
            evidence: [],
        )],
        sources: [:],
        links: [.init(url: remote.url, comparison: comparison, dispositions: [:])],
        exclusions: [:],
        unlinkedReason: nil,
        publicationPR: remote.url,
    )
    func report(_ mode: String) throws -> ReviewClearance {
        try JSONDecoder().decode(CheckedReview.self, from: command.check(request, mode: mode))
            .report
    }
    _ = try command.files.exclusive {
        #expect(throws: HostProblem.self) { try command.files.exclusive {} }
    }
    let before = try report("check")
    #expect(before.signOff.status == "clear")
    #expect(before.completion.status != "clear")
    #expect(throws: (any Error).self) { _ = try report("complete") }
    #expect(try report("sign-off").signOff.status == "unknown")
    try commit()
    _ = try report("prepare-push")
    #expect(throws: (any Error).self) { _ = try report("verify") }
    let localShortcut = ReviewRequest(
        registration: request.registration,
        checkoutEvidence: request.checkoutEvidence,
        fingerprint: request.fingerprint,
        scope: request.scope,
        criteria: request.criteria,
        sources: request.sources,
        links: [],
        exclusions: [remote.url: "Attempt to skip the push"],
        unlinkedReason: "Local only",
        publicationPR: remote.url,
    )
    #expect(throws: (any Error).self) { _ = try command.check(localShortcut, mode: "verify") }
    let pending = try #require(try command.files.witness())
    #expect(try command.files.confirmation(for: pending) == nil)
    remote.head = try tree.reference("HEAD")
    remote.comment = true
    #expect(throws: (any Error).self) { _ = try report("verify") }
    let witness = try #require(try command.files.witness())
    #expect(try command.files.confirmation(for: witness) != nil)
    let feedback = try command.githubClient(remote.url).inspect().feedback
    let comment = try #require(feedback.first)
    let updated = ReviewRequest(
        registration: request.registration,
        checkoutEvidence: request.checkoutEvidence,
        fingerprint: request.fingerprint,
        scope: request.scope,
        criteria: request.criteria,
        sources: request.sources,
        links: [.init(url: remote.url, comparison: comparison, dispositions: [
            comment.url: .init(
                fingerprint: comment.fingerprint,
                disposition: "addressed",
                reason: "Answered the follow-up",
            ),
        ])],
        exclusions: [:],
        unlinkedReason: nil,
        publicationPR: request.publicationPR,
    )
    let refreshed = try JSONDecoder().decode(
        CheckedReview.self,
        from: command.check(updated, mode: "verify"),
    )
    #expect(refreshed.report.signOff.status == "clear")
    #expect(refreshed.report.publication.contains(remote.head))

    remote.comment = false
    let verified = try report("verify")
    #expect(verified.signOff.status == "clear")
    #expect(verified.publication.contains(remote.head))
    remote.comment = true
    #expect(try report("check").signOff.status != "clear")
    remote.comment = false
    remote.head = remote.base
    #expect(try report("check").signOff.status != "clear")
    #expect(throws: (any Error).self) { _ = try report("verify") }

    // A different commit can have the same checked tree after a rebase.
    // Keep independent proof that the earlier successor actually landed.
    remote.head = try String(
        decoding: tree
            .git(
                "-c",
                "user.name=Fixture",
                "-c",
                "user.email=test@example.invalid",
                "commit-tree",
                tree.reference("HEAD^{tree}"),
                "-p",
                remote.base,
                "-m",
                "Rebased",
            ),
        as: UTF8.self,
    ).trimmingCharacters(in: .whitespacesAndNewlines)
    #expect(try report("verify").signOff.status == "clear")
    #expect(try ClearanceReports.read(checkout: root, home: home, series: series).signOff
        .status == "clear")
    let claim = folder.appending(path: witness.claim)
    let moved = home.appending(path: "unstaged-claim")
    try FileManager.default.moveItem(at: claim, to: moved)
    #expect(try ClearanceReports.read(checkout: root, home: home, series: series).signOff
        .status == "unknown")
    try FileManager.default.moveItem(at: moved, to: claim)
    try FileManager.default.removeItem(at: command.files.url("witness"))
    #expect(try ClearanceReports.read(checkout: root, home: home, series: series).signOff
        .status == "unknown")
    #expect(try report("check").signOff.status == "unknown")
    #expect(throws: (any Error).self) { _ = try report("verify") }
}

@Test(arguments: [
    true,
    false,
]) func earlierObservedPullRemainsAnObligationAfterItsReferenceDisappears(
    bindFirst: Bool,
) async throws {
    let root = URL.temporaryDirectory.resolvingSymlinksInPath().appending(path: UUID().uuidString)
    defer {
        do { try FileManager.default.removeItem(at: root) }
        catch { Issue.record(error) }
    }
    let series = "2026-12-06-check"
    let folder = root.appending(path: "Plans/" + series)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try Data("# Reviewed\n".utf8).write(to: folder.appending(path: "README.md"))
    let tree = ReviewTree(checkout: root, series: series)
    _ = try tree.git("init", "-q")
    _ = try tree.git("add", "Plans")
    _ = try tree.git(
        "-c",
        "user.name=Fixture",
        "-c",
        "user.email=test@example.invalid",
        "commit",
        "-qm",
        "Initial",
    )
    let first = try PublicationFixture(tree: tree)
    let second = try PublicationFixture(tree: tree, number: 9)
    second.unresolved = true
    let installation = Installation(checkout: root, parent: root.appending(path: "private"))
    var allowSecond = false
    let command = try ClearanceCommand(
        checkout: root,
        home: installation.home,
        series: series,
    ) { url in
        if url == first.url {
            return try GitHubReview(url: url, invoke: first.invoke)
        }
        #expect(allowSecond && url == second.url)
        return try GitHubReview(url: url, invoke: second.invoke)
    }
    let snapshot = try command.library.withReviewScope(series: series) { $0 }
    let comparison = try command.githubClient(first.url).inspect().comparison
    let primary = LinkedReview(url: first.url, comparison: comparison, dispositions: [:])
    let other = LinkedReview(url: second.url, comparison: comparison, dispositions: [:])
    func check(
        _ links: [LinkedReview],
        digest: String?,
        exclusions: [String: String] = [:],
    ) throws -> ReviewClearance {
        let request = ReviewRequest(
            registration: snapshot.registration,
            checkoutEvidence: "Designated fixture",
            fingerprint: snapshot.fingerprint,
            scope: "series",
            criteria: [.init(
                criterion: "Read",
                guidanceIDs: [],
                source: "README.md",
                evidence: [],
            )],
            sources: [:],
            links: links,
            exclusions: exclusions,
            unlinkedReason: nil,
            publicationPR: first.url,
            observedDigest: digest,
        )
        let data = try command.files.exclusive { try command.check(request, mode: "check") }
        return try JSONDecoder().decode(CheckedReview.self, from: data).report
    }
    func paired() throws -> ReviewClearance {
        try ClearanceReports.read(checkout: root, home: installation.home, series: series)
    }
    #expect(try check([primary], digest: nil).signOff.status == "clear")
    #expect(try paired().signOff.status == "clear")

    let id = PullID(repository: "example/project", number: 9)
    let summary = PullSummary(
        id: id,
        title: "",
        baseRef: "main",
        headRef: "topic",
        base: first.base,
        head: first.head,
        draft: false,
        state: "OPEN",
    )
    let revision = UUID().uuidString.lowercased()
    let description = """
    ## Plan
    - Plan: Plans/\(series)
    - Phase: 04a
    - Revision: \(revision)
    - Planning PR: #8
    """
    let removed = PullFile(
        id: "gone",
        status: "D",
        old: PullBlob(path: "Plans/another/page.md", mode: "100644", oid: first.head),
        new: nil,
        additions: 0,
        deletions: 1,
    )
    let pin = PinnedPull(
        metadata: PullMetadata(summary: summary, body: description, stack: [], issue: nil),
        diff: PullDiff(
            id: "diff",
            base: first.base,
            mergeBase: first.base,
            head: first.head,
            files: [removed],
        ),
        focus: [],
    )
    let candidates = pin.associations(repository: id.repository)
    #expect(candidates["another"]?.map(\.url) == [second.url])
    let observed = try #require(candidates[series])
    #expect(Set(observed.map(\.url)) == [first.url, second.url])
    // Discover #9 only in the open list. Never open its comparison. Its
    // reference disappears before late registration in the second case.
    let body = Mutex(description)
    let github = GitHubPulls { arguments in
        var repository: [String: Any] = ["id": "repository", "nameWithOwner": id.repository]
        if arguments.contains(where: { $0.contains("pullRequests(") }) {
            let pull: [String: Any] = [
                "number": 9,
                "title": "Implementation",
                "body": body.withLock { $0 },
                "repository": ["id": "repository"],
                "state": "OPEN",
                "isDraft": false,
                "baseRefName": summary.baseRef,
                "headRefName": summary.headRef,
                "baseRefOid": summary.base,
                "headRefOid": summary.head,
            ]
            repository["pullRequests"] = [
                "totalCount": 1,
                "nodes": [pull],
                "pageInfo": ["hasNextPage": false],
            ] as [String: Any]
        }
        return try JSONSerialization.data(withJSONObject: [
            "data": ["viewer": ["login": "owner", "id": "owner"], "repository": repository],
        ])
    }
    let lock = try #require(try installation.lock())
    let identity = try installation.open(holding: lock, register: true)
    let library = try Library(
        installation: installation,
        identity: identity,
        initialPort: 8787,
        github: github,
    )
    try await library.start(port: 8787)
    let offer = try await JSONDecoder().decode(
        PairingOffer.self,
        from: library.perform(.pair(local: true)),
    )
    let receipt = try await library.redeem(
        ReviewPairRequest(code: offer.code, deviceName: "Reader"),
        on: .local,
    )
    let token = receipt.token
    _ = try await library.perform(.catalog(.enable(id.repository)))
    let register = LocalCommand.catalog(.plan(.register, id.repository, series, nil))
    if bindFirst {
        _ = try await library.perform(register)
    }
    let initial = try await library.pullCatalog(token: token)
    #expect(initial.first?.pulls.map(\.id) == [id])
    if bindFirst {
        #expect(try paired().signOff.status == "unknown")
    } else {
        #expect(try command.files.observations().isEmpty)
    }
    body.withLock { $0 = "No reference now" }
    let subscription = try await library.subscribe(token: token)
    await library.observePulls(now: .now.advanced(by: .seconds(120)))
    let latest = try await library.pullCatalog(token: token)
    #expect(latest.first?.pulls.first?.bodyDigest == digest(Data("No reference now".utf8)))
    if !bindFirst {
        _ = try await library.perform(register)
    }
    // A compatible rollback keeps the current registration, even if review
    // data must be replaced. A write from before revocation can still arrive
    // after restart. The missing reference must still block clearance below.
    let grant = try await library.authorize(token)
    _ = try await library.perform(.revoke(grant.id))
    await library.shutdown()
    withExtendedLifetime(subscription) {}
    _ = try Checkpoints.reset(
        at: installation.store,
        checkout: installation.checkoutIdentity(identity),
        confirm: true,
        holding: lock,
    )
    let reopened = try Library(
        installation: installation,
        identity: installation.open(holding: lock, register: false),
        initialPort: 8787,
        github: github,
    )
    try await reopened.start(port: 8787)
    do {
        _ = try await reopened.dispatch(
            token: token,
            generation: receipt.generation,
            observation: DeviceObservation(app: "1.0 (1)", platform: "ios"),
        ) {
            Issue.record("Dispatched a delayed write from a revoked phone")
            throw Access.invalid
        }
        Issue.record("Accepted a revoked credential")
    } catch Access.revoked {}
    await reopened.shutdown()

    #expect(try paired().signOff.status == "unknown")
    struct Inputs: Decodable {
        let registration: String
        let observed: [ObservedPull]
        let observedDigest: String
    }
    let bytes = try ClearanceCommand.run(
        ["clearance", "inputs", "Plans/" + series],
        installation: installation,
    )
    let inputs = try JSONDecoder().decode(Inputs.self, from: bytes)
    #expect(inputs.registration == snapshot.registration)
    #expect(Set(inputs.observed) == observed)
    let stale = try check([primary], digest: nil, exclusions: [second.url: "Old example"])
    #expect(stale.signOff.status == "unknown")
    let missing = try check([primary], digest: inputs.observedDigest)
    #expect(missing.signOff.unknowns.contains { $0.contains(second.url) })
    #expect(try check(
        [primary],
        digest: inputs.observedDigest,
        exclusions: [second.url: "Unrelated example"],
    ).signOff.status == "clear")
    allowSecond = true
    let blocked = try check([primary, other], digest: inputs.observedDigest)
    #expect(blocked.signOff.status == "blocked")
    #expect(blocked.signOff.blockers.contains { $0.contains(second.url) })
    #expect(try paired().signOff.status == "blocked")
    #expect(try !String(decoding: reviewJSON(paired()), as: UTF8.self).contains("example/project"))

    try ClearanceReports.reset(home: installation.home)
    #expect(try Set(command.files.observations()) == observed)
    #expect(try check([primary], digest: inputs.observedDigest).signOff.status == "unknown")
}
