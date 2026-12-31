import Foundation
import SFSafeSymbols

extension Vehicle {
    var name: LocalizedStringResource {
        switch self {
            case .opel: .gameModel
            case .r68: .garageModel
            case .gvb15g: .garageGvb
        }
    }

    var accessibleName: LocalizedStringResource {
        switch self {
            case .opel: .gameVehicle
            case .r68: .garageSubway
            case .gvb15g: .garageTram
        }
    }

    var symbol: SFSymbol {
        switch self {
            case .opel: .carFill
            case .r68, .gvb15g: .tramFill
        }
    }

    var number: LocalizedStringResource {
        switch self {
            case .opel: .gameYear
            case .r68: .garageNumber
            case .gvb15g: .garageFleet
        }
    }

    var detail: LocalizedStringResource {
        switch self {
            case .opel: .garageSports
            case .r68: .garageTrain
            case .gvb15g: .garageAmsterdam
        }
    }
}
