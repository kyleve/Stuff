import Foundation
import MrReviewAPI
import OSLog
import SwiftData

public enum DownloadLimit: Int, CaseIterable, Sendable {
    case small = 32
    case medium = 64
    case standard = 128
    case large = 256
    case extraLarge = 512
    case gigabyte = 1024

    public var bytes: Int {
        rawValue * 1024 * 1024
    }
}

public enum DownloadChange: Sendable {
    case limit(DownloadLimit)
    case clear
}

@Model
final class DownloadBudget {
    var mebibytes: Int
    init(_ limit: DownloadLimit) {
        mebibytes = limit.rawValue
    }
}

/// Reading an older draft must never make it the newest saved draft. Format 3
/// rows from earlier builds have no access date, so start with their save date.
protocol DownloadedRow: PersistentModel {
    var scope: String { get }
    var saved: Date { get }
    var lastRead: Date? { get set }
    var byteCount: Int { get }
}

/// Only these rows can be fetched again. Use the same inventory for measuring,
/// enforcing a smaller budget, and clearing downloads.
struct DownloadInventory {
    let discussions: [CachedDiscussion]
    let history: [CachedHistory]
    let plans: [CachedRead]
    let pulls: [CachedPull]
    let figures: [CachedImage]
    let registrations: [CachedPull]

    init(_ context: ModelContext) throws {
        discussions = try context.fetch(FetchDescriptor<CachedDiscussion>())
        history = try context.fetch(FetchDescriptor<CachedHistory>())
        plans = try context.fetch(FetchDescriptor<CachedRead>())
        let rows = try context.fetch(FetchDescriptor<CachedPull>())
        pulls = rows.filter { $0.registration != nil }
        registrations = rows.filter { $0.registration == nil }
        figures = try context.fetch(FetchDescriptor<CachedImage>())
    }

    private var downloads: [any DownloadedRow] {
        ClientStorageReport.Download.allCases.flatMap { category -> [any DownloadedRow] in
            switch category {
                case .discussions: discussions
                case .history: history
                case .plans: plans
                case .pulls: pulls
                case .figures: figures
            }
        }
    }

    func trim(to bytes: Int, in context: ModelContext) {
        let rows = downloads
        var used = rows.reduce(0) { $0 + $1.byteCount }
        guard used > bytes else { return }
        // A single oversized response cannot fit even by itself. Dropping it
        // first avoids losing the rest of a reader's offline library.
        let candidates = rows.filter { row in
            guard row.byteCount > bytes else { return true }
            context.delete(row)
            used -= row.byteCount
            return false
        }
        guard used > bytes else { return }
        for row in candidates
            .sorted(by: { ($0.lastRead ?? $0.saved) < ($1.lastRead ?? $1.saved) })
        {
            context.delete(row)
            used -= row.byteCount
            if used <= bytes {
                break
            }
        }
    }

    func clear(in context: ModelContext) {
        for row in downloads {
            context.delete(row)
        }
    }
}

extension DeviceStore {
    /// Reopening a diff can hit the same patch many times while scrolling.
    /// Persist at most one access per minute per row to limit SQLite writes.
    private static let accessInterval: TimeInterval = 60

    func accessed(_ row: any DownloadedRow) throws {
        let now = Date.now
        if let previous = row.lastRead,
           (0 ..< Self.accessInterval).contains(now.timeIntervalSince(previous))
        {
            return
        }
        do {
            try transaction(scope: row.scope) {
                row.lastRead = now
            }
        } catch let error as ReviewClientError {
            throw error
        } catch {
            // A full disk can prevent a metadata write. The transaction rolled
            // back, so the existing offline copy is still usable.
            Logger(subsystem: "com.stuff.mrreview", category: "storage")
                .warning("Could not update a download's last access date.")
        }
    }

    func downloadLimit() throws -> DownloadLimit {
        // An existing store without a preference keeps its original budget.
        guard let row = try modelContext.fetch(FetchDescriptor<DownloadBudget>()).first,
              let limit = DownloadLimit(rawValue: row.mebibytes) else { return .standard }
        return limit
    }

    func updateDownloads(_ change: DownloadChange, scope: String) throws {
        try transaction(scope: scope) {
            let inventory = try DownloadInventory(modelContext)
            switch change {
                case let .limit(limit):
                    if let row = try modelContext.fetch(FetchDescriptor<DownloadBudget>()).first {
                        row.mebibytes = limit.rawValue
                    } else {
                        modelContext.insert(DownloadBudget(limit))
                    }
                    inventory.trim(to: limit.bytes, in: modelContext)
                case .clear:
                    inventory.clear(in: modelContext)
            }
        }
    }

    func storageReport() throws -> ClientStorageReport {
        let inventory = try DownloadInventory(modelContext)
        func usage(_ rows: [some DownloadedRow]) -> ClientStorageUsage {
            ClientStorageUsage(bytes: rows.reduce(0) { $0 + $1.byteCount }, count: rows.count)
        }
        var retainedBytes = inventory.registrations.reduce(0) { $0 + $1.byteCount }
        var retainedCount = inventory.registrations.count
        func retain<Row: PersistentModel>(_: Row.Type, size: (Row) -> Int) throws {
            for row in try modelContext.fetch(FetchDescriptor<Row>()) {
                retainedBytes += size(row)
                retainedCount += 1
            }
        }
        try retain(LibraryCheckpoint.self) { $0.summaries.count }
        try retain(PrivateQueue.self) { $0.bytes.count }
        try retain(PendingCodeText.self) { $0.bytes.count }
        try retain(DeviceInbox.self) { $0.bytes.count }
        try retain(DeviceProgress.self) { $0.bytes.count }
        try retain(RecoveredProse.self) { $0.text.utf8.count }

        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        return try ClientStorageReport(
            appBuild: build.flatMap(Int.init) ?? 0,
            storeBytes: storeAllocation(),
            cacheLimitBytes: downloadLimit().bytes,
            discussions: usage(inventory.discussions),
            history: usage(inventory.history),
            plans: usage(inventory.plans),
            pulls: usage(inventory.pulls),
            figures: usage(inventory.figures),
            retained: ClientStorageUsage(bytes: retainedBytes, count: retainedCount),
        )
    }

    private func storeAllocation() -> Int? {
        guard let configuration = modelContainer.configurations.first,
              !configuration.isStoredInMemoryOnly else { return nil }
        do {
            return try Self.allocatedBytes(in: configuration.url.deletingLastPathComponent())
        } catch {
            Logger(subsystem: "com.stuff.mrreview", category: "storage")
                .warning("Could not measure all reader files. Reporting payload sizes only.")
            return nil
        }
    }

    /// Count hidden SwiftData attachments and SQLite sidecars too. Never leave
    /// the reader directory via a symbolic link or show a partial total.
    static func allocatedBytes(in directory: URL) throws -> Int {
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey,
            .isSymbolicLinkKey,
            .isRegularFileKey,
            .totalFileAllocatedSizeKey,
        ]
        let children = try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: Array(keys),
        )
        var total = 0
        for child in children {
            let values = try child.resourceValues(forKeys: keys)
            if values.isSymbolicLink == true {
                continue
            }
            if values.isDirectory == true {
                total += try allocatedBytes(in: child)
            } else if values.isRegularFile == true {
                guard let bytes = values.totalFileAllocatedSize else {
                    throw CocoaError(.fileReadUnknown)
                }
                total += bytes
            }
        }
        return total
    }
}
