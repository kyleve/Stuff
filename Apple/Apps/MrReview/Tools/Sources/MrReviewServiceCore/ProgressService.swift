import Foundation
import MrReviewAPI
import MrReviewDocuments

extension Library {
    var progressStorage: ProgressStorage {
        ProgressStorage(
            directory: installation.generation.appending(path: "progress-inputs"),
            checks: progressChecks,
        )
    }

    func progressVersion(token: String) throws -> UUID {
        _ = try authorize(token)
        return state.progress?.version ?? UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
    }

    /// A refresh can be the only time the service sees a file disappear.
    /// Record that transition even when nobody opens the progress controls.
    /// Skip unchanged plans and plans that have never tracked progress.
    func observePlanProgress(_ summaries: [ReviewSummary], in next: inout LibraryState) throws {
        guard var ledger = next.progress else { return }
        for summary in summaries where !summary.paused && !summary.digest.isEmpty {
            guard let review = ledger.reviews[.plan(summary.id)],
                  review.inventory?.planDigest != summary.digest else { continue }
            let documents = try checkout(id: summary.worktree).documents
            let snapshot = try documents.read(series: summary.series)
            guard snapshot.content.digest == summary.digest,
                  try documents.seriesIdentity(series: summary.series) == summary.seriesIdentity,
                  let page = snapshot.content.pages.first else { throw Access.stale }
            let destination = ReviewDestination(
                reviewID: summary.id,
                pageID: page.id,
                digest: summary.digest,
            )
            let current = try progressStorage.plan(snapshot, review: .plan(destination))
            ledger.observe(current, storage: progressStorage)
        }
        next.progress = ledger
    }

    func observePullProgress(_ pin: PinnedPull, source: PullRepository, comparison: String) throws {
        let id = pin.metadata.summary.id
        guard var ledger = state.progress,
              let review = ledger.reviews[.pull(source.registration, id.number)],
              review.inventory?.review.endpoint != comparison else { return }
        let destination = PullDestination(
            id: id,
            registration: source.registration,
            comparison: comparison,
            fileID: nil,
            side: nil,
            lines: nil,
        )
        try ledger.observe(pin.progress(review: .pull(destination)), storage: progressStorage)
        try saveProgress(ledger)
    }

    func saveProgress(_ proposed: ProgressLedger) throws {
        guard proposed != state.progress else { return }
        var ledger = proposed
        if !ledger.unreferenced.isEmpty {
            for review in ledger.reviews.values {
                for hash in review.retainedHashes {
                    ledger.unreferenced[hash] = nil
                }
            }
        }
        let changed = ledger.version != state.progress?.version
        var next = state
        next.progress = ledger
        try store.save(next)
        notify(changed: changed, resource: .progress)
    }

    /// A retry or a late visit can refer to a draft that no longer exists.
    /// Check its authority independently from resolving today's contents.
    private func progressAccess(_ review: ProgressReview, token: String) async throws {
        switch review {
            case let .pull(pin):
                let source = try await verifyPullAccess(id: pin.id, token: token)
                guard source.registration == pin.registration else { throw Access.stale }
            case let .plan(page):
                if let association = page.association {
                    _ = try await verifyPullAccess(id: association.id, token: token)
                    // The association proves where the reader entered the plan.
                    // The same authorized reader can move through its history
                    // or return to the draft without changing that proof.
                    try checkAssociation(association, reviewID: page.reviewID, token: token)
                }
                _ = try selected(page.reviewID, token: token)
        }
    }

