import Foundation
import MrReviewAPI
import SwiftData

/// Membership survives an offline launch. A successful inventory replaces it
/// and removes responses for retired registrations, even after re-enabling the same name.
@Model
final class CachedPull {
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

enum PullCacheKey: Codable, Sendable {
    case code(Int)
    case sources
    case listing
    case latest(Int)
    case comparison(String)
    case patch(String, String, Int)
    case image(String, String, PullSide)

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

    func removePullSource(_ registration: UUID?, scope: String) throws {
        let remaining = try pullSources(scope: scope)
            .filter { registration != nil && $0.registration != registration }
        try savePullSources(remaining, scope: scope)
    }

    func savePullSources(_ sources: [PullRepository], scope: String) throws {
        let allowed = Set(sources.map(\.registration))
        let bytes = try JSONEncoder().encode(sources)
        if try pullRow(.sources, scope: scope, registration: nil)?.bytes == bytes {
            return
        }
        try transaction {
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
        return SavedPull(bytes: row.bytes, saved: row.saved)
    }

    func savePull(_ bytes: Data, key: PullCacheKey, scope: String, registration: UUID) throws {
        guard try pullSources(scope: scope).contains(where: { $0.registration == registration })
        else {
            throw ReviewClientError.superseded
        }
        try transaction {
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
    }
}
