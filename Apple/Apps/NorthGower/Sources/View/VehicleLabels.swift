import Foundation
import SFSafeSymbols

struct VehicleLabels {
    enum Route {
        case one
        case five
        case church
        case judah
        case third
    }

    let name, number, detail, accessibleName: LocalizedStringResource
    let route: Route?

    var symbol: SFSymbol {
        route == nil ? .carFill : .tramFill
    }
}

extension Vehicle {
    var labels: VehicleLabels {
        switch self {
            case .opel:
                VehicleLabels(
                    name: .gameModel,
                    number: .gameYear,
                    detail: .garageSports,
                    accessibleName: .gameVehicle,
                    route: nil,
                )
            case .r68:
                VehicleLabels(
                    name: .garageModel,
                    number: .garageNumber,
                    detail: .garageTrain,
                    accessibleName: .garageSubway,
                    route: .one,
                )
            case .gvb15g:
                VehicleLabels(
                    name: .garageGvb,
                    number: .garageFleet,
                    detail: .garageAmsterdam,
                    accessibleName: .garageTram,
                    route: .five,
                )
            case .boeing:
                VehicleLabels(
                    name: .garageBoeing,
                    number: .garageBoeingNumber,
                    detail: .garageChurch,
                    accessibleName: .garageBoeingDescription,
                    route: .church,
                )
            case .breda:
                VehicleLabels(
                    name: .garageBreda,
                    number: .garageBredaNumber,
                    detail: .garageJudah,
                    accessibleName: .garageBredaDescription,
                    route: .judah,
                )
            case .siemens:
                VehicleLabels(
                    name: .garageSiemens,
                    number: .garageSiemensNumber,
                    detail: .garageThird,
                    accessibleName: .garageSiemensDescription,
                    route: .third,
                )
        }
    }
}
