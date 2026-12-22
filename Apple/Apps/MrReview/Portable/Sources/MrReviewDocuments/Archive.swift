import Foundation
import MrReviewAPI

/// One operation's view of history. Only fully verified entries enter the cache.
/// A pinned read follows its own parents, so damage to a sibling needn't hide it.
final class Archive {
    private let seriesName: String
    private let root: FileTree
    private let versions: FileTree?
    private var staged: (id: String, directory: FileTree)?
    private var duplicates: Set<String> = []
    private var rejected: Set<String> = []
    private var metadataRemaining = 64 * 1024 * 1024
    private(set) var names: [String: String] = [:]
    private(set) var entries: [String: RevisionEntry] = [:]
    private(set) var revisions: [String: ReviewRevision] = [:]
    private(set) var checksums: [String: String] = [:]

    static func versions(in series: FileTree) throws -> FileTree? {
        guard try series.exists("review", directory: false) else { return nil }
        let review = try series.directory("review")
        guard try review.exists("versions", directory: false) else { return nil }
        return try review.directory("versions")
    }

    init(series: FileTree, name: String) throws {
        root = series
        seriesName = name
        versions = try Self.versions(in: series)
        for name in try versions?.children() ?? [] {
            let id = String(name.prefix(36))
            if names.updateValue(name, forKey: id) != nil {
                duplicates.insert(id)
            }
        }
    }

    func currentGuidance() throws -> [GuidanceReference] {
        let discussion = try DiscussionIndex(root: root, series: seriesName)
        try discussion.requireValid()
        return discussion.references
    }

    func validateStaged(id: String, name: String, directory: FileTree) throws -> ReviewRevision {
        guard names[id] == nil else { throw DocumentError.invalid("Revision ID collision.") }
        names[id] = name
        staged = (id, directory)
        _ = try read(id)
        return try revision(id)
    }

    private func folder(_ id: String) throws -> FileTree {
        if let staged, staged.id == id {
            return staged.directory
        }
        guard let name = names[id], let versions else {
            throw DocumentError.invalid("Missing revision \(id).")
        }
        return try versions.directory(name)
    }

    func entry(_ id: String) throws -> RevisionEntry {
        guard let entry = entries[id]
        else { throw DocumentError.invalid("Unknown revision \(id).") }
        return entry
    }

    func revision(_ id: String) throws -> ReviewRevision {
        guard let revision = revisions[id]
        else { throw DocumentError.invalid("Unknown revision \(id).") }
        return revision
    }

    var tips: [String] {
        Set(entries.keys).subtracting(entries.values.flatMap(\.parents)).sorted()
    }

    func loadAll(requireSingleTip: Bool) throws -> [ReviewRevision] {
        for id in names.keys.sorted() where entries[id] == nil {
            _ = try read(id)
        }
        return try ordered(requireSingleTip: requireSingleTip)
    }

    func reviewHistory() throws -> ValidatedHistory {
        var issue: String?
        for id in names.keys.sorted() where entries[id] == nil {
            do { _ = try read(id) }
            catch {
                issue = "Some named revisions could not be verified. Run mr-review check before relying on the timeline."
            }
        }
        let verified = try ordered(requireSingleTip: false)
        let fields = checksums.values.sorted() + (issue == nil ? [] : ["incomplete"])
        return ValidatedHistory(
            revisions: verified,
            digest: verified.isEmpty ? nil : Identity.key(fields),
            issue: issue,
        )
    }

    private func ordered(requireSingleTip: Bool) throws -> [ReviewRevision] {
        if let only = tips.first, tips.count == 1 {
            return try entry(only).order.map(revision)
        }
        guard !requireSingleTip || entries.isEmpty else {
            throw DocumentError
                .invalid(
                    "Reconcile divergent tips before publication: \(tips.joined(separator: ", "))",
                )
        }
        // An unresolved fork has no reading order. Group by ancestor count only
        // to make the branch list deterministic, never to select a winning tip.
        return revisions.values.sorted { ($0.order.count, $0.id) < ($1.order.count, $1.id) }
    }

