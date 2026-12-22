import CArchive
import Foundation
import MrReviewAPI
import Synchronization

public struct SeriesSnapshot: Sendable {
    public let content: ReviewContent
    /// Includes the inner source of Mermaid blocks. Consumers must render untrusted
    /// diagrams in isolation and validate or convert image bytes before display.
    public let assets: [String: Data]
    /// Original working bytes, including only the series map. Keep this behind the API.
    public let inputs: [String: Data]
}

public struct SeriesListing: Sendable {
    public let identity: String
    public let content: ReviewContent?
    public let issue: String?
}

/// Swift String equality treats canonical Unicode spellings as equal. On
/// Linux the other spelling may be an ignored file outside the Git inventory.
extension Set<String> {
    fileprivate func listsExactly(_ path: String) -> Bool {
        guard let index = firstIndex(of: path) else { return false }
        return self[index].utf8.elementsEqual(path.utf8)
    }

    fileprivate func samePaths(as other: Self) -> Bool {
        count == other.count && allSatisfy(other.listsExactly)
    }
}

extension [String: Set<String>] {
    fileprivate func files(in series: String) -> Value? {
        guard let index = index(forKey: series),
              self[index].key.utf8.elementsEqual(series.utf8) else { return nil }
        return self[index].value
    }

    fileprivate func samePaths(as other: Self) -> Bool {
        count == other
            .count && allSatisfy { other.files(in: $0.key)?.samePaths(as: $0.value) == true }
    }
}

private struct PreviousRead: Sendable {
    let paths: Set<String>
    let identity: String
    let snapshot: SeriesSnapshot

    func reusable(_ root: FileTree) -> Bool {
        do { return try matches(root) }
        catch {
            // Rebuild on a read failure so a removed or unsafe attachment becomes
            // an explicit issue while the remaining pages stay available.
            return false
        }
    }

    func matches(_ root: FileTree) throws -> Bool {
        for (path, bytes) in snapshot.inputs {
            guard try root.read(path, limit: SeriesMap.maxFile) == bytes else { return false }
        }
        return true
    }
}

public struct PlanLibrary: Sendable {
    private final class Cache: Sendable {
        let recent = Mutex<[String: PreviousRead]>([:])
    }

    private let cache = Cache()
    let historyCache = HistoryCache()
    let checkout: Checkout
    public var checkoutIdentity: String {
        checkout.identity
    }

    public init(root: URL) throws {
        checkout = try Checkout(root: root)
    }

    private func livePaths() throws -> [String: Set<String>] {
        let listed = try checkout.paths()
        guard try checkout.directory.exists("Plans", directory: true) else { return [:] }
        let plans = try checkout.directory.directory("Plans")
        var live: [String: Set<String>] = [:]
        for (series, paths) in listed {
            guard try plans.exists(series, directory: true) else { continue }
            let folder = try plans.directory(series)
            live[series] = try paths.filter { path in
                if path == "README.md" || Reference.isNumbered(path) {
                    return try folder.exists(path, directory: false)
                }
                return true
            }
        }
        try checkout.verify()
        return live
    }

    public func discover() throws -> [String] {
        let paths = try livePaths()
        return try paths.keys.sorted().filter { name in
            guard paths[name]?.contains("README.md") == true else { return false }
            // A symlinked series cannot be entered. Git only lists the symlink
            // itself for an untracked directory, so still check tracked replacements.
            return try checkout.directory.isRegular("Plans/\(name)/README.md")
        }
    }

    func directory(series: String) throws -> FileTree {
        guard Checkout.isSeries(series) else { throw DocumentError.invalid("Invalid series name.") }
        try checkout.verify()
        return try checkout.directory.directory("Plans/\(series)")
    }

    public func seriesIdentity(series: String) throws -> String {
        try Identity.key([checkoutIdentity, series, directory(series: series).identity()])
    }

    public func verifyCheckout() throws {
        try checkout.verify()
    }