    func progressView(
        _ review: ProgressReview,
        token: String,
        fresh: Bool,
    ) async throws -> ProgressView {
        try await progressAccess(review, token: token)
        switch review {
            case let .pull(pin):
                let source = try pullSource(id: pin.id, token: token)
                guard source.registration == pin.registration else { throw Access.stale }
                let canonical = ProgressReview.pull(PullDestination(
                    id: PullID(repository: source.name, number: pin.id.number),
                    registration: pin.registration,
                    comparison: pin.comparison,
                    fileID: nil,
                    side: nil,
                    lines: nil,
                ))
                let inventory = try await checkedPull(pin.id, source, token) { files in
                    try files.read(pin.comparison, id: pin.id).progress(review: canonical)
                }
                var status = try await ruleStatus(
                    id: pin.id,
                    source: source,
                    token: token,
                    fresh: fresh,
                )
                if !fresh, inventory.summary != status.summary {
                    status = try await ruleStatus(
                        id: pin.id,
                        source: source,
                        token: token,
                        fresh: true,
                    )
                }
                let current = inventory.summary == status.summary
                return ProgressView(
                    displayed: inventory,
                    latest: current ? inventory : nil,
                    current: current,
                )
            case let .plan(page):
                let series = try selected(page.reviewID, token: token)
                let live = try snapshot(series: series, revision: nil)
                let livePage = ReviewDestination(
                    reviewID: page.reviewID,
                    pageID: live.content.pages.first?.id ?? page.pageID,
                    digest: live.content.digest,
                )
                let latest = try progressStorage.plan(live, review: .plan(livePage))
                if let revision = page.revision {
                    let historical = try snapshot(series: series, revision: revision)
                    let displayed = try progressStorage.plan(historical, review: review)
                    return ProgressView(displayed: displayed, latest: latest, current: false)
                }
                guard page.digest == nil || page.digest == live.content.digest
                else { throw Access.stale }
                let pinned = ReviewDestination(
                    reviewID: page.reviewID,
                    pageID: page.pageID,
                    section: page.section,
                    digest: live.content.digest,
                    from: page.from,
                    thread: page.thread,
                    note: page.note,
                    association: page.association,
                )
                let displayed = ProgressInventory(
                    review: .plan(pinned),
                    files: latest.files,
                    summary: nil,
                    planDigest: latest.planDigest,
                )
                return ProgressView(displayed: displayed, latest: latest, current: true)
        }
    }

    func progress(
        _ requested: ProgressReview,
        token: String,
        now: Date = Date(),
    ) async throws -> ProgressSnapshot {
        try beginProgress()
        defer { progressOperations -= 1 }
        let view = try await progressView(requested, token: token, fresh: false)
        let grant = try authorize(token)
        var ledger = state.progress ?? ProgressLedger()
        let scope = requested.scope
        var review = ledger.reviews[scope] ?? FileReview()
        let before = review
        if let latest = view.latest {
            review.observe(latest)
        }
        let missing = progressStorage.failures(review)
        let rows = view.rows(review, missing: missing)
        if let latest = view.latest {
            let current = ProgressView(displayed: latest, latest: latest, current: true)
            review.remaining = current.rows(review, missing: missing)
                .count { $0.1.state == .remaining }
        }
        if review != before {
            ledger.version = UUID()
        }
        // A device can reconnect months later with an unfinished visit to B
        // after A returned. Only a newer decision makes that visit obsolete.
        review.seen = review.seen.filter { _, visit in
            now.timeIntervalSince(visit.date) < 30 * 86400 ||
                (visit.outstanding && review.entries[visit.key]?.decisionEpoch == visit
                    .decisionEpoch)
        }
        for (key, row) in rows where !row.withdrawn && view.current {
            try review.remember(row, key: key, now: now)
        }
        ledger.reviews[scope] = review
        try saveProgress(ledger)
        let undo = rows.first { key, row in
            row.editable && review.undo?.key == key && review.undo?.fingerprint == row.target
                .fingerprint
        }?.1.target
        return ProgressSnapshot(
            review: view.displayed.review,
            version: ledger.version,
            current: view.current,
            files: rows.map(\.1),
            bookmarks: bookmarks(review, grant: grant),
            undo: undo,
        )
    }

    private func progressImage(_ blob: ProgressBlob) async throws -> Asset {
        guard let type = blob.mediaType else { throw Access.invalid }
        let bytes = try progressStorage.read(blob.hash)
        guard bytes.count <= 16 * 1024 * 1024 else { throw Access.unavailable }
        return try await preview(bytes, metadata: ReviewAsset(
            id: blob.key,
            path: blob.title,
            digest: blob.hash,
            mediaType: type,
            byteCount: bytes.count,
        ))
    }