    private struct Pending {
        let item: RevisionEntry
        let checksum: String
    }

    func read(_ target: String) throws -> SeriesSnapshot {
        // Use an explicit stack. A long chain, including a deliberately cyclic
        // one, must not consume the service thread's call stack.
        var visiting: Set<String> = []
        var stack: [(id: String, pending: Pending?)] = [(target, nil)]
        while let (id, pending) = stack.popLast() {
            do {
                if let pending {
                    let snapshot = try verify(pending)
                    visiting.remove(id)
                    if id == target {
                        return snapshot
                    }
                } else if id == target || entries[id] == nil {
                    guard RevisionEntry.validID(id), !duplicates.contains(id),
                          !rejected.contains(id),
                          visiting.insert(id).inserted
                    else {
                        throw DocumentError.invalid("Invalid, duplicate or cyclic revision.")
                    }
                    let pending = try inspect(id)
                    stack.append((id, pending))
                    for parent in pending.item.parents {
                        stack.append((parent, nil))
                    }
                }
            } catch {
                // Every unfinished descendant depends on this failed input.
                // Do not retry the same damaged ancestry for each sibling.
                rejected.formUnion(visiting)
                throw DocumentError.invalid("\(names[id] ?? id): \(error.localizedDescription)")
            }
        }
        throw DocumentError.invalid("Missing revision \(target).")
    }

    private func inspect(_ id: String) throws -> Pending {
        let directory = try folder(id)
        let metadata = try directory.read(
            RevisionEntry.inventory,
            limit: RevisionEntry.metadataLimit,
        )
        try accountForMetadata(metadata.count)
        let item = try RevisionEntry.decode(metadata)
        guard item.series == seriesName, item.id == id, names[id] == RevisionEntry.name(
                  id: id,
                  title: item.title,
              ),
              item.parents == Set(item.parents).sorted()
        else {
            throw DocumentError.invalid("Invalid identity or parent list.")
        }
        return Pending(item: item, checksum: Identity.digest(metadata))
    }

    private func accountForMetadata(_ count: Int) throws {
        metadataRemaining -= count
        guard metadataRemaining >= 0
        else { throw DocumentError.invalid("Revision metadata exceeds 64 MiB.") }
    }

    private func verify(_ pending: Pending) throws -> SeriesSnapshot {
        let item = pending.item
        if let references = item.guidance {
            _ = try DiscussionIndex.captured(references, root: root, series: seriesName)
        }
        let id = item.id
        let directory = try folder(id)
        let parents = try item.parents.map(entry)
        try validateOrder(item, parents: parents)
        let paths = Set(item.inputs.map(\.path))
        guard item.inputs.count <= SeriesMap.maxInputs,
              paths.sorted() == item.inputs.map(\.path)
        else {
            throw DocumentError.invalid("Invalid input inventory.")
        }
        let ancestors = Set(item.order.dropLast())
        var owned: Set<String> = [RevisionEntry.inventory, RevisionEntry.log]
        for input in item.inputs {
            _ = try FileTree.components(input.path)
            if input.owner == id {
                owned.insert(input.file)
            } else {
                guard ancestors.contains(input.owner),
                      try entry(input.owner).inputs.contains(input)
                else {
                    throw DocumentError.invalid("Invalid source for \(input.path).")
                }
            }
        }
        try directory.requireFiles(owned)
        let log = try directory.read(RevisionEntry.log, limit: RevisionEntry.metadataLimit)
        try accountForMetadata(log.count)
        let changes = try RevisionEntry.changes(parents: parents, inputs: item.inputs)
        try accountForMetadata(JSONEncoder().encode(changes).count)
        let summary = try item.revision(log: log, names: names, entries: parents, changes: changes)
        try RevisionEntry.requireReasons(summary.explanation, changes: changes)
        let byPath = Dictionary(uniqueKeysWithValues: item.inputs.map { ($0.path, $0) })
        let snapshot = try SeriesMap.read(paths: paths) { path, limit in
            guard let input = byPath[path]
            else { throw DocumentError.invalid("Missing input \(path).") }
            let bytes = try self.folder(input.owner).read(input.file, limit: limit)
            guard Identity.digest(bytes) == input.digest else {
                throw DocumentError.invalid("Changed archived input \(path).")
            }
            return bytes
        }
        try snapshot.requireComplete()
        guard Set(snapshot.inputs.keys) == paths, snapshot.content.digest == item.digest else {
            throw DocumentError.invalid("Captured input coverage or digest mismatch.")
        }
        entries[id] = item
        revisions[id] = summary
        checksums[id] = pending.checksum
        return snapshot
    }

