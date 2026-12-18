import Foundation
import SwiftData

/// One actor-confined context per operation. No caller can bypass validation with a count,
/// a bulk delete or a fetch that selects only a compatible subset of the affected records.
final class CheckedRecordContext {
    enum Purpose {
        case read
        case snapshot
        case transaction(author: String)
    }

    private let context: ModelContext
    private let purpose: Purpose
    let startingHistory: Int64
    private var generation: WhereDataGenerationID?
    private var checkedFamilies: Set<ObjectIdentifier> = []
    private var originals: [PersistentIdentifier: DataModelVersion] = [:]
    private var rejection: (any Error)?
    #if DEBUG
        var access: LocalStoreAccess.Operation?
    #endif

    init(_ container: ModelContainer, purpose: Purpose) throws {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        if case let .transaction(author) = purpose {
            context.author = author
        }
        self.context = context
        self.purpose = purpose
        // An import can race generation resolution itself, before the first domain query.
        startingHistory = try Self.historyHead(in: context)
    }

    private static func historyHead(in context: ModelContext) throws -> Int64 {
        var descriptor = HistoryDescriptor<DefaultHistoryTransaction>(
            sortBy: [SortDescriptor(\.transactionIdentifier, order: .reverse)],
        )
        descriptor.fetchLimit = 1
        return try context.fetchHistory(descriptor).first?.transactionIdentifier ?? .min
    }

    func historyChanged() throws -> Bool {
        if let rejection {
            throw rejection
        }
        #if DEBUG
            try access?.check()
        #endif
        return try historyAdvanced()
    }

    /// A scan can fail on a newer row while another writer retires that generation.
    /// Its history must still be checked even when the context has rejected a fetch.
    func historyAdvanced() throws -> Bool {
        try Self.historyHead(in: context) != startingHistory
    }

    func selectGeneration(_ id: WhereDataGenerationID) throws {
        #if DEBUG
            do {
                try access?.checkGeneration(id)
            } catch {
                // A caller can catch a rejected rotation after it has staged deletes.
                reject(error)
                throw error
            }
        #endif
        guard id != generation else { return }
        generation = id
        checkedFamilies.removeAll()
    }

    func checkFamily<Record: StoreRecord>(_ type: Record.Type) throws {
        let family = ObjectIdentifier(type)
        guard !checkedFamilies.contains(family) else { return }
        let unsupported = FetchDescriptor<Record>(predicate: Record.unsupportedRows)
        for row in try context.fetch(unsupported) {
            if let scoped = row as? any GenerationScopedRecord {
                guard let generation else { throw StoreRecordCompatibilityError.uncheckedRecord }
                let id = scoped.generationID ?? WhereDataGenerationID.initial.rawValue
                guard id == generation.rawValue else { continue }
            }
            _ = try row.checkedMinimum()
        }
        checkedFamilies.insert(family)
    }

    func fetch<Record: StoreRecord>(_ descriptor: FetchDescriptor<Record>) throws -> [Record] {
        if let rejection {
            throw rejection
        }
        do {
            #if DEBUG
                try access?.check()
            #endif
            // A future shape can put the date, id or other filter key somewhere this build
            // cannot see. Check the family before applying those predicates. Only reuse that
            // check within a single operation bracketed by the same durable history head.
            if descriptor.predicate != nil || descriptor.fetchLimit != nil
                || descriptor.fetchOffset != nil
            {
                try checkFamily(Record.self)
            }
            let rows = try context.fetch(descriptor)
            for row in rows {
                let version = try row.checkedMinimum()
                if case .transaction = purpose {
                    let id = row.persistentModelID
                    originals[id] = max(originals[id] ?? version, version)
                }
            }
            // Snapshots and writers check the entire operation at their outer boundary.
            if case .read = purpose, try historyChanged() {
                throw WhereStoreReadConflictError.changedDuringTransaction
            }
            return rows
        } catch {
            // A nested call can fail after earlier rows have been staged, and its caller can
            // catch the failure. The outer transaction must still discard those rows.
            reject(error)
            throw error
        }
    }

    func reject(_ error: any Error) {
        if rejection == nil {
            #if DEBUG
                access?.reject(error)
            #endif
            rejection = error
        }
    }

    func insert(_ row: some StoreRecord) {
        context.insert(row)
    }

    func delete(_ row: some StoreRecord) {
        context.delete(row)
    }

    /// Inspect the actual write set, including indirect deletes and changes made without
    /// calling an update helper (for example a nickname clear or a blob-only save).
    private func prepareSave() throws {
        if let rejection {
            throw rejection
        }
        for row in context.deletedModelsArray {
            guard let record = row as? any StoreRecord,
                  originals[row.persistentModelID] != nil
            else {
                throw StoreRecordCompatibilityError.uncheckedRecord
            }
            _ = try record.checkedMinimum()
        }
        let inserted = context.insertedModelsArray
        let newIDs = Set(inserted.map(\.persistentModelID))
        for row in inserted + context.changedModelsArray {
            guard let record = row as? any StoreRecord,
                  newIDs.contains(row.persistentModelID) || originals[row.persistentModelID] != nil
            else {
                throw StoreRecordCompatibilityError.uncheckedRecord
            }
            let existing = try record.checkedMinimum()
            let original = originals[row.persistentModelID] ?? existing
            let minimum = max(original, existing, record.contentMinimum)
            guard minimum <= .current else {
                throw StoreRecordCompatibilityError.requiresUpdate(minimum)
            }
            if record.minimumDataVersion != minimum.rawValue {
                record.minimumDataVersion = minimum.rawValue
            }
        }
    }

    func save() throws {
        do {
            try prepareSave()
        } catch {
            reject(error)
            throw error
        }
        guard try !historyChanged() else {
            throw WhereStoreReadConflictError.changedDuringTransaction
        }
        try context.save()
    }
}
