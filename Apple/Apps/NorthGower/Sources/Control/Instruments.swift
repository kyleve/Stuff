import Foundation

/// Publish instrument readings separately from the full-resolution
/// simulation. Parked cars can keep rendering without rebuilding the HUD.
struct Instruments: Equatable {
    let vehicle: Vehicle
    enum OnboardAction: Equatable {
        case doors(PassengerDoors.Action)
        case bell

        var command: DriverCommand {
            switch self {
                case .doors: .doors
                case .bell: .bell
            }
        }
    }

    let onboardAction: OnboardAction?
    let track: TrackSign?
    let route: [SIMD2<Float>]
    let pose: Pose
    let street: String
    let altitude: Float
    let speed: Int
    let gear: Int
    let rpm: Float
    let kilometres: Float
    let lights: Bool
    let conditions: Conditions
    let camera: CameraMode

    init(_ drive: Drive) {
        let car = drive.car
        let transmission = car.transmission
        vehicle = car.vehicle
        onboardAction = switch vehicle.onboardControl {
            case .doors: car.doorAction.map(OnboardAction.doors)
            case .bell: .bell
            case nil: nil
        }
        track = car.journey.map(TrackSign.init)
        route = car.journey?.routePreview() ?? []
        pose = car.pose
        street = drive.map.location(at: pose.position)
        altitude = car.plane.height
        speed = Int((abs(car.speed) * 3.6).rounded())
        gear = transmission.gear
        rpm = transmission.rpm
        kilometres = car.trip / 1000
        lights = drive.daylight.headlights
        conditions = drive.conditions
        camera = drive.camera.mode
    }
}
