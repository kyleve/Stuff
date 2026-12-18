import CryptoKit
import Foundation
import MrReviewAPI

/// Only keep a bounded set of snippet colors in memory for this pairing.
/// The cache keys never retain a plan, answer or message body.
@MainActor
final class SyntaxSnippets {
    struct Key: Hashable, Sendable {
        let epoch: UUID
        let language: String
        let digest: SHA256.Digest
    }

    private let reads = SharedReads<Key, [SyntaxRun]>()
    private var saved = [Key: [SyntaxRun]]()
    private var order = [Key]()
    private var count = 0

    func clear() {
        reads.cancel()
        saved.removeAll()
        order.removeAll()
        count = 0
    }

    func value(
        _ key: Key,
        load: @escaping @MainActor @Sendable () async throws -> Data,
    ) async throws -> [SyntaxRun] {
        if let value = saved[key] {
            return value
        }
        return try await reads.value(key) {
            let bytes = try await load()
            let runs = try await Self.decode(bytes)
            try Task.checkCancellation()
            while !self.order.isEmpty, self.order.count >= 128 || self.count + runs.count > 64000 {
                self.count -= self.saved.removeValue(forKey: self.order.removeFirst())?.count ?? 0
            }
            self.order.append(key)
            self.saved[key] = runs
            self.count += runs.count
            return runs
        }
    }

    @concurrent private static func decode(_ data: Data) async throws -> [SyntaxRun] {
        try JSONDecoder().decode([SyntaxRun].self, from: data)
    }
}

extension ReviewSession {
    public func snippetSyntax(
        _ source: String,
        language: String,
        generation epoch: UUID,
    ) async throws -> [SyntaxRun] {
        guard let grammar = SyntaxLanguage.grammar(language), !source.isEmpty,
              source.utf8.count <= 64 * 1024 else { return [] }
        guard generation == epoch, grant != nil else { throw ReviewClientError.superseded }
        let key = SyntaxSnippets.Key(
            epoch: epoch,
            language: grammar,
            digest: SHA256.hash(data: Data(source.utf8)),
        )
        let runs = try await snippets.value(key) {
            // A sheet can remain mounted while the user changes servers.
            // A queued read must never send its text to the new pairing.
            guard self.generation == epoch else { throw ReviewClientError.superseded }
            return try await self.pullBytes(
                .syntax(.snippet(language: grammar, source: source)),
                registration: nil,
            )
        }
        try Task.checkCancellation()
        guard generation == epoch else { throw ReviewClientError.superseded }
        return runs
    }
}
