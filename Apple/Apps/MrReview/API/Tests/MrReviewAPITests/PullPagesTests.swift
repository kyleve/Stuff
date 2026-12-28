import Foundation
import MrReviewAPI
import Testing

private func review(_ count: Int, archives: [PullArchive]? = nil) -> PullReview {
    let source = PullRepository(
        id: "repo",
        name: "example/project",
        account: "reviewer",
        registration: UUID(),
    )
    let summary = PullSummary(
        id: PullID(repository: source.name, number: 4),
        title: "Snapshots",
        baseRef: "main",
        headRef: "topic",
        base: "base",
        head: "head",
        draft: false,
        state: "OPEN",
    )
    let files = (0 ..< count).map { index in
        PullFile(
            id: String(index),
            status: "D",
            old: PullBlob(path: "gone-\(index)", mode: "100644", oid: "old"),
            new: nil,
            additions: 0,
            deletions: 1,
        )
    }
    return PullReview(
        repository: source,
        metadata: PullMetadata(summary: summary, body: nil, stack: [], issue: nil),
        diff: PullDiff(
            id: "comparison",
            base: "base",
            mergeBase: "merge",
            head: "head",
            files: files,
        ),
        focus: [],
        plans: [],
        archives: archives,
    )
}

@Test func firstPageFromAnOlder0013ServiceLeavesArchiveSupportUnknown() throws {
    let saved = Data("""
    {
        "repository": {
            "id": "repo", "name": "example/project", "account": "reviewer",
            "registration": "C966BA8B-F88F-48DA-91B2-183D7BF028F9"
        },
        "metadata": {
            "summary": {
                "id": {"repository": "example/project", "number": 4},
                "title": "Snapshots", "baseRef": "main", "headRef": "topic",
                "base": "base", "head": "head", "draft": false, "state": "OPEN"
            },
            "stack": []
        },
        "base": "base", "mergeBase": "merge", "head": "head", "focus": [], "plans": [],
        "page": {
            "request": {
                "id": {"repository": "example/project", "number": 4},
                "registration": "C966BA8B-F88F-48DA-91B2-183D7BF028F9",
                "comparison": "comparison", "offset": 0
            },
            "total": 1,
            "files": [{
                "id": "0", "status": "D", "additions": 0, "deletions": 1,
                "old": {"path": "gone-0", "mode": "100644", "oid": "old", "rawPath": "Z29uZS0w"}
            }]
        }
    }
    """.utf8)
    let start = try JSONDecoder().decode(PullReviewStart.self, from: saved)
    let decoded = try PullInventory(start).review()
    #expect(decoded.archives == nil)
    #expect(decoded.diff == review(1).diff)
}

@Test func comparisonPreservesArchiveAvailabilityAcrossServiceUpgrades() throws {
    let archive = PullArchive(
        series: "example",
        id: "first",
        title: "First",
        created: Date(timeIntervalSince1970: 1),
        fileIDs: ["0"],
        pages: ["Plans/example/README.md": "0"],
    )
    for groups: [PullArchive]? in [nil, [], [archive]] {
        let input = review(1, archives: groups)
        let bytes = try JSONEncoder().encode(PullReviewStart(input))
        let fields = try #require(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        #expect((fields["archives"] as? [Any])?.count == groups?.count)
        let start = try JSONDecoder().decode(PullReviewStart.self, from: bytes)
        let decoded = try PullInventory(start).review()
        #expect(decoded.archives == groups)
        #expect(decoded.diff == input.diff)
    }
}

@Test func completeInventoryKeepsTheLastDeletionPastGitHubLimits() throws {
    let expected = review(3001)
    let bytes = try JSONEncoder().encode(PullReviewStart(expected))
    var inventory = try PullInventory(JSONDecoder().decode(PullReviewStart.self, from: bytes))
    #expect(throws: PullPageError.self) { try inventory.review() }
    while let next = inventory.next {
        let page = try PullFilePage(request: next, manifest: expected.diff.files)
        try inventory.append(JSONDecoder().decode(
            PullFilePage.self,
            from: JSONEncoder().encode(page),
        ))
    }
    #expect(try inventory.review() == expected)
}

@Test func aMovingOrIncompleteManifestCannotMasqueradeAsThePinnedComparison() throws {
    let expected = review(257)
    var inventory = try PullInventory(PullReviewStart(expected))
    let next = try #require(inventory.next)
    let files = expected.diff.files
    for request in [
        PullPageRequest(
            id: next.id,
            registration: UUID(),
            comparison: next.comparison,
            offset: next.offset,
        ),
        PullPageRequest(
            id: next.id,
            registration: next.registration,
            comparison: "moved",
            offset: next.offset,
        ),
        PullPageRequest(
            id: next.id,
            registration: next.registration,
            comparison: next.comparison,
            offset: next.offset - 1,
        ),
    ] {
        #expect(throws: PullPageError.self) { try inventory.append(PullFilePage(
            request: request,
            manifest: files,
        )) }
    }
    let duplicate = Array(files.dropLast()) + [files[0]]
    #expect(throws: PullPageError.self) { try inventory.append(PullFilePage(
        request: next,
        manifest: duplicate,
    )) }
    #expect(throws: PullPageError.self) { try inventory.append(PullFilePage(
        request: next,
        manifest: files + [files[0]],
    )) }
    #expect(throws: PullPageError.self) { try inventory.review() }
    try inventory.append(PullFilePage(request: next, manifest: files))
    #expect(try inventory.review() == expected)
}

@Test func anEmptyComparisonNeedsNoContinuation() throws {
    let expected = review(0)
    let inventory = try PullInventory(PullReviewStart(expected))
    #expect(inventory.next == nil)
    #expect(try inventory.review() == expected)
}
