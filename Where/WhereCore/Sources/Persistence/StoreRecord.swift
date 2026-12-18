import Foundation
import SwiftData

/// The minimum describes the format of a row, independently of the device and backup versions.
public enum StoreRecordCompatibilityError: Error, Equatable, Sendable {
    case requiresUpdate(DataModelVersion)
    case invalidMinimum
    case uncheckedRecord
}

protocol StoreRecord: PersistentModel {
    var minimumDataVersion: Int? { get set }
    var contentMinimum: DataModelVersion { get }
}

/// Some records with a generation column, such as device removals, apply across generations.
/// Only records whose queries actually filter by generation conform here.
protocol GenerationScopedRecord: StoreRecord {
    var generationID: UUID? { get }
}

extension StoreRecord {
    /// Today's shapes are all expressible in v6. Override this on the model when a new value
    /// requires a later reader. An unrelated build upgrade must not raise existing requirements.
    var contentMinimum: DataModelVersion {
        .init(rawValue: 6)
    }

    func checkedMinimum() throws -> DataModelVersion {
        // Missing metadata has one fixed meaning even after the running version advances.
        let raw = minimumDataVersion ?? 6
        guard raw > 0 else { throw StoreRecordCompatibilityError.invalidMinimum }
        let minimum = DataModelVersion(rawValue: raw)
        guard minimum <= .current else {
            throw StoreRecordCompatibilityError.requiresUpdate(minimum)
        }
        return minimum
    }
}
