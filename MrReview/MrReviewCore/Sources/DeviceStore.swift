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
            RetiredDevice.self,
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

    /// Finish before either launch mode opens the store. A failed reset remains
    /// pending, including when Keychain is locked or protected files are unavailable.
    enum Reset: String {
        case recoverText
        case eraseData
        case forget
    }

    private static let resetKey = "MrReview.resetOnLaunch"

    @MainActor public static func requestReset(discardText: Bool) {
        UserDefaults.standard.set(
            (discardText ? Reset.eraseData : .recoverText).rawValue,
            forKey: resetKey,
        )
    }

    @MainActor static func cancelScheduledReset() {
        UserDefaults.standard.removeObject(forKey: resetKey)
    }

    @MainActor public static func requestForget() {
        UserDefaults.standard.set(Reset.forget.rawValue, forKey: resetKey)
    }

    @MainActor public static func finishPendingReset() throws {
        guard let value = UserDefaults.standard.object(forKey: resetKey) else { return }
        // A legacy boolean authorized a different erasure. Ask again in recovery.
        guard let name = value as? String, let reset = Reset(rawValue: name) else {
            throw ReviewClientError.storageFormat
        }
        try resetDevice(
            reset,
            vault: KeychainVault(),
            directory: directory,
            container: makeContainer,
        )
        ReviewNotices.live.reset()
        UserDefaults.standard.removeObject(forKey: resetKey)
    }

    @MainActor static func resetDevice(
        _ reset: Reset,
        vault: any PairingVault,
        directory: URL,
        container: () throws -> ModelContainer,
    ) throws {
        if reset == .forget {
            // Also works for a pre-0013 credential that cannot be decoded.
            try vault.replace(with: nil)
        } else if let saved = try vault.load() {
            let pending = saved.preparingReset()
            try vault.replace(with: pending)
            if reset == .recoverText {
                let context = try ModelContext(container())
                context.autosaveEnabled = false
                _ = try ReviewRecovery.replace(in: context, pairing: pending, snapshot: nil)
                return
            }
        } else if reset == .recoverText {
            // A missing Keychain item cannot authorize discarding unread local work.
            throw ReviewClientError.invalidPairing
        }
        do {
            try FileManager.default.removeItem(at: directory)
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
            // A previous attempt already removed this directory.
        }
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
    var discussionReads = [DiscussionKey: DiscussionReads]()
    var recentProgressReads = [ProgressReview: Int]()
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
        try transaction(scope: scope) {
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

    func clear(retiring scope: String?) throws {
        if let scope {
            retiredScopes.insert(scope)
        }
        try transaction { try ReviewRecovery.erase(in: modelContext) }
    }

    /// A cancelled task can still reach the actor after a store switch. Fence
    /// every mutation here, including inbox saves that remove unrelated rows.
    private var retiredScopes = Set<String>()

    func needsRecovery(_ pairing: ReviewPairing) throws -> Bool {
        if pairing.pendingDevice != nil {
            return true
        }
        return try modelContext.fetch(FetchDescriptor<RetiredDevice>())
            .contains { $0.scope == pairing.scope }
    }

    func suspend(_ pairing: ReviewPairing) throws -> [UUID: String] {
        retiredScopes.insert(pairing.scope)
        if try !needsRecovery(pairing) {
            try transaction { modelContext.insert(RetiredDevice(scope: pairing.scope)) }
        }
        return try ReviewRecovery.copies(in: modelContext, pairing: pairing)
    }

    func replace(
        previous: ReviewPairing,
        pairing: ReviewPairing,
        snapshot: Library,
    ) throws -> [UUID: String] {
        guard previous.trustScope == pairing.trustScope, previous.scope != pairing.scope else {
            throw ReviewClientError.invalidResponse
        }
        let recovered = try ReviewRecovery.replace(
            in: modelContext,
            pairing: pairing,
            snapshot: snapshot,
            retiring: previous.scope,
        )
        retiredScopes.insert(previous.scope)
        return recovered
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
        try transaction(scope: scope) {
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
        try transaction(scope: scope) {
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
        try transaction(scope: scope) {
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

    func transaction(scope: String, _ apply: () throws -> Void) throws {
        guard !retiredScopes.contains(scope) else { throw ReviewClientError.superseded }
        try transaction(apply)
    }

    private func transaction(_ apply: () throws -> Void) throws {
        do {
            try apply()
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }
}
