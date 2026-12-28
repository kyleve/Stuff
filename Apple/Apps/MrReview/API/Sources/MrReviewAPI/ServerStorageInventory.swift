import Foundation

/// Local socket reply for Mr Review Server. This inventory is never available
/// on the paired API. A missing size means the scan could not measure it.
public struct ServerStorageInventory: Codable, Equatable, Sendable {
    public struct Receipt: Codable, Equatable, Sendable, Identifiable {
        public let id: String
        public let receivedAt: Date
        public let report: ClientStorageReport

        public init(id: String, receivedAt: Date, report: ClientStorageReport) {
            self.id = id
            self.receivedAt = receivedAt
            self.report = report
        }
    }

    public let gitBytes: Int
    public let reviewBytes: Int
    public let otherBytes: Int
    public let checkoutBytes: Int?
    public let upgradesBytes: Int?
    public let updatesBytes: Int?
    public let recoveryBytes: Int?
    /// Included in updatesBytes. Backup size alone cannot establish eligibility.
    public let backupBytes: Int?
    public let backupCount: Int?
    public let comparisonCount: Int
    public let eligibleCount: Int
    public let eligibleBytes: Int
    public let unavailableCount: Int
    public let previewID: String?
    public let reports: [Receipt]

    public init(
        gitBytes: Int,
        reviewBytes: Int,
        otherBytes: Int,
        checkoutBytes: Int?,
        upgradesBytes: Int?,
        updatesBytes: Int?,
        recoveryBytes: Int?,
        backupBytes: Int?,
        backupCount: Int?,
        comparisonCount: Int,
        eligibleCount: Int,
        eligibleBytes: Int,
        unavailableCount: Int,
        previewID: String?,
        reports: [Receipt],
    ) {
        self.gitBytes = gitBytes
        self.reviewBytes = reviewBytes
        self.otherBytes = otherBytes
        self.checkoutBytes = checkoutBytes
        self.upgradesBytes = upgradesBytes
        self.updatesBytes = updatesBytes
        self.recoveryBytes = recoveryBytes
        self.backupBytes = backupBytes
        self.backupCount = backupCount
        self.comparisonCount = comparisonCount
        self.eligibleCount = eligibleCount
        self.eligibleBytes = eligibleBytes
        self.unavailableCount = unavailableCount
        self.previewID = previewID
        self.reports = reports
    }
}
