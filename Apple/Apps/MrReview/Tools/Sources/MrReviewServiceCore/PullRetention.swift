import Darwin
import Foundation
import MrReviewAPI

/// Only speculative captures have a provable end of life. The service
/// cannot enumerate links held outside the app or drafts on an offline device.
struct PullRetention: Sendable {
    struct Report: Sendable {
        let comparisonCount: Int
        let unavailableCount: Int
        let eligibleCount: Int
        let eligibleBytes: Int64
        let previewID: String?
        let referenceCount: Int
    }

    enum Inventory: Equatable, Sendable {
        case unavailable
        case current([Int: PullMetadata], unresolved: Set<Int>)
    }

    /// Keep an unopened capture for at least 30 days, even if its PR closed
    /// immediately. Current metadata always wins over the age of the file.
    private static let grace: TimeInterval = 30 * 86400

    private static let removingPrefix = "removing-"

    private struct Candidate: Encodable, Sendable {
        let comparison: String
        let resuming: Bool
        let bytes: Int64
        let index: String?
    }

    /// A description edit can create a second pin for the same Git inputs.
    /// Read just the references and metadata, without retaining file manifests.
    private struct Header: Decodable {
        let metadata: PullMetadata
        let diff: References
    }

    private struct References: Codable, Hashable, Sendable {
        let id: String
        let base: String
        let mergeBase: String
        let head: String

        func names() throws -> [String] {
            guard PullGit.isHex(id, length: 64),
                  [base, mergeBase, head].allSatisfy({ PullGit.isHex($0, length: 40) })
            else { throw Access.invalid }
            let prefix = "refs/comparisons/\(id)/"
            return [prefix + "base " + base, prefix + "merge " + mergeBase, prefix + "head " + head]
        }
    }

    private struct Removal: Encodable, Sendable {
        let registration: UUID
        let candidates: [Candidate]
        /// Each group is one atomic Git ref transaction. An empty group
        /// still needs compaction after a previous interruption.
        let references: [[String]]
    }

    private let root: URL
    private let removals: [Removal]
    let report: Report

    init(
        installation: Installation,
        inventories: [UUID: Inventory],
        now: Date,
    ) throws {
        root = installation.generation.appending(path: "pulls")
        try Installation.verifyDirectory(installation.generation)
        var changes = [Removal]()
        var count = 0
        var unavailable = 0
        let files = FileManager.default
        if files.fileExists(atPath: root.path) {
            try Installation.verifyDirectory(root)
            for name in try files.contentsOfDirectory(atPath: root.path).sorted() {
                guard let id = UUID(uuidString: name), name == id.uuidString else { continue }
                do {
                    let repository = root.appending(path: name)
                    try Installation.verifyDirectory(repository)
                    let reviews = repository.appending(path: "reviews")
                    guard files.fileExists(atPath: reviews.path) else { continue }
                    try Installation.verifyDirectory(reviews)
                    let entries = try files.contentsOfDirectory(atPath: reviews.path).sorted()
                    let staged = entries.filter {
                        $0.hasPrefix(PullFiles.speculativePrefix) || $0
                            .hasPrefix(Self.removingPrefix)
                    }
                    let published = entries.filter { PullGit.isHex($0, length: 64) }
                    count += staged.count + published.count
                    // A retired registration can no longer publish. An enabled
                    // repository with a failed or missing inventory stays intact.
                    guard !staged.isEmpty else { continue }
                    let inventory = inventories[id] ?? .current([:], unresolved: [])
                    guard case let .current(current, unresolved) = inventory else {
                        unavailable += 1
                        continue
                    }
                    if let change = try Self.plan(
                        registration: id,
                        reviews: reviews,
                        staged: staged,
                        published: published,
                        current: current,
                        unresolved: unresolved,
                        now: now,
                    ) {
                        changes.append(change)
                    }
                } catch {
                    // Keep the storage report available when one registration
                    // has damaged evidence. It contributes no cleanup targets.
                    try Task.checkCancellation()
                    unavailable += 1
                }
            }
        }
        removals = changes
        let candidates = changes.flatMap(\.candidates)
        report = try Report(
            comparisonCount: count,
            unavailableCount: unavailable,
            eligibleCount: candidates.count,
            eligibleBytes: candidates.reduce(0) { $0 + $1.bytes },
            previewID: changes.isEmpty ? nil : digest(reviewJSON(changes)),
            referenceCount: changes.flatMap(\.references).reduce(0) { $0 + $1.count },
        )
    }

