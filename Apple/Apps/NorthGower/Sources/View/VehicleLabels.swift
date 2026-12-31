import Foundation
import SFSafeSymbols

struct VehicleLabels {
    enum Route {
        case one
        case five
        case church
        case judah
        case third
        case powell
    }

    let name, number, detail, accessibleName: LocalizedStringResource
    let route: Route?

    var symbol: SFSymbol {
        route == nil ? .carFill : .tramFill
    }
}

struct OnboardLabels {
    let command, hint: LocalizedStringResource
    let key: String
}

extension Vehicle.OnboardControl {
    var labels: OnboardLabels {
        switch self {
            case .doors: OnboardLabels(command: .controlDoors, hint: .controlDoorHint, key: "O")
            case .bell: OnboardLabels(command: .controlBell, hint: .controlBellHint, key: "E")
        }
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
            case .powell:
                VehicleLabels(
                    name: .garageCable,
                    number: .garageCableNumber,
                    detail: .garagePowell,
                    accessibleName: .garageCableDescription,
                    route: .powell,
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