    private func evidence(
        _ item: ProgressItem,
        review: ProgressReview,
        token: String,
    ) async throws -> [ProgressBlob] {
        if let blobs = item.page {
            for blob in blobs {
                if blob.isImage {
                    _ = try await progressImage(blob)
                } else {
                    _ = try progressStorage.read(blob.hash)
                }
            }
            return blobs
        }
        guard case let .pull(pin) = review else { throw Access.invalid }
        let source = try pullSource(id: pin.id, token: token)
        guard source.registration == pin.registration else { throw Access.stale }
        let storage = progressStorage
        return try await checkedPull(pin.id, source, token) { files in
            try files.progressEvidence(pin, item: item, storage: storage)
        }
    }

    private func replay(
        _ request: ProgressWrite,
        grant: DeviceGrant,
        ledger: ProgressLedger,
    ) throws -> ProgressReceipt? {
        guard let previous = ledger.receipts[request.id] else { return nil }
        guard previous.device == grant.id,
              try digest(reviewJSON(request)) == previous.request else { throw Access.stale }
        return previous.result
    }

    func writeProgress(_ request: ProgressWrite, token: String) async throws -> ProgressReceipt {
        try beginProgress()
        defer { progressOperations -= 1 }
        let target = request.target
        let scope = target.review.scope
        try await progressAccess(target.review, token: token)
        let grant = try authorize(token)
        if let ledger = state.progress, let prior = try replay(
            request,
            grant: grant,
            ledger: ledger,
        ) {
            return prior
        }
        var blobs: [ProgressBlob]?
        var view: ProgressView?
        switch request.action {
            case .opened: break
            case let .bookmark(location, _):
                try await progressAccess(location, token: token)
                try await progressAccess(target.review, token: token)
            default:
                if request.action == .review || request.action == .skip {
                    let first = try await progressView(target.review, token: token, fresh: false)
                    guard let item = first.displayed.files.first(where: { $0.id == target.fileID }),
                          item.fingerprint == target.fingerprint,
                          item.issue == nil else { throw Access.stale }
                    blobs = try await evidence(item, review: target.review, token: token)
                }
                if request.action == .acknowledge {
                    // A withdrawn file must still be inspectable. Its original
                    // Git pin or saved plan inputs can disappear after preview.
                    guard let entry = state.progress?.reviews[scope]?.entries.first(where: {
                        "withdrawn-" + $0.key == target.fileID
                    })?.value, entry.withdrawn, entry.item.issue == nil else { throw Access.stale }
                    _ = try await evidence(entry.item, review: entry.review, token: token)
                }
                // Materializing an image can suspend for a remote LFS read.
                // Verify the actual current version after that work, then
                // compare and commit without any further actor suspension.
                view = try await progressView(target.review, token: token, fresh: true)
        }
        _ = try authorize(token)
        guard var ledger = state.progress,
              var review = ledger.reviews[scope] else { throw Access.stale }
        if let prior = try replay(request, grant: grant, ledger: ledger) {
            return prior
        }
        let applied: Bool
        switch request.action {
            case .opened:
                applied = try review.open(target)
            case let .bookmark(location, sequence):
                applied = try review.bookmark(
                    target,
                    location: location,
                    sequence: sequence,
                    device: grant.id,
                    now: Date(),
                )
            default:
                guard let view, let latest = view.latest else { throw Access.stale }
                review.observe(latest)
                let rows = view.rows(review, missing: progressStorage.failures(review))
                guard let (key, row) = rows.first(where: { $0.1.target == target }),
                      row.editable,
                      request.action != .acknowledge || row.issue == nil else { throw Access.stale }
                try review.decide(request.action, key: key, target: target, evidence: blobs)
                applied = true
        }
        if applied {
            ledger.version = UUID()
            if let latest = review.inventory {
                let current = ProgressView(displayed: latest, latest: latest, current: true)
                let missing = progressStorage.failures(review)
                review.remaining = current.rows(review, missing: missing)
                    .count { $0.1.state == .remaining }
            }
        }
        let result = ProgressReceipt(id: request.id, applied: applied, version: ledger.version)
        ledger.reviews[scope] = review
        ledger.receipts[request.id] = try .init(
            device: grant.id,
            request: digest(reviewJSON(request)),
            result: result,
        )
        try saveProgress(ledger)
        return result
    }