    private func validateOrder(_ item: RevisionEntry, parents: [RevisionEntry]) throws {
        if parents.count <= 1 {
            guard item.base == parents.first?.id,
                  item.order == (parents.first?.order ?? []) + [item.id]
            else {
                throw DocumentError
                    .invalid(
                        "A normal revision must extend its parent's order and comparison base.",
                    )
            }
            return
        }
        let expected = Set(parents.flatMap(\.order))
        guard let base = item.base, item.parents.contains(base), item.order.last == item.id,
              item.order.count == expected.count + 1, Set(item.order.dropLast()) == expected,
              parents.allSatisfy({ Set($0.order.dropLast()).isDisjoint(with: item.parents) })
        else {
            throw DocumentError
                .invalid(
                    "Supply every distinct tip, one comparison parent and every ancestor once.",
                )
        }
        var seen: Set<String> = []
        for ancestor in item.order.dropLast() {
            guard try Set(entry(ancestor).parents).isSubset(of: seen) else {
                throw DocumentError.invalid("Place each parent before its children.")
            }
            seen.insert(ancestor)
        }
    }
}

extension SeriesSnapshot {
    func requireComplete() throws {
        guard content.issues.isEmpty else {
            throw DocumentError.invalid(content.issues.joined(separator: "\n"))
        }
    }
}

/// Repeated service polls can skip parsing only after proving the exact
/// validated file set still exists and every byte still matches.
struct ArchiveProof: Sendable {
    let history: ValidatedHistory
    let files: [String: [String: String]]
}

extension Archive {
    func proof(for history: ValidatedHistory) throws -> ArchiveProof? {
        // Captured prefixes and evidence live outside versions/. Always revalidate
        // them, including when a later append left the captured prefix unchanged.
        guard history.issue == nil, !entries.isEmpty,
              !entries.values.contains(where: { $0.guidance?.isEmpty == false }) else { return nil }
        var files: [String: [String: String]] = [:]
        for (id, item) in entries {
            guard let name = names[id], let checksum = checksums[id] else {
                throw DocumentError.invalid("Incomplete validation for \(id).")
            }
            var expected = [RevisionEntry.inventory: checksum, RevisionEntry.log: item.logDigest]
            for input in item.inputs where input.owner == id {
                expected[input.file] = input.digest
            }
            files[name] = expected
        }
        return ArchiveProof(history: history, files: files)
    }

    func matches(_ proof: ArchiveProof) -> Bool {
        do { return try sameFiles(as: proof) }
        catch {
            // Revalidate from scratch so missing bytes appear as damaged
            // history while other verified entries remain readable.
            return false
        }
    }

    private func sameFiles(as proof: ArchiveProof) throws -> Bool {
        guard duplicates.isEmpty, Set(names.values) == Set(proof.files.keys),
              let versions else { return false }
        for (name, expected) in proof.files {
            let directory = try versions.directory(name)
            try directory.requireFiles(Set(expected.keys))
            for (path, digest) in expected {
                guard try Identity.digest(directory.read(path, limit: SeriesMap.maxFile)) == digest
                else { return false }
            }
        }
        return true
    }
}
