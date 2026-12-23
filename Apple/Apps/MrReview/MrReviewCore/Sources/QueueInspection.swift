#if DEBUG
    import Foundation
    import MrReviewAPI
    import SwiftData
    import Synchronization

    @Model
    final class InspectedWork {
        var captured: Date
        var review: String
        var destination: String?
        var draft: String?
        var version: String?
        var operation: String?
        var state: String

        init(
            captured: Date,
            review: String,
            draft: ReviewDraft?,
            operation: String? = nil,
            destination: String? = nil,
            state: String,
        ) {
            self.captured = captured
            self.review = review
            self.destination = destination ?? draft?.destination
            self.draft = draft?.draftID
            version = draft?.versionID
            self.operation = operation
            self.state = state
        }
    }

    /// The Debug runtime runs alone, before any transport or regular store is
    /// opened. Inspector may erase its entire store. Give it only a projection
    /// in memory, so even a crash cannot leave a copy on disk or in a backup.
    public final class QueueInspection: Sendable {
        private let first = Mutex(true)
        public init() {}

        public static var modelTypes: [any PersistentModel.Type] {
            [InspectedWork.self]
        }

        public func open() throws -> ModelContainer {
            let copy = try Self.empty()
            try first.withLock { initial in
                guard initial else { return }
                guard let pairing = try KeychainVault().load()
                else { throw ReviewClientError.unavailable }
                let schema = Schema(ReviewStorage.modelTypes)
                let configuration = ModelConfiguration(
                    schema: schema,
                    url: ReviewStorage.storeURL,
                    allowsSave: false,
                    cloudKitDatabase: .none,
                )
                let source = try ModelContainer(for: schema, configurations: [configuration])
                try Self.capture(from: source, scope: pairing.scope, into: copy)
                // Reopening after Inspector erases the copy must stay empty.
                initial = false
            }
            return copy
        }

        static func empty() throws -> ModelContainer {
            try ModelContainer(
                for: InspectedWork.self,
                configurations: ModelConfiguration(
                    isStoredInMemoryOnly: true,
                    cloudKitDatabase: .none,
                ),
            )
        }

        static func capture(
            from source: ModelContainer,
            scope: String,
            into copy: ModelContainer,
        ) throws {
            let original = ModelContext(source)
            let target = ModelContext(copy)
            guard let checkpoint = try original.fetch(FetchDescriptor<LibraryCheckpoint>()).first,
                  checkpoint.scope == scope
            else { throw ReviewClientError.unavailable }
            let summaries = try JSONDecoder().decode(
                [ReviewSummary].self,
                from: checkpoint.summaries,
            )
            let permitted = Set(summaries.map(\.id))
            let now = Date()
            for row in try original.fetch(FetchDescriptor<PrivateQueue>())
                where row.scope == scope && permitted.contains(row.reviewID)
            {
                let queue = try JSONDecoder().decode(ReviewOutbox.self, from: row.bytes)
                for draft in queue.drafts {
                    target.insert(InspectedWork(
                        captured: now,
                        review: row.reviewID,
                        draft: draft,
                        state: queue.localVersionIDs
                            .contains(draft.versionID) ? "Local draft" : "Shared draft",
                    ))
                }
                for send in queue.sends {
                    let action = send.mutation.action
                    target.insert(InspectedWork(
                        captured: now,
                        review: row.reviewID,
                        draft: send.draft,
                        operation: send.mutation.id,
                        destination: action.recordID ?? action.target?.blockID,
                        state: send.refusal == nil ? "Pending" : "Needs attention",
                    ))
                }
            }
            try target.save()
        }
    }
#endif