    private func difference(
        _ target: ProgressTarget,
        token: String,
    ) async throws -> ProgressDifference {
        let view = try await progressView(target.review, token: token, fresh: false)
        guard let review = state.progress?.reviews[target.review.scope],
              let (key, row) = view.rows(review, missing: progressStorage.failures(review))
                  .first(where: { $0.1.target == target }),
              row.canCompare, let entry = review.entries[key] else { throw Access.stale }
        if row.withdrawn {
            let old = try await evidence(entry.item, review: entry.review, token: token)
            return ProgressDifference(
                before: entry.item.label,
                after: "Withdrawn",
                old: old,
                new: [],
            )
        }
        guard let mark = entry.decision.mark,
              let item = view.displayed.files.first(where: { $0.id == target.fileID })
        else { throw Access.stale }
        let new = try await evidence(item, review: target.review, token: token)
        return ProgressDifference(
            before: mark.item.label,
            after: item.label,
            old: mark.evidence,
            new: new,
        )
    }

    func compareProgress(
        _ target: ProgressTarget,
        token: String,
    ) async throws -> ProgressComparison {
        try beginProgress()
        defer { progressOperations -= 1 }
        let difference = try await difference(target, token: token)
        let storage = progressStorage
        let result = try await pullWork.run { difference.project(storage: storage) }
        try await progressAccess(target.review, token: token)
        return result
    }

    func progressSyntax(
        _ target: ProgressTarget,
        part: Int,
        token: String,
    ) async throws -> SyntaxPatch {
        try beginProgress()
        defer { progressOperations -= 1 }
        let difference = try await difference(target, token: token)
        guard difference.pairs.indices.contains(part) else { throw Access.invalid }
        // A part compares two decisions about the same side of a file.
        // The ordinary pull patch can have entirely different coordinates.
        let pair = difference.pairs[part]
        let before = pair.before?.isImage == true ? nil : pair.before
        let after = pair.after?.isImage == true ? nil : pair.after
        let storage = progressStorage
        let old = try await progressRuns(before, storage: storage)
        let new = try await progressRuns(after, storage: storage)
        let patch = try await pullWork.run {
            guard !old.isEmpty || !new.isEmpty else { return SyntaxPatch(old: [], new: []) }
            let lines = try storage.lines(before: before, after: after)
            return SyntaxPatch(old: old, new: new).displayed(in: lines)
        }
        try await progressAccess(target.review, token: token)
        try Task.checkCancellation()
        return patch
    }

    private func progressRuns(
        _ blob: ProgressBlob?,
        storage: ProgressStorage,
    ) async throws -> [SyntaxRun] {
        guard let blob, let language = blob.syntaxLanguage else { return [] }
        let bytes = try await pullWork.run { () throws -> Data? in
            let stamp = try ProgressChecks.Stamp(storage.url(blob.hash))
            guard stamp.size <= SyntaxCache.fileLimit else { return nil }
            return try storage.read(blob.hash)
        }
        guard let bytes else { return [] }
        return try await syntax.highlight(bytes, language: language)
    }

    func progressImage(
        _ target: ProgressTarget,
        part: Int,
        side: PullSide,
        token: String,
    ) async throws -> Asset {
        try beginProgress()
        defer { progressOperations -= 1 }
        let difference = try await difference(target, token: token)
        guard difference.pairs.indices.contains(part) else { throw Access.invalid }
        let pair = difference.pairs[part]
        guard let blob = side == .old ? pair.before : pair.after else { throw Access.missing }
        let result = try await progressImage(blob)
        try await progressAccess(target.review, token: token)
        return result
    }
}
