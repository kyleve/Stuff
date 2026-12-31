import Foundation

/// A settled scene can stay on the display until something visible changes.
/// Let the wind settle with the car. The renderer keeps water and reflections
/// moving separately. Falling precipitation and fog always need Metal.
struct StillFrame: Equatable {
    private enum Sky: Equatable {
        case local(minute: Int)
        case preset(SIMD3<Float>)
    }

    private enum Rails: Equatable {
        case hidden
        case visible(curve: Int?)
    }

    private let rails: Rails
    private let camera: Viewpoint
    private let size: CGSize
    private let sky: Sky
    private let conditions: Conditions
    private let signal: SignalPhase
    private let vehicle: Vehicle
    private let doors: PassengerDoors
    private let pose: Pose
    private let steer, travel: Float
    private let headlights, brakes: Bool

    @MainActor
    init?(session: DriveSession, camera: Viewpoint, size: CGSize, date: Date) {
        let drive = session.drive
        let car = drive.car
        switch session.screen {
            case .starting, .map, .garage, .credits: return nil
            case .conditions: break
            case .driving:
                let body = drive.suspension
                guard car.speed == 0, !car.doors.moving, abs(body.pitch) < 0.0001,
                      abs(body.roll) < 0.0001,
                      body.opening == (drive.daylight.headlights ? 1 : 0) else { return nil }
                switch drive.conditions.weather {
                    case .rain, .snow, .fog: return nil
                    case .clear, .wet: break
                }
        }
        rails = car.journey.map { .visible(curve: $0.litCurve) } ?? .hidden
        self.camera = camera
        self.size = size
        conditions = drive.conditions
        if conditions.time == .local {
            sky = .local(minute: Int(date.timeIntervalSince1970 / 60))
        } else {
            sky = .preset(drive.daylight.sun.direction)
        }
        signal = drive.signal
        vehicle = car.vehicle
        doors = car.doors
        pose = car.pose
        steer = car.steer
        travel = car.travel
        headlights = drive.daylight.headlights
        brakes = car.brakes
    }
}
