import Foundation
import MrReviewAPI
@testable import MrReviewCore
import SwiftData
import Testing

@MainActor
struct DownloadStorageTests {
    @Test func accessSurvivesReopenAndEvictsAcrossCategoriesWithoutChangingFreshness() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Reader.store")
        let container = try ReviewStorage.makeContainer(at: url)
        let store = DeviceStore(modelContainer: container)
        let context = ModelContext(container)
        let older = CachedImage(
            scope: "review",
            reviewID: "plan",
            digest: "one",
            assetID: "a",
            bytes: Data([1, 2]),
        )
        older.saved = .distantPast
        context.insert(older)
        let newer = CachedRead(
            scope: "review",
            reviewID: "plan",
            digest: "two",
            content: Data([3, 4]),
        )
        newer.saved = Date(timeIntervalSince1970: 1)
        context.insert(newer)
        // An oversized download should be dropped without displacing both smaller reads.
        context.insert(CachedHistory(
            scope: "review",
            reviewID: "plan",
            digest: "history",
            bytes: Data([5, 6, 7]),
        ))
        try context.save()
        let bytes = try await store.image(
            scope: "review",
            review: "plan",
            digest: "one",
            asset: "a",
        )
        #expect(bytes == Data([1, 2]))
        let firstHit = try #require(DownloadInventory(ModelContext(container)).figures.first?
            .lastRead)
        _ = try await store.image(scope: "review", review: "plan", digest: "one", asset: "a")

        let reopened = try ModelContext(ReviewStorage.makeContainer(at: url))
        try DownloadInventory(reopened).trim(to: 2, in: reopened)
        try reopened.save()
        let remaining = try DownloadInventory(reopened)
        #expect(remaining.history.isEmpty)
        #expect(remaining.plans.isEmpty)
        #expect(remaining.figures.first?.lastRead == firstHit)
        #expect(remaining.figures.first?.saved == .distantPast)
        #expect(remaining.figures.first?.bytes == bytes)
    }

    @Test func clearingTheMeasuredCacheKeepsAllPrivateRowsAndMembership() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Reader.store")
        let container = try ReviewStorage.makeContainer(at: url)
        let store = DeviceStore(modelContainer: container)
        let context = ModelContext(container)
        let source = PullRepository(
            id: "node",
            name: "owner/repo",
            account: "owner",
            registration: UUID(),
        )
        let membership = try JSONEncoder().encode([source])
        let privateText = Data("draft".utf8)
        let bytes = Data([1, 2, 3])
        try context.insert(CachedPull(
            scope: "a",
            registration: nil,
            key: PullCacheKey.sources.encoded(),
            bytes: membership,
        ))
        context.insert(CachedPull(
            scope: "a",
            registration: source.registration,
            key: "patch",
            bytes: bytes,
        ))
        context.insert(CachedImage(
            scope: "a",
            reviewID: "id",
            digest: "d",
            assetID: "image",
            bytes: bytes,
        ))
        context.insert(CachedHistory(scope: "a", reviewID: "id", digest: "h", bytes: bytes))
        context.insert(CachedRead(scope: "a", reviewID: "id", digest: "d", content: bytes))
        context.insert(CachedDiscussion(scope: "a", reviewID: "id", revision: nil, bytes: bytes))
        context.insert(PrivateQueue(scope: "a", reviewID: "id", bytes: privateText))
        context.insert(RecoveredProse(scope: "a", text: "hello"))
        context.insert(DeviceProgress(scope: "a", bytes: privateText))
        context.insert(DeviceInbox(scope: "a", bytes: privateText))
        context.insert(LibraryCheckpoint(
            scope: "a",
            cursor: "cursor",
            checked: .now,
            summaries: privateText,
        ))
        try context.save()

        let before = try await store.storageReport()
        #expect(before.cacheBytes == 5 * bytes.count)
        #expect(before.cacheLimitBytes == 128 * 1024 * 1024)
        #expect(before.retained == ClientStorageUsage(
            bytes: 5 * privateText.count + membership.count,
            count: 6,
        ))
        #expect(try #require(before.storeBytes) > 0)
        try await store.updateDownloads(.limit(.small), scope: "a")
        try await store.updateDownloads(.clear, scope: "a")
        let reopened = try DeviceStore(modelContainer: ReviewStorage.makeContainer(at: url))
        let after = try await reopened.storageReport()
        #expect(after.cacheBytes == 0)
        #expect(after.retained == before.retained)
        #expect(after.cacheLimitBytes == DownloadLimit.small.bytes)
        let remaining = try await reopened.pullSources(scope: "a")
        #expect(remaining == [source])
        let recovered = try await reopened.recovered("a")
        #expect(recovered.values.contains("hello"))
    }

    @Test func explicitUploadUsesOnlyThePreviewAndCannotFollowAnotherPairing() async throws {
        let schema = Schema(ReviewStorage.modelTypes)
        let container = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true),
        ])
        let connection = ReportConnection()
        let session = ReviewSession(
            store: DeviceStore(modelContainer: container),
            vault: ReportVault(),
            redeem: { _, _ in throw CancellationError() },
            connect: { PairedTransport($0, connection: connection) },
        )
        try await session.restore()
        let preview = try await session.measureStorage()
        try await session.updateDownloads(.limit(.small), from: preview)
        let measured = try await session.measureStorage()
        #expect(measured.report.cacheLimitBytes != preview.report.cacheLimitBytes)
        #expect(await connection.requests.isEmpty)
        try await session.sendStorageReport(preview)
        let requests = await connection.requests
        let request = try #require(requests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/storage-report")
        #expect(request.value(forHTTPHeaderField: "Authorization") != nil)
        #expect(request.value(forHTTPHeaderField: "X-Mr-Review-Device") != nil)
        let body = try #require(request.httpBody)
        let uploaded = try JSONDecoder().decode(ClientStorageReport.self, from: body)
        #expect(uploaded == preview.report)

        await session.shutdown()
        try await session.restore()
        await #expect(throws: ReviewClientError.superseded) {
            try await session.sendStorageReport(preview)
        }
        await #expect(throws: ReviewClientError.superseded) {
            try await session.updateDownloads(.clear, from: preview)
        }
        #expect(await connection.requests.count == 1)
    }
}

private struct ReportVault: PairingVault {
    func load() throws -> ReviewPairing? {
        try ReviewPairing(
            server: ReviewServer(address: "mini.example.ts.net"),
            token: String(repeating: "a", count: 64),
            generation: .init(service: UUID(), device: UUID()),
        )
    }

    func replace(with _: ReviewPairing?) throws {
        throw CancellationError()
    }
}

private actor ReportConnection: ReviewConnection {
    private(set) var requests = [URLRequest]()

    func send(_ request: URLRequest, limit _: Int) throws -> (HTTPURLResponse, Data) {
        requests.append(request)
        let url = try #require(request.url)
        let response = try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: "HTTP/1.1",
            headerFields: ["X-Mr-Review-Build": ReviewBuild.id],
        ))
        return (response, Data("true".utf8))
    }

    func observe(_: URLRequest, changed _: @escaping @Sendable () async -> Void) async throws {
        throw CancellationError()
    }
}
