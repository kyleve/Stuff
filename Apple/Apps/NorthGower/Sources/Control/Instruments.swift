import Foundation

/// Publish instrument readings separately from the full-resolution
/// simulation. Parked cars can keep rendering without rebuilding the HUD.
struct Instruments: Equatable {
    let vehicle: Vehicle
    let doorAction: PassengerDoors.Action?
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
        doorAction = car.doorAction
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
