import Foundation
import MrReviewAPI
import MrReviewDocuments
@testable import MrReviewServiceCore
import Testing

/// Use real commits and a controllable GitHub boundary. Moving only the
/// simulated remote head reproduces a push whose acknowledgement was lost.
private final class PublicationFixture {
    let url = "https://github.com/example/project/pull/8"
    let tree: ReviewTree
    let base: String
    var head: String
    var comment = false

    init(tree: ReviewTree) throws {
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
            let nodes = comment && field == "comments" ? [[
                "id": "c",
                "url": url + "#new",
                "body": "Please revisit",
            ]] : []
            let page: [String: Any] = [
                "totalCount": nodes.count,
                "nodes": nodes,
                "pageInfo": ["hasNextPage": false],
            ]
            value = ["data": ["resource": [field: page]]]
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
