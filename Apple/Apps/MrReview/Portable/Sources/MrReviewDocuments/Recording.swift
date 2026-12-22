import Foundation
import MrReviewAPI

extension PlanLibrary {
    public func prepare(series: String, reconciling: Bool = false) throws -> PreparedRevision {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        let registration = transaction.registration
        let archive = try Archive(series: transaction.root, name: series)
        _ = try archive.loadAll(requireSingleTip: !reconciling)
        guard !reconciling || archive.tips.count > 1 else {
            throw DocumentError.invalid("Reconciliation requires divergent tips.")
        }
        let id = UUID().uuidString.lowercased()
        let draft = try readLocked(series: series)
        try draft.requireComplete()
        let inputs = archive.inventory(id: id, draft: draft)
        return try archive.request(id: id, registration: registration, draft: draft, inputs: inputs)
    }

    public func record(
        series: String,
        request: PreparedRevision,
        title: String,
        author: String,
        explanation: String,
        order: [String] = [],
        base: String? = nil,
    ) throws -> ReviewRevision {
        let transaction = try DiscussionTransaction(library: self, series: series)
        defer { withExtendedLifetime(transaction) {} }
        let root = transaction.root
        guard RevisionEntry.validID(request.id),
              try seriesIdentity(series: series) == request.registration
        else {
            throw DocumentError
                .invalid("The request does not belong to this checkout, branch and series.")
        }
        let archive = try Archive(series: root, name: series)
        if archive.names[request.id] != nil {
            // Lost acknowledgement. Deliberately independent of the live draft,
            // later revisions, and unrelated damage on another branch.
            _ = try archive.read(request.id)
            let item = try archive.entry(request.id)
            let existing = try archive.revision(request.id)
            let choices = try archive.choices(parents: item.parents, order: order, base: base)
            guard item.parents == request.parents, item.digest == request.digest,
                  request.changes == existing.changes, item.guidance == request.guidance,
                  item.title.utf8.elementsEqual(title.utf8),
                  item.author.utf8.elementsEqual(author.utf8),
                  existing.explanation.utf8.elementsEqual(explanation.utf8),
                  item.base == choices.base, item.order == choices.order + [request.id]
            else {
                throw DocumentError
                    .invalid("This revision ID was already installed with different inputs.")
            }
            return existing
        }
        _ = try archive.loadAll(requireSingleTip: false)
        let choices = try archive.choices(parents: request.parents, order: order, base: base)
        let draft = try readLocked(series: series)
        try draft.requireComplete()
        let inputs = archive.inventory(id: request.id, draft: draft)
        guard try archive.request(
            id: request.id,
            registration: request.registration,
            draft: draft,
            inputs: inputs,
        ) == request else {
            throw DocumentError
                .invalid(
                    "Parents, guidance or draft changed. Prepare and review a fresh comparison.",
                )
        }
        try RevisionEntry.requireReasons(explanation, changes: request.changes)
        let created = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))
        let name = RevisionEntry.name(id: request.id, title: title)
        let header = try RevisionEntry.header(
            id: request.id,
            title: title,
            author: author,
            created: created,
            parents: request.parents,
            base: choices.base,
            names: archive.names,
        )
        var names = archive.names
        names[request.id] = name
        let footer = try RevisionEntry.sources(
            inputs: inputs,
            parents: request.parents.map(archive.entry),
            names: names,
            changes: request.changes,
        )
        let log = Data((header + explanation + footer).utf8)
        let item = RevisionEntry(
            format: 2,
            series: series,
            id: request.id,
            title: title,
            author: author,
            created: created,
            digest: request.digest,
            parents: request.parents,
            base: choices.base,
            order: choices.order + [request.id],
            inputs: inputs,
            logDigest: Identity.digest(log),
            guidance: request.guidance,
        )
        let checksums = archive.checksums
        // Staging lives outside discovery. Interrupted or rejected stages are
        // quarantined here and never reused by another attempt.
        let admin = try FileTree(root: checkout.git)
        let stageName = "mr-review-stage-" + UUID().uuidString.lowercased()
        let stage = try admin.createDirectory(stageName, exclusive: true)
        try stage.writeNew(RevisionEntry.log, bytes: log)
        try stage.writeNew(RevisionEntry.inventory, bytes: item.encoded())
        for input in inputs where input.owner == request.id {
            guard let bytes = draft.inputs[input.path]
            else { throw DocumentError.invalid("Missing staged input.") }
            try stage.writeNew(input.file, bytes: bytes)
        }
        let installed = try archive.validateStaged(id: request.id, name: name, directory: stage)
        let versions = try root.createDirectory("review", exclusive: false).createDirectory(
            "versions",
            exclusive: false,
        )
        let current = try Archive(series: root, name: series)
        _ = try current.loadAll(requireSingleTip: false)
        let latest = try readLocked(series: series)
        guard try current.currentGuidance() == request.guidance,
              current.checksums == checksums, latest.content.digest == request.digest,
              try seriesIdentity(series: series) == request.registration,
              try Archive.versions(in: root)?.identity() == versions.identity(),
              try admin.directory(stageName).identity() == stage.identity()
        else {
            throw DocumentError
                .invalid(
                    "Inputs or destination changed while recording. Inspect history and prepare again.",
                )
        }
        try admin.install(stageName, into: versions, as: name)
        return installed
    }
}

extension Archive {
    fileprivate func inventory(id: String, draft: SeriesSnapshot) -> [StoredInput] {
        // Reuse even a reverted input. Only entries that actually own a copy
        // qualify. Determinism matters when several branches captured the same bytes.
        var owners: [String: [String: String]] = [:]
        for key in entries.keys.sorted() {
            for input in entries[key]?.inputs ?? [] where input.owner == key {
                owners[input.path, default: [:]][input.digest] = key
            }
        }
        return draft.inputs.map { path, bytes in
            let digest = Identity.digest(bytes)
            return StoredInput(path: path, owner: owners[path]?[digest] ?? id, digest: digest)
        }.sorted { $0.path < $1.path }
    }

    fileprivate func request(
        id: String,
        registration: String,
        draft: SeriesSnapshot,
        inputs: [StoredInput],
    ) throws -> PreparedRevision {
        let parents = tips
        let changes = try RevisionEntry.changes(parents: parents.map(entry), inputs: inputs)
        return try PreparedRevision(
            id: id,
            parents: parents,
            digest: draft.content.digest,
            changes: changes,
            registration: registration,
            guidance: currentGuidance(),
        )
    }

    fileprivate func choices(
        parents: [String],
        order: [String],
        base: String?,
    ) throws -> (order: [String], base: String?) {
        if parents.count > 1 {
            guard let base, parents.contains(base), !order.isEmpty else {
                throw DocumentError
                    .invalid(
                        "Reconciliation needs a comparison parent and the complete ancestor order.",
                    )
            }
            return (order, base)
        }
        guard order.isEmpty,
              base == nil
        else { throw DocumentError.invalid("Only reconciliation accepts order and base.") }
        guard let parent = parents.first else { return ([], nil) }
        return try (entry(parent).order, parent)
    }
}
