import Foundation
import MrReviewAPI

extension FileReview {
    var retainedHashes: Set<String> {
        var hashes = Set(undo?.previous.mark?.evidence.map(\.hash) ?? [])
        for entry in entries.values {
            hashes.formUnion(entry.item.page?.map(\.hash) ?? [])
            hashes.formUnion(entry.decision.mark?.evidence.map(\.hash) ?? [])
        }
        return hashes
    }

    mutating func audit(storage: ProgressStorage) {
        let failures = storage.failures(self)
        for key in entries.keys {
            if entries[key]?.decision.mark?.evidence
                .contains(where: { failures.contains($0.hash) }) == true
            {
                entries[key]?.decision.interrupted = true
                entries[key]?.decision.lostEvidence = true
            }
        }
        if let inventory {
            let view = ProgressView(displayed: inventory, latest: inventory, current: true)
            remaining = view.rows(self, missing: failures).count { $0.1.state == .remaining }
        }
    }
}

extension ProgressLedger {
    mutating func observe(_ inventory: ProgressInventory, storage: ProgressStorage) {
        let scope = inventory.review.scope
        guard var review = reviews[scope] else { return }
        review.observe(inventory)
        review.audit(storage: storage)
        for hash in review.retainedHashes {
            unreferenced[hash] = nil
        }
        reviews[scope] = review
        version = UUID()
    }
}

extension Library {
    func beginProgress() throws {
        if progressOperations == 0, (nextProgressSweep ?? .distantPast) <= Date() {
            try auditProgress(now: Date())
        }
        progressOperations += 1
    }

    /// The installation has one writer. Sweep only while no evidence capture
    /// or comparison is in flight. Age from first observed release, never the
    /// creation date of a blob that may have been referenced for years.
    func auditProgress(now: Date) throws {
        guard progressOperations == 0 else { return }
        let storage = progressStorage
        var ledger = state.progress ?? ProgressLedger()
        var retained = Set<String>()
        for scope in ledger.reviews.keys {
            guard var review = ledger.reviews[scope] else { continue }
            review.audit(storage: storage)
            retained.formUnion(review.retainedHashes)
            if ledger.reviews[scope] != review {
                ledger.version = UUID()
            }
            ledger.reviews[scope] = review
        }
        if FileManager.default.fileExists(atPath: storage.directory.path) {
            try Installation.secureDirectory(storage.directory)
            var waiting = [String: Date]()
            for hash in try FileManager.default.contentsOfDirectory(atPath: storage.directory.path)
                where PullGit.isHex(hash, length: 64) && !retained.contains(hash)
            {
                let released = ledger.unreferenced[hash] ?? now
                if now.timeIntervalSince(released) >= 30 * 86400 {
                    try FileManager.default.removeItem(at: storage.url(hash))
                } else {
                    waiting[hash] = released
                }
            }
            ledger.unreferenced = waiting
        }
        if state.progress != nil || !ledger.unreferenced.isEmpty {
            try saveProgress(ledger)
        }
        nextProgressSweep = now.addingTimeInterval(86400)
    }
}
