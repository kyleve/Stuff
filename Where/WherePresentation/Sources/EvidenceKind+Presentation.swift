import Foundation
import SFSafeSymbols
import WhereCore

extension EvidenceKind {
    /// SF Symbol that visually stands in for this kind in list rows and the
    /// kind picker.
    public var symbol: SFSymbol {
        switch self {
            case .planeTicket: .airplane
            case .boardingPass: .ticket
            case .hotelReceipt: .bedDouble
            case .carRental: .car
            case .rideshare: .carSide
            case .photo: .photo
            case .document: .doc
            case .email: .envelope
            case .other: .paperclip
        }
    }

    /// Localized, user-facing name (the `.other` label when one was supplied).
    public var displayName: String {
        switch self {
            case .planeTicket: String(localized: .evidenceKindPlaneTicket)
            case .boardingPass: String(localized: .evidenceKindBoardingPass)
            case .hotelReceipt: String(localized: .evidenceKindHotelReceipt)
            case .carRental: String(localized: .evidenceKindCarRental)
            case .rideshare: String(localized: .evidenceKindRideshare)
            case .photo: String(localized: .evidenceKindPhoto)
            case .document: String(localized: .evidenceKindDocument)
            case .email: String(localized: .evidenceKindEmail)
            case let .other(label):
                if let label, !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    label
                } else {
                    String(localized: .evidenceKindOther)
                }
        }
    }
}
