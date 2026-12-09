import Foundation
import MrReviewAPI
import SwiftData

@Model
final class LibraryCheckpoint {
    var scope: String
    var cursor: String
    var checked: Date
    var summaries: Data

    init(scope: String, cursor: String, checked: Date, summaries: Data) {
        self.scope = scope
        self.cursor = cursor
        self.checked = checked
        self.summaries = summaries
    }
}

@Model
final class CachedRead {
    var revisionID: String?
    var scope: String
    var reviewID: String
    var digest: String
    var saved: Date
    var byteCount: Int
    @Attribute(.externalStorage) var content: Data

    init(scope: String, reviewID: String, digest: String, content: Data) {
        self.scope = scope
        self.reviewID = reviewID
        self.digest = digest
        saved = .now
        byteCount = content.count
        self.content = content
    }
}

@Model
final class CachedHistory {
    var scope: String
    var reviewID: String
    var digest: String
    var saved: Date
    var byteCount: Int
    @Attribute(.externalStorage) var bytes: Data

    init(scope: String, reviewID: String, digest: String, bytes: Data) {
        self.scope = scope
        self.reviewID = reviewID
        self.digest = digest
        saved = .now
        byteCount = bytes.count
        self.bytes = bytes
    }
}

@Model
final class CachedImage {
    var scope: String
    var reviewID: String
    var digest: String
    var assetID: String
    var saved: Date
    var byteCount: Int
    @Attribute(.externalStorage) var bytes: Data

    init(scope: String, reviewID: String, digest: String, assetID: String, bytes: Data) {
        self.scope = scope
        self.reviewID = reviewID
        self.digest = digest
        self.assetID = assetID
        saved = .now
        byteCount = bytes.count
        self.bytes = bytes
    }
}

public enum ReviewStorage {
    public static var modelTypes: [any PersistentModel.Type] {
        [
            LibraryCheckpoint.self,
            CachedPull.self,
            PendingCodeText.self,
            DeviceProgress.self,
            DeviceInbox.self,
            RecoveredProse.self,
            CachedRead.self,
            CachedImage.self,
            CachedHistory.self,
            PrivateQueue.self,
            CachedDiscussion.self,
        ]
    }

    public static var directory: URL {
        URL.applicationSupportDirectory.appending(
            path: "MrReview/Reader",
            directoryHint: .isDirectory,
        )
    }

    public static var storeURL: URL {
        directory.appending(path: "Reader.store")
    }

    public static func makeContainer() throws -> ModelContainer {
        var root = directory
        let manager = FileManager.default
        // Catalyst can run outside an app sandbox. Protect the parent of the
        // store, its SQLite sidecars and externally stored bodies together.
        let permissions: [FileAttributeKey: Any] = [.posixPermissions: 0o700]
        try manager.createDirectory(
            at: root,
            withIntermediateDirectories: true,
            attributes: permissions,
        )
        try manager.setAttributes(permissions, ofItemAtPath: root.path)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try root.setResourceValues(values)
        let marker = root.appending(path: "format")
        let format = Data("3".utf8)
        if manager.fileExists(atPath: marker.path) {
            guard try Data(contentsOf: marker) == format
            else { throw ReviewClientError.storageFormat }
        } else {
            guard !manager.fileExists(atPath: storeURL.path)
            else { throw ReviewClientError.storageFormat }
            try format.write(to: marker, options: .atomic)
        }
        return try makeContainer(at: storeURL)
    }

    static func makeContainer(at url: URL) throws -> ModelContainer {
        let schema = Schema(modelTypes)
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    /// A broken format may prevent opening SwiftData. Reset at cold launch before any
    /// container exists. Keep the request latched on failure so cleanup can be retried.
    private static let resetKey = "MrReview.resetOnLaunch"

    @MainActor public static func requestReset() {
        UserDefaults.standard.set(true, forKey: resetKey)
    }

    @MainActor public static func finishPendingReset() throws {
        guard UserDefaults.standard.bool(forKey: resetKey) else { return }
        ReviewNotices.live.reset()
        try KeychainVault().replace(with: nil)
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
        UserDefaults.standard.removeObject(forKey: resetKey)
    }
}

struct Library: Equatable, Sendable {
    var reviews: [ReviewSummary] = []
    var cursor: String?
    var checked: Date?

