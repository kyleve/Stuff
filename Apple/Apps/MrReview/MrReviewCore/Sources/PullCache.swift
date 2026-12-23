import Foundation
import MrReviewAPI
import SwiftData

/// Membership survives an offline launch. A successful inventory replaces it
/// and removes responses for retired registrations, even after re-enabling the same name.
@Model
final class CachedPull: DownloadedRow {
    var lastRead: Date?
    var scope: String
    var registration: UUID?
    var key: String
    var saved: Date
    var byteCount: Int
    @Attribute(.externalStorage) var bytes: Data

    init(scope: String, registration: UUID?, key: String, bytes: Data) {
        self.scope = scope
        self.registration = registration
        self.key = key
        self.bytes = bytes
        saved = .now
        byteCount = bytes.count
    }
}

enum PullPayload: Sendable {
    case document(PullMarkdown)
    case image(Data)
    case patch(PullPatch)
    case syntax(SyntaxPatch)

    @concurrent static func decode(_ bytes: Data, for query: PullQuery) async throws -> Self {
        switch query {
            case .image, .documentAsset: return .image(bytes)
            case .document: return try .document(JSONDecoder().decode(
                    PullMarkdown.self,
                    from: bytes,
                ))
            case .syntax(.patch):
                return try await .syntax(decodeSyntax(bytes))
            case let .patch(read, _):
                let patch = try JSONDecoder().decode(PullPatch.self, from: bytes)
                guard patch.file.id == read.fileID else { throw ReviewClientError.invalidResponse }
                return .patch(patch)
            default: throw ReviewClientError.invalidResponse
        }
    }

    @concurrent static func decodeSyntax(_ bytes: Data) async throws -> SyntaxPatch {
        try JSONDecoder().decode(SyntaxPatch.self, from: bytes)
    }

    var reusable: Bool {
        if case let .patch(patch) = self {
            return patch.issue == nil
        }
        return true
    }
}

struct PullRowKey: Hashable, Sendable {
    let scope: String
    let registration: UUID
    let key: PullCacheKey
}

enum PullCacheKey: Codable, Sendable, Hashable {
    case code(Int)
    case sources
    case listing
    case latest(Int)
    case comparison(String)
    case viewers(String, preview: Bool)
    case viewer(String, targetID: String, preview: Bool)
    case personalViewers(ProgressTarget)
    case personalViewer(ProgressTarget, choiceID: String, side: PullSide)
    case patch(String, String, Int)
    case syntax(comparison: String, fileID: String, context: Int, version: Int)
    case image(String, String, PullSide)
    case document(String, String, PullSide)
    case documentAsset(String, String, PullSide, String)

    func encoded() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self).base64EncodedString()
    }
}

struct SavedPull: Sendable {
    let bytes: Data
    let saved: Date
}

extension DeviceStore {
    private func pullRow(
        _ key: PullCacheKey,
        scope: String,
        registration: UUID?,
    ) throws -> CachedPull? {
        let id = try key.encoded()
        var request = FetchDescriptor<CachedPull>(predicate: #Predicate {
            $0.scope == scope && $0.registration == registration && $0.key == id
        })
        request.fetchLimit = 1
        return try modelContext.fetch(request).first
    }

    func pullSources(scope: String) throws -> [PullRepository] {
        guard let row = try pullRow(.sources, scope: scope, registration: nil) else { return [] }
        return try JSONDecoder().decode([PullRepository].self, from: row.bytes)
    }

    func savedListings(scope: String) throws -> [PullListing] {
        try pullSources(scope: scope).compactMap { source in
            guard let cached = try savedPull(
                .listing,
                scope: scope,
                registration: source.registration,
            )
            else { return nil }
            // A corrupt cache row should not hide the other saved repositories.
            guard let value = try? JSONDecoder().decode(PullListing.self, from: cached.bytes),
                  value.repository == source else { return nil }
            return value
        }
    }

    func removePullSource(_ registration: UUID, scope: String) throws {
        let remaining = try pullSources(scope: scope)
            .filter { $0.registration != registration }
        try savePullSources(remaining, scope: scope)
    }

    func savePullSources(_ sources: [PullRepository], scope: String) throws {
        let allowed = Set(sources.map(\.registration))
        let bytes = try JSONEncoder().encode(sources)
        if try pullRow(.sources, scope: scope, registration: nil)?.bytes == bytes {
            return
        }
        try transaction(scope: scope) {
            for row in try modelContext.fetch(FetchDescriptor<CachedPull>()) {
                if row.scope == scope,
                   row.registration.map(allowed.contains) != true
                {
                    modelContext.delete(row)
                }
            }
            try modelContext.insert(CachedPull(
                scope: scope,
                registration: nil,
                key: PullCacheKey.sources.encoded(),
                bytes: bytes,
            ))
        }
    }

    func savedPull(_ key: PullCacheKey, scope: String, registration: UUID) throws -> SavedPull? {
        guard try pullSources(scope: scope).contains(where: { $0.registration == registration }),
              let row = try pullRow(key, scope: scope, registration: registration)
        else { return nil }
        try accessed(row)
        return SavedPull(bytes: row.bytes, saved: row.saved)
    }

    /// Order overlapping reads at the store. Separate comparisons can finish
    /// in either order. Only responses writing the same row can supersede one
    /// another, including its mutable metadata or the unpinned latest pointer.
    func beginPullRead() -> Int {
        nextPullRead += 1
        activePullReads.insert(nextPullRead)
        return nextPullRead
    }

    func finishPullRead(_ read: Int) {
        activePullReads.remove(read)
        // Keep ordering only while an earlier callback could still arrive.
        let oldest = activePullReads.min() ?? nextPullRead
        recentPullWrites = recentPullWrites.filter { $0.value > oldest }
        recentProgressReads = recentProgressReads.filter { $0.value > oldest }
    }

    func savePull(
        _ bytes: Data,
        key: PullCacheKey,
        scope: String,
        registration: UUID,
        read: Int? = nil,
    ) throws {
        let row = PullRowKey(scope: scope, registration: registration, key: key)
        if let read, let newer = recentPullWrites[row], newer > read {
            return
        }
        guard try pullSources(scope: scope).contains(where: { $0.registration == registration })
        else {
            throw ReviewClientError.superseded
        }
        try transaction(scope: scope) {
            if let old = try pullRow(key, scope: scope, registration: registration) {
                modelContext.delete(old)
            }
            try modelContext.insert(CachedPull(
                scope: scope,
                registration: registration,
                key: key.encoded(),
                bytes: bytes,
            ))
            try trim()
        }
        if let read {
            recentPullWrites[row] = read
        }
    }
}

extension DeviceStore {
    /// Check the pinned cache without fetching a patch or decoding images. A
    /// missing side of a changed snapshot still needs the mini.
    func savedForReading(
        _ review: PullReview,
        file: PullFile,
        context: Int,
        scope: String,
    ) throws -> Bool {
        let keys: [PullCacheKey] = if file.isImage {
            [PullSide.old, .new].filter { file[$0]?.imageType != nil }
                .map { .image(review.diff.id, file.id, $0) }
        } else {
            [.patch(review.diff.id, file.id, context)]
        }
        for key in keys {
            if try pullRow(key, scope: scope, registration: review.repository.registration) == nil {
                return false
            }
        }
        return true
    }
}