    /// Poll a whole checkout with two Git inventories. Reuse a parsed page map only
    /// after checking the original bytes, including same-size and same-mtime edits.
    /// Home can consume each discussion with the exact bytes used for that plan,
    /// without another Git inventory or retaining all of the source files.
    public func scan(
        inbox: ((String, InboxPlanInputs) -> Void)? = nil,
    ) throws -> [String: SeriesListing] {
        let before = try livePaths()
        let previous = cache.recent.withLock { $0 }
        var next: [String: PreviousRead] = [:]
        var result: [String: SeriesListing] = [:]
        var budget = 64 * 1024 * 1024
        for name in before.keys.sorted() {
            guard let paths = before[name], paths.contains("README.md") else { continue }
            let root = try directory(series: name)
            guard try root.isRegular("README.md") else { continue }
            let identity = try Identity.key([checkoutIdentity, name, root.identity()])
            do {
                let (current, inputs) = try scanSeries(
                    name,
                    root: root,
                    paths: paths,
                    identity: identity,
                    previous: previous[name],
                    includeInbox: inbox != nil,
                )
                if let inputs {
                    inbox?(name, inputs)
                }
                result[name] = .init(
                    identity: identity,
                    content: current.snapshot.content,
                    issue: nil,
                )
                let size = current.snapshot.inputs.values.reduce(0) { $0 + $1.count }
                if size <= budget, current.snapshot.content.issues.isEmpty {
                    next[name] = current
                    budget -= size
                }
            } catch {
                result[name] = .init(
                    identity: identity,
                    content: nil,
                    issue: error.localizedDescription,
                )
            }
        }
        guard try livePaths().samePaths(as: before)
        else { throw DocumentError.invalid("Library changed during scan. Refresh.") }
        cache.recent.withLock { $0 = next }
        return result
    }

    private func scanSeries(
        _ name: String,
        root: FileTree,
        paths: Set<String>,
        identity: String,
        previous: PreviousRead?,
        includeInbox: Bool,
    ) throws -> (PreviousRead, InboxPlanInputs?) {
        // A discussion transaction already holds the series lock.
        // A damaged journal must still leave the plan readable.
        let transaction = !includeInbox ? nil : try? DiscussionTransaction(
            library: self,
            series: name,
        )
        if let transaction {
            guard transaction.registration == identity
            else { throw DocumentError.invalid("Series replaced during scan.") }
        } else {
            try root.lockSeries()
        }
        defer {
            if transaction == nil {
                mr_unlock_directory(root.descriptor)
            }
        }
        try requireAvailable(series: name)
        let current: PreviousRead
        if let entry = previous, entry.paths.samePaths(as: paths),
           entry.identity == identity,
           entry.reusable(root)
        {
            current = entry
        } else {
            let snapshot = try SeriesMap.read(paths: paths) { try root.read(
                $0,
                limit: $1,
            ) }
            current = PreviousRead(paths: paths, identity: identity, snapshot: snapshot)
            guard try current.matches(root)
            else { throw DocumentError.invalid("Source changed during scan.") }
        }
        guard try seriesIdentity(series: name) == identity
        else { throw DocumentError.invalid("Series replaced during scan.") }
        guard let transaction else {
            return (current, nil)
        }
        return (current, try? inboxInputs(
            transaction: transaction,
            series: name,
            snapshot: current.snapshot,
        ))
    }

    public func read(series: String) throws -> SeriesSnapshot {
        let root = try directory(series: series)
        try root.lockSeries()
        defer { mr_unlock_directory(root.descriptor) }
        try requireAvailable(series: series)
        let value = try readLocked(series: series)
        guard try directory(series: series).identity() == root.identity() else {
            throw DocumentError.invalid("The series moved during this read.")
        }
        return value
    }

    /// A caller already holding the series lock must not take it a second time.
    func readLocked(series: String) throws -> SeriesSnapshot {
        let root = try directory(series: series)
        let paths = try livePaths().files(in: series) ?? []
        let snapshot = try SeriesMap.read(paths: paths) { path, limit in
            try root.read(path, limit: limit)
        }
        // The map and all included bytes must still agree. If a missing input
        // becomes available, a later refresh can replace the explicit error.
        guard try livePaths().files(in: series)?.samePaths(as: paths) == true,
              try directory(series: series).identity() == root.identity()
        else {
            throw DocumentError.invalid("Series changed during read. Refresh and try again.")
        }
        for (path, bytes) in snapshot.inputs {
            guard try root.read(path, limit: bytes.count) == bytes else {
                throw DocumentError.invalid("Series changed during read. Refresh and try again.")
            }
        }
        return snapshot
    }
}

enum SeriesMap {
    static let maxFile = 16 * 1024 * 1024
    static let maxSeries = 64 * 1024 * 1024
    static let maxPage = 2 * 1024 * 1024
    static let maxInputs = 512

    static func digest(_ inputs: [(String, String)], issues: [String]) -> String {
        var fields = ["mr-review-map-1"]
        for (path, digest) in inputs {
            fields += [
                path.precomposedStringWithCanonicalMapping,
                Reference.mediaType(path) ?? "text/markdown",
                digest,
            ]
        }
        return Identity.key(fields + ["issues"] + issues)
    }

