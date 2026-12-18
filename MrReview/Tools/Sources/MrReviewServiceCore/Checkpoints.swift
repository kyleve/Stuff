import Foundation
import MrReviewAPI
import MrReviewServiceStorage
import SwiftData

/// The SwiftData registration owns trust, private work and the pointer to the
/// current disposable file. Installing the file before committing that pointer
/// makes both normal saves and interrupted resets recoverable with one commit.
private struct RegistrationRecord: Codable {
    var service: UUID
    var state: LibraryState
    var snapshot: UUID?
}

private struct ReviewSnapshot: Codable, Equatable {
    let inventory: InventoryHistory
    let progress: ProgressLedger?
    let inbox: InboxState?
    let ruleVersion: UUID?
    let ruleOverrides: [RuleScope: RuleOverrides]?

    init(_ state: LibraryState) {
        inventory = state.inventory
        progress = state.progress
        inbox = state.inbox
        ruleVersion = state.ruleVersion
        ruleOverrides = state.ruleOverrides
    }

    func restore(into state: inout LibraryState) {
        state.inventory = inventory
        state.progress = progress
        state.inbox = inbox
        state.ruleVersion = ruleVersion
        state.ruleOverrides = ruleOverrides
    }
}

final class Checkpoints {
    private let context: ModelContext
    private let checkpoint: ServiceCheckpoint
    private let persist: (ModelContext) throws -> Void
    private let directory: URL
    private var snapshot: UUID?
    private(set) var service: UUID
    private(set) var current: LibraryState

    init(
        url: URL,
        checkout: String,
        createIfMissing: Bool = false,
        persist: @escaping (ModelContext) throws -> Void = { try $0.save() },
    ) throws {
        self.persist = persist
        directory = Self.snapshots(for: url)
        let container = try ServiceStorage.makeContainer(url: url)
        context = ModelContext(container)
        context.autosaveEnabled = false
        let rows = try context.fetch(FetchDescriptor<ServiceCheckpoint>())
        guard rows.count <= 1 else { throw HostProblem("The private registration is ambiguous.") }
        try Installation.secureDirectory(directory)
        if let row = rows.first {
            let record = try Self.decode(row, checkout: checkout)
            current = record.state
            service = record.service
            snapshot = record.snapshot
            if let snapshot {
                let url = directory.appending(path: snapshot.uuidString)
                do {
                    try JSONDecoder().decode(ReviewSnapshot.self, from: Data(contentsOf: url))
                        .restore(into: &current)
                } catch {
                    throw HostProblem(
                        "Cannot read review data. Stop the service, back up its home and inspect reset --preview. Pairing and private work remain in the registration.",
                    )
                }
            }
            checkpoint = row
        } else {
            guard createIfMissing
            else { throw HostProblem("Start the service before using its registration.") }
            current = LibraryState(checkout: checkout, port: 0)
            service = UUID()
            let record = RegistrationRecord(service: service, state: current, snapshot: nil)
            checkpoint = try ServiceCheckpoint(
                state: JSONEncoder().encode(record),
                registrationCount: 0,
                grantCount: 0,
            )
            context.insert(checkpoint)
            try persist(context)
        }
        try Self.clean(directory, keeping: snapshot)
    }

    private static func snapshots(for url: URL) -> URL {
        url.appendingPathExtension("snapshots")
    }

    private static func clean(_ directory: URL, keeping current: UUID?) throws {
        let fm = FileManager.default
        for name in try fm.contentsOfDirectory(atPath: directory.path)
            where UUID(uuidString: name) != nil && UUID(uuidString: name) != current
        {
            try fm.removeItem(at: directory.appending(path: name))
        }
    }

    private static func decode(
        _ row: ServiceCheckpoint,
        checkout: String?,
    ) throws -> RegistrationRecord {
        let record: RegistrationRecord
        do { record = try JSONDecoder().decode(RegistrationRecord.self, from: row.state) }
        catch {
            throw HostProblem(
                "Cannot read the protected registration. Keep the home intact and use compatible tools. A review reset cannot repair trust or delivery records.",
            )
        }
        guard checkout == nil || record.state.checkout == checkout else {
            throw HostProblem(
                "Checkout or branch changed. Restore the original checkout or establish a separate registration.",
            )
        }
        return record
    }

    private static func registration(at url: URL) throws -> (ModelContext, ServiceCheckpoint) {
        guard FileManager.default.fileExists(atPath: url.path) else { throw Access.unavailable }
        try Installation.secureDirectory(url.deletingLastPathComponent())
        let context = try ModelContext(ServiceStorage.makeContainer(url: url))
        context.autosaveEnabled = false
        let rows = try context.fetch(FetchDescriptor<ServiceCheckpoint>())
        guard rows.count == 1, let row = rows.first else { throw Access.unavailable }
        return (context, row)
    }

    /// Export must work after a branch switch and when the disposable snapshot
    /// cannot be read. The caller holds the exclusive installation lock.
    static func pending(at url: URL, holding _: Ownership) throws -> [String: [ReviewDraft]] {
        let (context, row) = try registration(at: url)
        defer { withExtendedLifetime(context) {} }
        return try decode(row, checkout: nil).state.drafts.mapValues(\.drafts)
            .filter { !$0.value.isEmpty }
    }

    static func reset(
        at url: URL,
        checkout: String,
        confirm: Bool,
        holding _: Ownership,
    ) throws -> String {
        let (context, row) = try registration(at: url)
        var record = try decode(row, checkout: checkout)
        let state = record.state
        let drafts = state.drafts.values.reduce(0) { $0 + $1.drafts.count }
        let code = (state.code ?? [:]).values.reduce(0) { $0 + $1.drafts.count }
        let report = """
        Reset clears review progress, inventory, reminders and temporary rules. Reconcile old queued work on each device. Pending agent questions need fresh permission.
        Keep \(state.grants.count) paired devices, revocations, registrations, \(drafts) plan drafts, \(code) code drafts, private replies and GitHub delivery records.
        """
        guard confirm else {
            return report + "\nBack up the private home, save pending device work and use reset --confirm to proceed."
        }
        let directory = snapshots(for: url)
        try Installation.secureDirectory(directory)
        // A crash before save leaves the old generation authoritative. After
        // save, startup removes orphan files and never opens the retired one.
        record.state.pauseAnswers()
        record.service = UUID()
        record.snapshot = nil
        row.state = try JSONEncoder().encode(record)
        try context.save()
        do { try clean(directory, keeping: nil) }
        catch {
            throw HostProblem(
                "Review data has reset. Check permissions on the private snapshots directory and restart to finish cleanup.",
            )
        }
        return report + "\nReview data reset. Restart the service and reconnect with the existing pairings."
    }

    func save(_ state: LibraryState) throws {
        guard state != current else { return }
        let review = ReviewSnapshot(state)
        var next = snapshot
        if review != ReviewSnapshot(current) {
            let id = UUID()
            try JSONEncoder().encode(review).write(
                to: directory.appending(path: id.uuidString),
                options: .atomic,
            )
            next = id
        }
        let record = RegistrationRecord(service: service, state: state, snapshot: next)
        checkpoint.state = try JSONEncoder().encode(record)
        checkpoint.registrationCount = state.registrations.count
        checkpoint.grantCount = state.grants.count
        do {
            try persist(context)
        } catch {
            context.rollback()
            throw error
        }
        let old = snapshot
        current = state
        snapshot = next
        if let old, old != next {
            // The commit is already visible. Cleanup can retry on restart.
            try? FileManager.default.removeItem(at: directory.appending(path: old.uuidString))
        }
    }
}
