#if DEBUG
    import Foundation
    import MrReviewAPI
    @testable import MrReviewCore
    import SwiftData
    import Testing

    struct QueueInspectionTests {
        @Test func erasingInspectionCannotTouchPendingWork() async throws {
            let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: root) }
            let source = try ReviewStorage.makeContainer(at: root.appending(path: "offline.store"))
            let store = DeviceStore(modelContainer: source)
            let review = ReviewSummary(
                id: "plan",
                title: "Plan",
                series: "series",
                digest: "digest",
                canWrite: true,
            )
            try await store.save(
                Library(reviews: [review], cursor: "1", checked: .now),
                scope: "device",
            )
            let draft = ReviewDraft(
                draftID: "draft",
                versionID: "version",
                parentVersionID: nil,
                payload: Data("Private".utf8),
                destination: "block",
            )
            let mutation = DiscussionMutation(action: .resolve(
                threadID: "thread",
                expected: "event",
            ))
            _ = try await store.edit(scope: "device", review: "plan") {
                $0.changes.append(.save(draft))
                try $0.enqueue(mutation, draft: nil)
            }
            let copy = try QueueInspection.empty()
            #expect(throws: ReviewClientError.unavailable) {
                try QueueInspection.capture(from: source, scope: "other", into: copy)
            }
            try QueueInspection.capture(from: source, scope: "device", into: copy)
            let rows = try ModelContext(copy).fetch(FetchDescriptor<InspectedWork>())
            #expect(rows.count == 2)
            #expect(rows.contains { $0.operation == mutation.id && $0.destination == "thread" })
            #expect(rows.contains { $0.version == "version" && $0.destination == "block" })
            try copy.erase()
            let saved = try await store.queues(scope: "device")["plan"]
            #expect(saved?.drafts == [draft])
            #expect(saved?.pending == [mutation])
        }
    }
#endif
