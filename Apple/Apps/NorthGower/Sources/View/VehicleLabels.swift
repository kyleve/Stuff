import Foundation
import SFSafeSymbols

extension Vehicle {
    var name: LocalizedStringResource {
        switch self {
            case .opel: .gameModel
            case .r68: .garageModel
        }
    }

    var accessibleName: LocalizedStringResource {
        switch self {
            case .opel: .gameVehicle
            case .r68: .garageSubway
        }
    }

    var symbol: SFSymbol {
        switch self {
            case .opel: .carFill
            case .r68: .tramFill
        }
    }

    var number: LocalizedStringResource {
        switch self {
            case .opel: .gameYear
            case .r68: .garageNumber
        }
    }

    var detail: LocalizedStringResource {
        switch self {
            case .opel: .garageSports
            case .r68: .garageTrain
        }
    }
}