    mutating func apply(_ page: ReviewChanges) throws {
        guard !page.cursor.isEmpty,
              Set(page.reviews.map(\.id)).count == page.reviews.count
        else { throw ReviewClientError.invalidResponse }
        var map = page.reset ? [:] : Dictionary(uniqueKeysWithValues: reviews.map { ($0.id, $0) })
        for id in page.removed {
            map[id] = nil
        }
        for item in page.reviews {
            map[item.id] = item
        }
        reviews = map.values.sorted { lhs, rhs in
            if lhs.series == rhs.series {
                return lhs.id < rhs.id
            }
            return lhs.series > rhs.series
        }
        cursor = page.cursor
        checked = .now
    }
}

/// Only a complete inventory advances the durable cursor. The service can resend
/// pages after an interruption. Evicting document bodies never removes the catalog.
@ModelActor
actor DeviceStore {
    private static let byteLimit = 128 * 1024 * 1024
    var nextPullRead = 0
    var activePullReads = Set<Int>()
    var recentPullWrites = [PullRowKey: Int]()

    func load(scope: String) throws -> Library {
        guard let record = try modelContext.fetch(FetchDescriptor<LibraryCheckpoint>()).first,
              record.scope == scope else { return Library() }
        let summaries = try JSONDecoder().decode([ReviewSummary].self, from: record.summaries)
        guard Set(summaries.map(\.id)).count == summaries.count
        else { throw ReviewClientError.invalidResponse }
        return Library(reviews: summaries, cursor: record.cursor, checked: record.checked)
    }

    func save(_ library: Library, scope: String) throws {
        guard let cursor = library.cursor,
              let checked = library.checked else { throw ReviewClientError.invalidResponse }
        let data = try JSONEncoder().encode(library.reviews)
        let permitted = Set(library.reviews.map(\.id))
        try transaction {
            for row in try modelContext
                .fetch(FetchDescriptor<LibraryCheckpoint>())
            {
                modelContext.delete(row)
            }
            modelContext.insert(LibraryCheckpoint(
                scope: scope,
                cursor: cursor,
                checked: checked,
                summaries: data,
            ))
            for row in try modelContext.fetch(FetchDescriptor<PrivateQueue>())
                where row.scope != scope || !permitted.contains(row.reviewID)
            {
                if row.scope == scope {
                    let queue = try JSONDecoder().decode(ReviewOutbox.self, from: row.bytes)
                    for text in queue.recoverable {
                        modelContext.insert(RecoveredProse(
                            scope: scope,
                            text: text,
                        ))
                    }
                }
                modelContext.delete(row)
            }
            for row in try modelContext.fetch(FetchDescriptor<CachedDiscussion>())
                where row.scope != scope || !permitted.contains(row.reviewID)
            {
                modelContext.delete(row)
            }
            for history in try modelContext.fetch(FetchDescriptor<CachedHistory>())
                where history.scope != scope || !permitted.contains(history.reviewID)
            {
                modelContext.delete(history)
            }
            for read in try modelContext.fetch(FetchDescriptor<CachedRead>())
                where read.scope != scope || !permitted.contains(read.reviewID)
            {
                modelContext.delete(read)
            }
            for image in try modelContext.fetch(FetchDescriptor<CachedImage>())
                where image.scope != scope || !permitted.contains(image.reviewID)
            {
                modelContext.delete(image)
            }
        }
    }

    func clear() throws {
        try transaction {
            try modelContext.delete(model: DeviceProgress.self)
            try modelContext.delete(model: DeviceInbox.self)
            try modelContext.delete(model: RecoveredProse.self)
            try modelContext.delete(model: CachedPull.self)
            try modelContext.delete(model: PendingCodeText.self)
            for row in try modelContext
                .fetch(FetchDescriptor<PrivateQueue>())
            {
                modelContext.delete(row)
            }
            for row in try modelContext
                .fetch(FetchDescriptor<CachedDiscussion>())
            {
                modelContext.delete(row)
            }
            for history in try modelContext
                .fetch(FetchDescriptor<CachedHistory>())
            {
                modelContext.delete(history)
            }
            for row in try modelContext
                .fetch(FetchDescriptor<CachedRead>())
            {
                modelContext.delete(row)
            }
            for row in try modelContext
                .fetch(FetchDescriptor<CachedImage>())
            {
                modelContext.delete(row)
            }
            for row in try modelContext
                .fetch(FetchDescriptor<LibraryCheckpoint>())
            {
                modelContext.delete(row)
            }
        }
    }

    func history(scope: String, review: String, digest: String) throws -> [ReviewRevision]? {
        let request = FetchDescriptor<CachedHistory>(predicate: #Predicate {
            $0.scope == scope && $0.reviewID == review && $0.digest == digest
        })
        guard let row = try modelContext.fetch(request).first else { return nil }
        do {
            return try JSONDecoder().decode([ReviewRevision].self, from: row.bytes)
        } catch is DecodingError {
            // Refetch an unreadable cache entry from the paired service.
            return nil
        }
    }