    private static func checkedFile(_ url: URL) throws -> stat {
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
              info.st_uid == getuid(), info.st_nlink == 1 else { throw Access.invalid }
        return info
    }

    private static func allocation(_ url: URL) throws -> Int64 {
        let values = try url.resourceValues(forKeys: [
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey,
        ])
        guard let bytes = values.totalFileAllocatedSize ?? values.fileAllocatedSize else {
            throw Access.unavailable
        }
        return Int64(bytes)
    }

    private static func header(_ url: URL, comparison: String) throws -> Header {
        let data = try Data(contentsOf: url)
        guard digest(data) == comparison else { throw Access.stale }
        return try JSONDecoder().decode(Header.self, from: data)
    }

    private static func plan(
        registration: UUID,
        reviews: URL,
        staged: [String],
        published: [String],
        current: [Int: PullMetadata],
        unresolved: Set<Int>,
        now: Date,
    ) throws -> Removal? {
        var candidates = [Candidate]()
        var expired = Set<References>()
        var retained = Set<References>()
        var recent = [String]()
        let pending = Set(staged.filter { $0.hasPrefix(removingPrefix) })
        var started = Set<References>()
        for name in staged {
            let resuming = name.hasPrefix(removingPrefix)
            let prefix = resuming ? removingPrefix : PullFiles.speculativePrefix
            let comparison = String(name.dropFirst(prefix.count))
            guard PullGit.isHex(comparison, length: 64) else { throw Access.invalid }
            let url = reviews.appending(path: name)
            let info = try checkedFile(url)
            let time = info.st_mtimespec
            let saved = TimeInterval(time.tv_sec) + TimeInterval(time.tv_nsec) / 1_000_000_000
            // Discovery may have recreated the exact comparison after the
            // previous cleanup stopped. Keep its new file, index and refs.
            if !resuming, now.timeIntervalSince1970 - saved < grace ||
                pending.contains(removingPrefix + comparison)
            {
                recent.append(name)
                continue
            }
            let pin = try header(url, comparison: comparison)
            let number = pin.metadata.summary.id.number
            if !resuming, unresolved.contains(number) || current[number] == pin.metadata {
                retained.insert(pin.diff)
                continue
            }
            let index = try reviews.appending(path: pin.metadata.summary.indexName())
            let matches: Bool
            if !resuming, FileManager.default.fileExists(atPath: index.path) {
                _ = try checkedFile(index)
                matches = try Data(contentsOf: index) == Data(comparison.utf8)
            } else {
                matches = false
            }
            let bytes = try allocation(url) + (matches ? allocation(index) : 0)
            candidates.append(Candidate(
                comparison: comparison,
                resuming: resuming,
                bytes: bytes,
                index: matches ? index.lastPathComponent : nil,
            ))
            expired.insert(pin.diff)
            if resuming {
                started.insert(pin.diff)
            }
        }
        guard !candidates.isEmpty else { return nil }

        // Avoid decoding the full store on a routine status check unless
        // there really is a candidate whose Git refs could be shared.
        for name in published + recent {
            let url = reviews.appending(path: name)
            _ = try checkedFile(url)
            try retained.insert(header(url, comparison: String(name.suffix(64))).diff)
        }

        // Refuse to compact an incomplete store. Even if an old published pin
        // has lost a ref, its commits may still be recoverable from loose objects.
        let git = reviews.deletingLastPathComponent().appending(path: "objects.git")
        try Installation.verifyDirectory(git)
        let output = try PullGitProcess.local(git, [
            "for-each-ref",
            "--format=%(refname) %(objectname)",
            "refs/comparisons",
        ])
        var refs = [Substring: String]()
        for line in String(decoding: output, as: UTF8.self).split(separator: "\n") {
            refs[line.prefix { $0 != " " }] = String(line)
        }
        // A missing ref is expected only after work began on a previous
        // attempt. A retained comparison always needs its whole group.
        var deletions = [[String]]()
        for diff in expired.union(retained).sorted(by: { $0.id < $1.id }) {
            let needed = retained.contains(diff)
            let remaining = try diff.names().filter { expected in
                let name = expected.prefix { $0 != " " }
                if !needed, started.contains(diff), refs[name] == nil {
                    return false
                }
                guard refs[name] == expected else { throw Access.stale }
                return true
            }
            if !needed {
                deletions.append(remaining)
            }
        }
        return Removal(registration: registration, candidates: candidates, references: deletions)
    }

