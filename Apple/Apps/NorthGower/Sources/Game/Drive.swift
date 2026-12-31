import Foundation
import simd

enum ConditionChoice: Hashable {
    case time(TimeOfDay)
    case weather(Weather)
    case season(Season)
}

struct Suspension {
    private(set) var pitch: Float = 0
    private(set) var roll: Float = 0
    private(set) var opening: Float

    init(headlights: Bool) {
        opening = headlights ? 1 : 0
    }

    mutating func update(car: Car, headlights: Bool, seconds: Float) {
        let rate, pitchResponse, rollResponse: Float
        switch car.vehicle.family {
            case .opel:
                rate = 7
                pitchResponse = 0.0024
                rollResponse = 0.0032
                opening = (opening + (headlights ? 2.5 : -2.5) * seconds).clamped(0, 1)
            case .r68, .powell:
                rate = 4
                pitchResponse = 0.0013
                rollResponse = 0.0041
                preview(headlights: headlights)
            case .gvb15g, .muni:
                rate = 4
                pitchResponse = 0
                rollResponse = 0
                preview(headlights: headlights)
        }
        let damping = 1 - exp(-rate * seconds)
        pitch += (car.acceleration * pitchResponse - pitch) * damping
        roll += (car.yawRate * car.speed * rollResponse - roll) * damping
    }

    mutating func preview(headlights: Bool) {
        opening = headlights ? 1 : 0
    }
}

/// Only driving advances the simulation. The local sun can still move
/// when previewing conditions or restoring a suspended game.
struct Drive {
    let map: DrivingMap
    private(set) var car: Car
    private var followsTracks = true
    private(set) var tracks = TyreTracks()
    private(set) var suspension: Suspension
    private(set) var conditions = Conditions()
    private(set) var daylight: Daylight
    private(set) var seconds: Float = 0
    var camera: DrivingCamera

    init(map: DrivingMap, date: Date) {
        self.map = map
        let home = map.survey.home
        car = Car(.opel, parked: home, map: map)
        camera = DrivingCamera(car: car, map: map)
        let sun = conditions.sun(date: date, origin: map.survey.origin, seconds: 0)
        daylight = Daylight(sun: sun, weather: conditions.weather)
        suspension = Suspension(headlights: daylight.headlights)
    }

    var signal: SignalPhase {
        map.survey.signal(at: seconds)
    }

    mutating func reset(to pose: Pose) {
        park(car.vehicle, near: pose, trip: 0)
    }

    mutating func selectVehicle(_ vehicle: Vehicle) {
        guard car.vehicle != vehicle else { return }
        park(vehicle, near: car.pose, trip: car.trip)
    }

    mutating func toggleTracks() {
        guard car.vehicle.canFollowTracks else { return }
        followsTracks.toggle()
        park(car.vehicle, near: car.pose, trip: car.trip)
    }

    mutating func selectTrack(_ command: RailJourney.Command) {
        car.selectTrack(command)
    }

    private mutating func park(_ vehicle: Vehicle, near origin: Pose, trip: Float) {
        if vehicle.canFollowTracks, followsTracks {
            let route = RailJourney(
                near: origin,
                length: map.survey.vehicles[vehicle].length,
                lines: map.survey.rails,
            )
            car = Car(vehicle, on: route, map: map, trip: trip)
        } else {
            let pose = map.parkingPose(near: origin, for: vehicle)
            car = Car(vehicle, parked: pose, map: map, trip: trip)
        }
        tracks = TyreTracks()
        camera.reset(car: car, map: map)
        suspension = Suspension(headlights: daylight.headlights)
    }

    mutating func select(_ choice: ConditionChoice, date: Date) {
        switch choice {
            case let .time(time): conditions.select(time: time, seconds: seconds)
            case let .weather(weather): conditions.select(weather: weather)
            case let .season(season): conditions.select(season: season)
        }
        preview(at: date)
        if conditions.season != .winter {
            tracks = TyreTracks()
        }
    }

    mutating func preview(at date: Date) {
        refreshSky(date: date, requested: nil)
        suspension.preview(headlights: daylight.headlights)
    }

    mutating func toggleDoors() {
        car.toggleDoors()
    }

    mutating func toggleLights(date: Date) {
        refreshSky(date: date, requested: !daylight.headlights)
    }

    private mutating func refreshSky(date: Date, requested: Bool?) {
        let sun = conditions.sun(date: date, origin: map.survey.origin, seconds: seconds)
        daylight.update(sun: sun, weather: conditions.weather, requested: requested)
    }

    mutating func advance(_ elapsed: Float, input: DriverInput, date: Date) {
        let dt = elapsed.clamped(0, 0.15)
        // Signals keep real active time even if one frame stalls. Only
        // the physical step is capped. The host excludes paused intervals.
        seconds += max(0, elapsed)
        refreshSky(date: date, requested: nil)
        car.advance(input: input, seconds: dt, map: map, grip: conditions.grip)
        if conditions.season == .winter, car.journey == nil {
            tracks.follow(car, map: map)
        }
        suspension.update(car: car, headlights: daylight.headlights, seconds: dt)
        camera.follow(car, dt: dt, map: map)
    }

    mutating func viewpoint(aspect: Float, backwards: Bool, dt: Float) -> Viewpoint {
        camera.view(
            car: car,
            suspension: suspension,
            map: map,
            aspect: aspect,
            backwards: backwards,
            dt: dt,
        )
    }
}