    func saveHistory(
        _ revisions: [ReviewRevision],
        scope: String,
        review: String,
        digest: String,
    ) throws {
        try checkAccess(scope: scope, review: review)
        let bytes = try JSONEncoder().encode(revisions)
        try transaction {
            for row in try modelContext.fetch(FetchDescriptor<CachedHistory>(predicate: #Predicate {
                $0.scope == scope && $0.reviewID == review
            })) {
                modelContext.delete(row)
            }
            modelContext.insert(CachedHistory(
                scope: scope,
                reviewID: review,
                digest: digest,
                bytes: bytes,
            ))
            try trim()
        }
    }

    func content(
        scope: String,
        review: String,
        digest: String?,
        revision: String? = nil,
    ) throws -> ReviewContent? {
        let rows = try modelContext.fetch(FetchDescriptor<CachedRead>(
            predicate: #Predicate { $0.scope == scope && $0.reviewID == review },
            sortBy: [SortDescriptor(\.saved, order: .reverse)],
        ))
        guard let row = rows
            .first(where: { $0.revisionID == revision && (digest == nil || $0.digest == digest) })
        else { return nil }
        let value = try JSONDecoder().decode(ReviewContent.self, from: row.content)
        guard value.digest == row.digest else { throw ReviewClientError.invalidResponse }
        return value
    }

    func save(
        _ content: ReviewContent,
        scope: String,
        review: String,
        revision: String? = nil,
    ) throws {
        try checkAccess(scope: scope, review: review)
        let bytes = try JSONEncoder().encode(content)
        try transaction {
            let digest = content.digest
            for old in try modelContext.fetch(FetchDescriptor<CachedRead>(
                predicate: #Predicate {
                    $0.scope == scope && $0.reviewID == review && $0.digest == digest
                },
            )) where old.revisionID == revision {
                modelContext.delete(old)
            }
            let row = CachedRead(
                scope: scope,
                reviewID: review,
                digest: digest,
                content: bytes,
            )
            row.revisionID = revision
            modelContext.insert(row)
            try trim()
        }
    }

    func image(scope: String, review: String, digest: String, asset: String) throws -> Data? {
        try modelContext.fetch(FetchDescriptor<CachedImage>(
            predicate: #Predicate {
                $0.scope == scope && $0.reviewID == review && $0.digest == digest && $0
                    .assetID == asset
            },
        )).first?.bytes
    }

    func saveImage(
        _ bytes: Data,
        scope: String,
        review: String,
        digest: String,
        asset: String,
    ) throws {
        try checkAccess(scope: scope, review: review)
        guard try image(scope: scope, review: review, digest: digest, asset: asset) == nil
        else { return }
        try transaction {
            modelContext.insert(CachedImage(
                scope: scope,
                reviewID: review,
                digest: digest,
                assetID: asset,
                bytes: bytes,
            ))
            try trim()
        }
    }

    func checkAccess(scope: String, review: String) throws {
        guard try load(scope: scope).reviews.contains(where: { $0.id == review })
        else { throw ReviewClientError.superseded }
    }

    func trim() throws {
        var remaining = Self.byteLimit
        for row in try modelContext.fetch(FetchDescriptor<CachedDiscussion>(sortBy: [SortDescriptor(
            \.saved,
            order: .reverse,
        )])) {
            if row.byteCount > remaining {
                modelContext.delete(row)
            } else {
                remaining -= row.byteCount
            }
        }
        for row in try modelContext.fetch(FetchDescriptor<CachedHistory>(sortBy: [SortDescriptor(
            \.saved,
            order: .reverse,
        )])) {
            if row.byteCount > remaining {
                modelContext.delete(row)
            } else {
                remaining -= row.byteCount
            }
        }
        for row in try modelContext.fetch(FetchDescriptor<CachedRead>(sortBy: [SortDescriptor(
            \.saved,
            order: .reverse,
        )])) {
            if row.byteCount > remaining {
                modelContext.delete(row)
            } else {
                remaining -= row.byteCount
            }
        }
        for row in try modelContext.fetch(FetchDescriptor<CachedPull>(sortBy: [SortDescriptor(
            \.saved,
            order: .reverse,
        )])) where row.registration != nil {
            if row.byteCount > remaining {
                modelContext.delete(row)
            } else {
                remaining -= row.byteCount
            }
        }
        for row in try modelContext.fetch(FetchDescriptor<CachedImage>(sortBy: [SortDescriptor(
            \.saved,
            order: .reverse,
        )])) {
            if row.byteCount > remaining {
                modelContext.delete(row)
            } else {
                remaining -= row.byteCount
            }
        }
    }

    func transaction(_ apply: () throws -> Void) throws {
        do {
            try apply()
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }
}