    static func read(
        paths: Set<String>,
        load: (String, Int) throws -> Data,
    ) throws -> SeriesSnapshot {
        var inputs: [String: Data] = [:]
        var total = 0
        func take(_ path: String, limit: Int) throws -> Data {
            guard paths.listsExactly(path)
            else { throw DocumentError.invalid("Missing input: \(path)") }
            if let existing = inputs[path] {
                return existing
            }
            guard inputs.count < maxInputs
            else { throw DocumentError.invalid("Too many series inputs.") }
            let data = try load(path, min(limit, maxSeries - total))
            total += data.count
            guard data.count <= limit,
                  total <= maxSeries else { throw DocumentError.invalid("Series exceeds limit.") }
            inputs[path] = data
            return data
        }

        let overview = "README.md"
        var queue = [overview]
        var scheduled: Set<String> = [overview]
        var pages: [ReviewDocument] = []
        var requests: [FocusRequest] = []
        var issues: [String] = []
        var assets: [String: Data] = [:]
        var descriptors: [ReviewAsset] = []
        var embedded: Set<String> = []

        // Source is optional on the wire. Count JSON escaping too, since a
        // small quoted CSV can expand far beyond its original byte count.
        // The full bytes always stay in the input map and named archive.
        var sourceBudget = 4 * 1024 * 1024
        func inlineSource(_ data: Data) -> String? {
            guard data.count <= sourceBudget, let text = String(data: data, encoding: .utf8),
                  let encoded = try? JSONEncoder().encode(text) else { return nil }
            let size = encoded.count + ",\"source\":".utf8.count
            guard size <= sourceBudget else { return nil }
            sourceBudget -= size
            return text
        }

        func addAsset(path: String, data: Data, type: String) {
            let id = Reference.assetID(path)
            assets[id] = data
            let textual = type.hasPrefix("text/") || type == "application/json" || type == "image/svg+xml"
            descriptors.append(.init(
                id: id,
                path: path,
                digest: Identity.digest(data),
                mediaType: type,
                byteCount: data.count,
                source: textual ? inlineSource(data) : nil,
            ))
        }
        var cursor = 0
        while cursor < queue.count {
            let path = queue[cursor]
            cursor += 1
            let parsed: MarkdownPage
            do {
                parsed = try MarkdownPage(path: path, bytes: take(path, limit: maxPage))
            } catch {
                guard path != overview else { throw error }
                issues.append("Unavailable page: \(path)")
                continue
            }
            pages.append(parsed.document)
            requests.append(contentsOf: parsed.requests)
            issues.append(contentsOf: parsed.issues)
            let numbered = path == overview ? parsed.links.filter(Reference.isNumbered) + paths
                .filter(Reference.isNumbered).sorted() : []
            for candidate in numbered + parsed.links where scheduled.insert(candidate).inserted {
                guard scheduled.count <= maxInputs
                else { throw DocumentError.invalid("Too many linked pages.") }
                queue.append(candidate)
            }
            for key in parsed.diagrams.keys.sorted() {
                if let data = parsed.diagrams[key] {
                    addAsset(
                        path: key,
                        data: data,
                        type: "text/vnd.mermaid",
                    )
                }
            }
            for file in parsed.files where embedded.insert(file).inserted {
                guard let type = Reference.mediaType(file) else { continue }
                do { try addAsset(path: file, data: take(file, limit: maxFile), type: type) }
                catch { issues.append("Unavailable figure or data: \(file)") }
            }
        }
        let digests = inputs.sorted { $0.key < $1.key }.map { ($0.key, Identity.digest($0.value)) }
        let available = Set(assets.keys)
        // A short list can name the same large section repeatedly. Bound the
        // expanded references before retaining or encoding the entire result.
        guard requests.count <= 512
        else { throw DocumentError.invalid("Too many review focus entries.") }
        var remainingTargets = 65536
        let focus = try requests.map { request in
            let placement = request.place(in: pages, available: available)
            remainingTargets -= placement.blockIDs.count
            guard remainingTargets >= 0
            else { throw DocumentError.invalid("Review focus covers too many blocks.") }
            return placement
        }
        let content = ReviewContent(
            digest: digest(digests, issues: issues),
            pages: pages,
            focus: focus,
            assets: descriptors,
            issues: issues,
        )
        return SeriesSnapshot(content: content, assets: assets, inputs: inputs)
    }
}
