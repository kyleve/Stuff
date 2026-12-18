import Foundation
import MrReviewAPI

/// The same bytes may appear in several comparisons or at a new path.
/// Only the language and content affect the spans. Recreate the cache with
/// the service so a grammar upgrade cannot reuse an older classification.
actor SyntaxCache {
    static let fileLimit = 256 * 1024
    private static let maxEntries = 64
    private static let maxRuns = 200_000
    private struct Key: Hashable {
        let digest: String
        let language: String
    }

    private let renderer = SyntaxRenderer()
    private var pending = [Key: Task<[SyntaxRun]?, Never>]()
    private var entries = [Key: [SyntaxRun]]()
    private var order = [Key]()
    private var count = 0

    func highlight(_ data: Data, language: String) async throws -> [SyntaxRun] {
        try Task.checkCancellation()
        guard data.count <= Self.fileLimit, !data.contains(0), !data.isEmpty else { return [] }
        let key = Key(digest: digest(data), language: language)
        if let result = entries[key] {
            order.removeAll { $0 == key }
            order.append(key)
            return result
        }
        if let task = pending[key] {
            guard let result = await task.value else { throw Access.unavailable }
            return result
        }
        guard pending.count < 8 else { throw Access.unavailable }
        guard let source = String(data: data, encoding: .utf8) else { return [] }
        let task = Task { await renderer.highlight(source, language: language) }
        pending[key] = task
        let value = await task.value
        pending[key] = nil
        guard let value else { throw Access.unavailable }
        while !order.isEmpty, order.count >= Self.maxEntries || count + value.count > Self.maxRuns {
            count -= entries.removeValue(forKey: order.removeFirst())?.count ?? 0
        }
        order.append(key)
        entries[key] = value
        count += value.count
        return value
    }
}
