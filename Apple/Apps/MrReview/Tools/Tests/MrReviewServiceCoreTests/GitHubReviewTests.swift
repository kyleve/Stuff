import Foundation
@testable import MrReviewServiceCore
import Testing

private final class FeedbackFixture {
    let url = "https://github.com/example/project/pull/7"
    let base = String(repeating: "a", count: 40)
    let head = String(repeating: "b", count: 40)
    var headReads = 0
    var moveHead = false
    var failLastPage = false
    var changeReply = false
    var firstPages = 0

    func invoke(_ args: [String]) throws -> Data {
        let value: [String: Any]
        if args.contains("graphql") {
            let query = try #require(args.first { $0.hasPrefix("query=") })
            let nested = query.contains("node(id:")
            let key = query.contains("reviewThreads(") ? "reviewThreads" : query
                .contains("reviews(") ? "reviews" : "comments"
            let second = args.contains("after=next")
            if nested, second, failLastPage {
                throw URLError(.cannotConnectToHost)
            }
            if nested, !second {
                firstPages += 1
            }
            let nodes: [[String: Any]]
            if key == "reviewThreads" {
                nodes = [["id": "t", "isResolved": false, "isOutdated": true, "path": "old.md"]]
            } else if nested {
                let id = second ? "reply" : "question"
                nodes = [[
                    "id": id,
                    "url": url + "#" + id,
                    "body": changeReply && firstPages > 1 ? "changed" : id,
                ]]
            } else if key == "reviews" {
                nodes = [[
                    "id": "r",
                    "state": "APPROVED",
                    "url": url + "#review",
                    "body": "Please explain",
                ]]
            } else {
                nodes = [["id": "c", "url": url + "#conversation", "body": "Open question"]]
            }
            let info: [String: Any] = ["hasNextPage": nested && !second, "endCursor": "next"]
            let page: [String: Any] = [
                "nodes": nodes,
                "pageInfo": info,
                "totalCount": nested ? 2 : 1,
            ]
            value = ["data": [nested ? "node" : "resource": [key: page]]]
        } else if args.last?.contains("/compare/") == true {
            value = ["merge_base_commit": ["sha": base]]
        } else if args.last?.contains("/git/commits/") == true {
            let id = try String(#require(args.last).suffix(40))
            value = ["sha": id, "tree": ["sha": id]]
        } else {
            headReads += 1
            value = [
                "html_url": url,
                "base": ["sha": base],
                "head": ["sha": moveHead && headReads > 1 ? base : head],
            ]
        }
        return try JSONSerialization.data(withJSONObject: value)
    }
}

@Test func readsNestedRepliesAndAnOutdatedThreadStillNeedsItsOwner() throws {
    let fixture = FeedbackFixture()
    let result = try GitHubReview(url: fixture.url, invoke: fixture.invoke).inspect()
    #expect(result.feedback.count == 3)
    let candidate = result.feedback.first { $0.unresolved }
    let thread = try #require(candidate)
    #expect(thread.body.contains("reply"))
    #expect(thread.body.contains("old.md · outdated · open"))
    let decisions = Dictionary(uniqueKeysWithValues: result.feedback.map {
        (
            $0.url,
            FeedbackDecision(
                fingerprint: $0.fingerprint,
                disposition: "addressed",
                reason: "Answered in the commit",
            ),
        )
    })
    var evidence: [String] = []
    var blockers: [String] = []
    var unknowns: [String] = []
    result.assess(
        .init(url: fixture.url, comparison: result.comparison, dispositions: decisions),
        evidence: &evidence,
        blockers: &blockers,
        unknowns: &unknowns,
    )
    #expect(blockers.count == 1)
    #expect(blockers.first?.contains(thread.url) == true)
    #expect(unknowns.isEmpty)
}

@Test func movingHeadsChangedRepliesAndMissingFinalPagesWithholdClearance() throws {
    for key in [\FeedbackFixture.moveHead, \.changeReply, \.failLastPage] {
        let fixture = FeedbackFixture()
        fixture[keyPath: key] = true
        #expect(throws: (any Error).self) {
            _ = try GitHubReview(url: fixture.url, invoke: fixture.invoke).inspect()
        }
    }
}
