import Foundation
import SwiftData

/// The minimum describes the format of a row, independently of the device and backup versions.
public enum StoreRecordCompatibilityError: Error, Equatable, Sendable {
    case requiresUpdate(DataModelVersion)
    case invalidMinimum
    case uncheckedRecord
}

/// Evidence for this opening only. A transaction number is neither a durable
/// store identifier nor an account grant.
struct StoreCompatibilitySnapshot: Equatable, Sendable {
    let openingID: WhereStoreOpeningID
    let generationID: WhereDataGenerationID
    let historyHead: Int64
}

protocol StoreRecord: PersistentModel {
    static var unsupportedRows: Predicate<Self> { get }
    var minimumDataVersion: Int? { get set }
    var contentMinimum: DataModelVersion { get }
}

/// Some records with a generation column, such as device removals, apply across generations.
/// Only records whose queries actually filter by generation conform here.
protocol GenerationScopedRecord: StoreRecord {
    var generationID: UUID? { get }
}

private let legacyRecordVersion = DataModelVersion(rawValue: 6)

extension StoreRecord {
    /// SwiftData needs a concrete model key path for its SQL translation. Query only
    /// suspicious rows so a one-day lookup does not materialize a year of samples.
    static func unsupportedVersions(at column: KeyPath<Self, Int?> & Sendable) -> Predicate<Self> {
        let current = DataModelVersion.current.rawValue
        return Predicate<Self> { row in
            let minimum = PredicateExpressions.build_NilCoalesce(
                lhs: PredicateExpressions.build_KeyPath(root: row, keyPath: column),
                rhs: PredicateExpressions.build_Arg(legacyRecordVersion.rawValue),
            )
            return PredicateExpressions.build_Disjunction(
                lhs: PredicateExpressions.build_Comparison(
                    lhs: minimum,
                    rhs: PredicateExpressions.build_Arg(current),
                    op: .greaterThan,
                ),
                rhs: PredicateExpressions.build_Comparison(
                    lhs: minimum,
                    rhs: PredicateExpressions.build_Arg(0),
                    op: .lessThanOrEqual,
                ),
            )
        }
    }

    /// Today's shapes are all expressible in v6. Override this on the model when a new value
    /// requires a later reader. An unrelated build upgrade must not raise existing requirements.
    var contentMinimum: DataModelVersion {
        legacyRecordVersion
    }

    func checkedMinimum() throws -> DataModelVersion {
        // Missing metadata has one fixed meaning even after the running version advances.
        let raw = minimumDataVersion ?? legacyRecordVersion.rawValue
        guard raw > 0 else { throw StoreRecordCompatibilityError.invalidMinimum }
        let minimum = DataModelVersion(rawValue: raw)
        guard minimum <= .current else {
            throw StoreRecordCompatibilityError.requiresUpdate(minimum)
        }
        return minimum
    }
}
