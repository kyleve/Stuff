import Foundation
import MrReviewAPI

/// The signed helper measures private service data. A device report is a
/// separate, dated observation and never contributes to this Mac's total.
extension ServerStorageInventory {
    var serviceBytes: Int {
        gitBytes + reviewBytes + otherBytes
    }

    struct Cleanup: Equatable, Sendable {
        let previewID: String
        let count: Int
        let bytes: Int
    }

    var cleanup: Cleanup? {
        guard let previewID, !previewID.isEmpty, eligibleCount > 0 else { return nil }
        return Cleanup(previewID: previewID, count: eligibleCount, bytes: eligibleBytes)
    }
}
