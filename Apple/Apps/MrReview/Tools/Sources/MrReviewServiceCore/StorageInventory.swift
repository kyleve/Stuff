import Foundation
import MrReviewAPI

struct ReceivedStorageReport: Codable, Equatable, Sendable {
    let receivedAt: Date
    let report: ClientStorageReport
}

extension Library {
    func receiveStorageReport(_ report: ClientStorageReport, token: String) throws {
        let grant = try authorize(token)
        guard report.isValid, let index = state.grants.firstIndex(where: { $0.id == grant.id })
        else { throw Access.invalid }
        var next = state
        // The report follows the grant's lifetime. No second identifier, cleanup
        // pass or client-supplied name is needed to revoke the pairing.
        next.grants[index].storageReport = ReceivedStorageReport(
            receivedAt: .now,
            report: report,
        )
        try store.save(next)
    }

    /// Multiple manager windows and repeated refreshes share the expensive disk
    /// walk. Each request still gets a fresh cleanup decision and live grants.
    private func measureStorage() async throws -> StorageFootprint {
        if let storageMeasurement {
            return try await storageMeasurement.value
        }
        let scan = Task { [installation] in try await StorageFootprint.measure(installation) }
        storageMeasurement = scan
        defer { storageMeasurement = nil }
        return try await scan.value
    }

    func storageInventory() async throws -> Data {
        let footprint = try await measureStorage()
        let preview = try await storagePreview()
        guard listening else { throw Access.unavailable }
        let reports = state.grants.compactMap { grant -> ServerStorageInventory.Receipt? in
            guard let receipt = grant.storageReport else { return nil }
            return ServerStorageInventory.Receipt(
                id: grant.id,
                receivedAt: receipt.receivedAt,
                report: receipt.report,
            )
        }.sorted { $0.receivedAt > $1.receivedAt }
        let result = ServerStorageInventory(
            gitBytes: footprint.git,
            reviewBytes: footprint.reviews,
            otherBytes: footprint.other,
            checkoutBytes: footprint.checkout,
            upgradesBytes: footprint.upgrades,
            updatesBytes: footprint.updates?.total,
            recoveryBytes: footprint.recovery,
            backupBytes: footprint.updates?.backups,
            backupCount: footprint.updates?.count,
            comparisonCount: preview.comparisonCount,
            eligibleCount: preview.eligibleCount,
            eligibleBytes: Int(preview.eligibleBytes),
            unavailableCount: preview.unavailableCount,
            previewID: preview.previewID,
            reports: reports,
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(result)
    }
}

/// One allocation pass per root. An unavailable optional location does not
/// obscure the active registration. Never traverse a checkout symlink into
/// another tree or infer bytes that deleting an APFS clone would release.
struct StorageFootprint: Sendable {
    struct Updates: Sendable {
        var total = 0
        var backups = 0
        var count = 0
    }

    var git = 0
    var reviews = 0
    var other = 0
    var checkout: Int?
    var upgrades: Int?
    var updates: Updates?
    var recovery: Int?

    static func measure(_ installation: Installation) async throws -> Self {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(with: Result { try scan(installation) })
            }
        }
    }

    static func scan(_ installation: Installation) throws -> Self {
        var result = Self()
        try walk(installation.home) { path, bytes in
            guard let bytes else { return }
            if path.count > 4, path[0] == "registration", path[1] == "pulls" {
                switch path[3] {
                    case "objects.git": result.git += bytes
                    case "reviews": result.reviews += bytes
                    default: result.other += bytes
                }
            } else {
                result.other += bytes
            }
        }
        result.checkout = size(installation.checkout)

        // A trial or custom home must not reach out into the user's actual
        // distribution folders. The installed home lives under Application Support.
        let parent = installation.home.deletingLastPathComponent().deletingLastPathComponent()
        guard parent.path == URL.applicationSupportDirectory.resolvingSymlinksInPath().path
        else { return result }
        result.upgrades = size(parent.appending(path: "MrReviewUpgrades"))
        result.recovery = size(parent.appending(path: "MrReviewRecovery"))
        result.updates = publishing(parent.appending(path: "MrReviewUpdates"))
        return result
    }

    static func publishing(_ root: URL) -> Updates? {
        var result = Updates()
        do {
            try walk(root) { path, bytes in
                // Coordinated upgrades keep their rollback copy in releases/<key>.
                let prefix = path.first == "releases" ? 2 : 0
                let backup = path.count > prefix && path[prefix].hasPrefix("server-backup-")
                if let bytes {
                    result.total += bytes
                    if backup, path.count > prefix + 1 {
                        result.backups += bytes
                    }
                } else if backup, path.count == prefix + 1 {
                    result.count += 1
                }
            }
            return result
        } catch {
            return nil
        }
    }

    private static func size(_ root: URL) -> Int? {
        var total = 0
        do {
            try walk(root) { _, bytes in total += bytes ?? 0 }
            return total
        } catch {
            return nil
        }
    }

    /// Directories have no payload in this estimate. Disappearing transient
    /// files contribute nothing, whereas a permissions failure invalidates the scan.
    private static func walk(_ root: URL, visit: ([Substring], Int?) -> Void) throws {
        let flags: Set<URLResourceKey> = [
            .isDirectoryKey,
            .isRegularFileKey,
            .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey,
        ]
        let info: URLResourceValues
        do {
            info = try root.resourceValues(forKeys: flags)
        } catch CocoaError.fileReadNoSuchFile {
            return
        }
        guard info.isDirectory == true, info.isSymbolicLink != true else { throw Access.invalid }
        var failed = false
        guard let items = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: Array(flags),
            errorHandler: { _, error in
                if (error as? CocoaError)?.code == .fileReadNoSuchFile {
                    return true
                }
                failed = true
                return false
            },
        ) else { throw Access.unavailable }
        for case let url as URL in items {
            do {
                let values = try url.resourceValues(forKeys: flags)
                if values.isSymbolicLink == true {
                    continue
                }
                // Foundation can canonicalize /var to /private/var as it walks.
                // The enumerator's depth is relative to the requested root.
                let path = Array(url.path.split(separator: "/").suffix(items.level))
                if values.isDirectory == true {
                    visit(path, nil)
                } else if values.isRegularFile == true {
                    guard let bytes = values.totalFileAllocatedSize ?? values.fileAllocatedSize
                    else { throw Access.unavailable }
                    visit(path, bytes)
                }
            } catch CocoaError.fileReadNoSuchFile {
                continue
            }
        }
        if failed {
            throw Access.unavailable
        }
    }
}