    private func removeFile(_ url: URL) throws {
        // Never recurse if an entry was replaced with a directory.
        _ = try Self.checkedFile(url)
        guard unlink(url.path) == 0 else { throw Access.unavailable }
    }

    /// Move the verified bytes out of the reader's namespace before dropping
    /// any Git refs. They remain the durable retry record until Git finishes.
    fileprivate func apply() throws {
        for removal in removals {
            let directory = root.appending(path: removal.registration.uuidString)
            let reviews = directory.appending(path: "reviews")
            let git = directory.appending(path: "objects.git")
            try Installation.verifyDirectory(directory)
            try Installation.verifyDirectory(reviews)
            try Installation.verifyDirectory(git)
            for item in removal.candidates where !item.resuming {
                if let index = item.index {
                    try removeFile(reviews.appending(path: index))
                }
                let source = reviews.appending(path: PullFiles.speculativePrefix + item.comparison)
                _ = try Self.checkedFile(source)
                let target = reviews.appending(path: Self.removingPrefix + item.comparison)
                try FileManager.default.moveItem(at: source, to: target)
            }
            for group in removal.references where !group.isEmpty {
                let commands = group.flatMap { ["option no-deref", "delete " + $0] }
                try PullGitProcess.updateRefs(git, commands: commands)
            }
            if !removal.references.isEmpty {
                try PullGitProcess.compact(git)
            }
            for item in removal.candidates {
                try removeFile(reviews.appending(path: Self.removingPrefix + item.comparison))
            }
        }
    }
}

extension Library {
    private var retentionInventories: [UUID: PullRetention.Inventory] {
        var result = [UUID: PullRetention.Inventory]()
        for source in enabledSources.map(\.source) {
            let id = source.registration
            if let observation = pullObservations[id], let latest = observation.latest,
               latest.issue == nil, !denied(source)
            {
                // A complete open-PR list can still omit the comparison for a
                // partially loaded stack. Absence of metadata is not closure.
                let open = Set(latest.pulls.map(\.id.number))
                result[id] = .current(
                    observation.metadata,
                    unresolved: open.subtracting(observation.metadata.keys),
                )
            } else {
                result[id] = .unavailable
            }
        }
        return result
    }

    private func retentionPlan() async throws -> PullRetention {
        let inventory = retentionInventories
        let result = try await preparation.retention.run { [installation] in
            try PullRetention(installation: installation, inventories: inventory, now: Date())
        }
        guard !isStopped, inventory == retentionInventories else { throw Access.stale }
        if result.report.unavailableCount > 0 {
            diagnostics.record(.scanFailed, .zero)
        }
        return result
    }

    func storagePreview() async throws -> PullRetention.Report {
        guard !isStopped, preparation.maintenance == nil else { throw Access.stale }
        return try await retentionPlan().report
    }

    /// Ref updates share the same owner as the two capture lanes. Admit only
    /// when idle, block new captures during cleanup, and join it on shutdown.
    /// Published readers continue using their immutable files and Git refs.
    func cleanStorage(previewID: String) async throws {
        guard !isStopped, preparation.maintenance == nil, preparation.active.isEmpty,
              preparation.worker == nil, preparation.readersOpening == 0
        else {
            throw HostProblem("A comparison is loading. Refresh storage and try again.")
        }
        let task = Task {
            defer { preparation.maintenance = nil }
            let plan = try await retentionPlan()
            guard plan.report.previewID == previewID else { throw Access.stale }
            try await preparation.retention.run { try plan.apply() }
        }
        preparation.maintenance = task
        try await task.value
    }
}
