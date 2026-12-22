import Foundation
import MrReviewAPI

/// Keep the pause beside the discussion journal. A service reset must not
/// allow a local CLI or a freshly paired app to write into a half-repaired plan.
private struct Maintenance: Codable, Equatable {
    let id: UUID
    let registration: String
    let records: [String: String]
    let claims: [String: String]

    static func marker(_ series: String) -> String {
        "mr-review-maintenance-" + Identity
            .key([series.lowercased().precomposedStringWithCanonicalMapping])
    }
}

extension PlanLibrary {
    public static let pausedMessage = "Paused for plan maintenance. Keep drafts and retry after the owner resumes."

    public func isPaused(series: String) throws -> Bool {
        guard Checkout.isSeries(series) else { throw DocumentError.invalid("Invalid series name.") }
        return try FileTree(root: checkout.git).exists(Maintenance.marker(series), directory: false)
    }

    func requireAvailable(series: String) throws {
        if try isPaused(series: series) {
            throw DiscussionError.damaged(Self.pausedMessage)
        }
    }

    private func maintenanceRecord(series: String) throws -> Maintenance? {
        let admin = try FileTree(root: checkout.git)
        let name = Maintenance.marker(series)
        guard try admin.exists(name, directory: false) else { return nil }
        let data = try admin.read(name, limit: SeriesMap.maxFile)
        let record = try JSONDecoder().decode(Maintenance.self, from: data)
        guard try discussionJSON(record) == data else {
            throw DocumentError.invalid("Damaged maintenance record. Keep the series paused.")
        }
        return record
    }

    public func maintenanceID(series: String) throws -> UUID? {
        guard Checkout.isSeries(series) else { throw DocumentError.invalid("Invalid series name.") }
        return try maintenanceRecord(series: series)?.id
    }

    private func verifiedMaintenance(
        id: UUID,
        series: String,
        transaction: DiscussionTransaction,
    ) throws -> Maintenance {
        let draft = try readLocked(series: series)
        try draft.requireComplete()
        let scope = try ReviewScope(
            series: series,
            registration: transaction.registration,
            root: transaction.root,
            snapshot: draft,
        )
        let claims = try claimInventory(series: series)
        try transaction.verify()
        return Maintenance(
            id: id,
            registration: transaction.registration,
            records: scope.files.filter { $0.key.hasPrefix("review/") },
            claims: claims,
        )
    }

    public func pause(series: String) throws -> UUID {
        let transaction = try DiscussionTransaction(
            library: self,
            series: series,
            maintenance: true,
        )
        defer { withExtendedLifetime(transaction) {} }
        if let record = try maintenanceRecord(series: series) {
            guard record.registration == transaction.registration else { throw replacedPause }
            return record.id
        }
        let saved = try verifiedMaintenance(id: UUID(), series: series, transaction: transaction)
        let bytes = try discussionJSON(saved)
        guard bytes.count <= SeriesMap.maxFile else {
            throw DocumentError.invalid("Too many review records to pause safely.")
        }
        let stage = "mr-review-pausing-" + saved.id.uuidString
        let admin = transaction.admin
        try admin.writeNew(stage, bytes: bytes)
        try transaction.verify()
        try admin.install(stage, into: admin, as: Maintenance.marker(series))
        try admin.syncDirectory()
        return saved.id
    }

    private var replacedPause: DiscussionError {
        .conflict("The pause, checkout or series changed. Inspect the original registration.")
    }

    public func resume(series: String, pauseID: UUID) throws {
        let transaction = try DiscussionTransaction(
            library: self,
            series: series,
            maintenance: true,
        )
        defer { withExtendedLifetime(transaction) {} }
        guard let saved = try maintenanceRecord(series: series), saved.id == pauseID,
              saved.registration == transaction.registration else { throw replacedPause }
        let current = try verifiedMaintenance(id: pauseID, series: series, transaction: transaction)
        // A valid event chain copied from another branch can still contain a
        // resolution the owner never made here. Keep the registered discussion
        // intact and handle any new events through normal checked writes.
        guard current.claims == saved.claims,
              saved.records.allSatisfy({ current.records[$0.key] == $0.value }),
              current.records.keys.allSatisfy({
                  saved.records[$0] != nil || $0.hasPrefix("review/versions/")
              })
        else {
            throw DiscussionError.conflict(
                "Restore the saved discussion, evidence, decisions and earlier revisions before resuming. Preserve both copies for reconciliation.",
            )
        }
        guard try maintenanceRecord(series: series) == saved else { throw replacedPause }
        try transaction.verify()
        try transaction.admin.removeFile(Maintenance.marker(series))
        try transaction.admin.syncDirectory()
    }
}
