import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Testing

private func summary(_ id: Int, digest: String) -> ReviewSummary {
    ReviewSummary(id: String(id), title: "Example", series: "series", digest: digest)
}

@Test func paginatedInventoryThenMixedDelta() throws {
    var grant = DeviceGrant(id: "a", tokenHash: "hash", reviewID: nil)
    let original = (0 ..< 100).map { summary($0, digest: "first") }
    grant.observe(original)
    let first = try grant.changes(since: nil)
    #expect(first.reset && first.more)
    let second = try grant.changes(since: first.cursor)
    #expect(!second.reset && !second.more)
    #expect(first.reviews + second.reviews == original)
    grant.observe([summary(0, digest: "changed")])
    let delta = try grant.changes(since: second.cursor)
    let rest = try grant.changes(since: delta.cursor)
    #expect(!delta.reset && delta.more)
    #expect(delta.reviews == [summary(0, digest: "changed")])
    #expect(Set(delta.removed + rest.removed) == Set(original.dropFirst().map(\.id)))
    #expect(!rest.more && !rest.reset)
    #expect(try grant.changes(since: rest.cursor).reviews.isEmpty)
    #expect(try grant.changes(since: first.cursor).reset)
}

@Test func grantsHideUnrelatedActivityAndExpireOldCursors() throws {
    var grant = DeviceGrant(id: "a", tokenHash: "hash", reviewID: "1")
    grant.observe([summary(1, digest: "same")])
    let initial = try grant.changes(since: nil)
    grant.observe([summary(1, digest: "same"), summary(2, digest: "private")])
    let unchanged = try grant.changes(since: initial.cursor)
    #expect(unchanged.cursor == initial.cursor)
    #expect(unchanged.reviews.isEmpty && unchanged.removed.isEmpty)
    for version in 1 ... 20 {
        grant.observe([summary(1, digest: String(version))])
    }
    #expect(try grant.changes(since: initial.cursor).reset)
    #expect(try grant.changes(since: "foreign").reset)
    #expect(try grant.changes(since: ".invalid.-1").reset)
}

@Test func privateStoreReopensAndRejectsAnotherCheckout() throws {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appending(path: "checkpoint.store")
    var expected = LibraryState(checkout: "A", port: 9876)
    var grant = DeviceGrant(id: "device", tokenHash: "digest", reviewID: nil)
    grant.observe([summary(10, digest: "value")])
    expected.grants.append(grant)
    do {
        let store = try Checkpoints(url: url, checkout: "A", initialPort: 9876)
        try store.save(expected)
    }
    let reopened = try Checkpoints(url: url, checkout: "A", initialPort: nil)
    #expect(reopened.current == expected)
    #expect(throws: HostProblem.self) {
        try Checkpoints(url: url, checkout: "B", initialPort: 9876)
    }
}

#if DEBUG
    import MrReviewServiceStorage

    @Test func inspectorFixtureOpensWithTheProductionStoreAndSurvivesReopen() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "fixture.store")
        _ = try ServiceFixture.seed(url: url)
        _ = try ServiceFixture.seed(url: url)
        let reopened = try Checkpoints(url: url, checkout: "fixture", initialPort: nil)
        #expect(reopened.current.registrations["example"]?.id == "demo")
        #expect(reopened.current.grants.isEmpty)
    }
#endif

@Test func rasterTypeAndDecodedDimensionsAreBounded() throws {
    let pixel =
        try #require(
            Data(
                base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAAAAAA6fptVAAAACklEQVR4nGNgAAAAAgABSK+kcQAAAABJRU5ErkJggg==",
            ),
        )
    let wide =
        try #require(
            Data(
                base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAnEAAAAABCAAAAACYC5RYAAAAPUlEQVR4nO3BMQEAAADCoPVP7WcKoAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgBucQQABWrqT0gAAAABJRU5ErkJggg==",
            ),
        )
    try Raster.validate(pixel, mediaType: "image/png")
    #expect(throws: Access.unsupported) { try Raster.validate(pixel, mediaType: "image/jpeg") }
    #expect(throws: Access.unsupported) { try Raster.validate(wide, mediaType: "image/png") }
    #expect(throws: Access.unsupported) { try Raster.validate(
        Data("<svg/>".utf8),
        mediaType: "image/png",
    ) }
}

@Test func rejectedSaveCannotPublishAGrantOrAdvanceItsCursor() throws {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appending(path: "recovery.store")
    let original = LibraryState(checkout: "fixture", port: 0)
    do {
        _ = try Checkpoints(url: url, checkout: "fixture", initialPort: 8787)
        let store = try Checkpoints(url: url, checkout: "fixture", initialPort: nil) { _ in
            throw Access.unavailable
        }
        var change = original
        var grant = DeviceGrant(id: "device", tokenHash: "digest", reviewID: nil)
        grant.observe([summary(1, digest: "updated")])
        change.grants = [grant]
        #expect(throws: Access.unavailable) { try store.save(change) }
        #expect(store.current == original)
    }
    let reopened = try Checkpoints(url: url, checkout: "fixture", initialPort: nil)
    #expect(reopened.current == original)
}

@Test func oversizedHeadingsAndDiagnosticsCannotBlockLibrarySync() throws {
    let heading = String(repeating: "🗺", count: 510_000)
    let combining = "a" + String(repeating: "\u{301}", count: 1_000_000)
    let summaries = (0 ..< 64).map {
        ReviewSummary(
            id: String($0),
            title: heading,
            series: "series",
            digest: "draft",
            issue: combining,
        ).inventoryEntry
    }
    var grant = DeviceGrant(id: "device", tokenHash: "hash", reviewID: nil)
    grant.observe(summaries)
    let page = try grant.changes(since: nil)
    #expect(page.reviews.count == 64)
    #expect(page.reviews
        .allSatisfy {
            $0.title.utf8.count <= 2048 && $0.title.hasSuffix("…") && !$0.title.contains("�")
        })
    #expect(page.reviews.allSatisfy { ($0.issue?.utf8.count ?? .max) <= 2048 })
    #expect(try JSONEncoder().encode(page).count < 24 * 1024 * 1024)
    #expect(try JSONEncoder().encode(grant).count < 1024 * 1024)
}

@Test func historyPagesPreserveWholeExplanationsAndAccountForEscaping() throws {
    let entries = ["first", "second"].map {
        ReviewRevision(
            id: $0,
            title: $0,
            author: "Author",
            explanation: String(repeating: "\n", count: 300),
            digest: "value",
            created: Date(timeIntervalSinceReferenceDate: 0),
            parents: [],
            base: nil,
            order: [],
        )
    }
    let first = try HistoryPage(entries, after: nil, byteLimit: 1024)
    #expect(first.next == "first")
    let second = try HistoryPage(entries, after: first.next, byteLimit: 1024)
    #expect(second.next == nil)
    let decoder = JSONDecoder()
    #expect(try decoder.decode([ReviewRevision].self, from: first.bytes) == [entries[0]])
    #expect(try decoder.decode([ReviewRevision].self, from: second.bytes) == [entries[1]])
    #expect(throws: Access.stale) { try HistoryPage(entries, after: "unknown") }
}
