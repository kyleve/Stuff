import Foundation
@testable import NorthGower
import simd
import Testing

struct DriveTests {
    @Test func sportTuneOnThePrinceOfWalesGrade() throws {
        let map = try sceneFiles().drivingMap()
        let straight = try #require(map.survey.starts.first { $0.name == "Prince of Wales Drive" })
        let date = try Date("2026-06-21T17:05:00Z", strategy: .iso8601)
        var drive = Drive(map: map, date: date)
        drive.reset(to: straight.pose)
        for _ in 0 ..< 360 {
            drive.advance(1 / 60, input: DriverInput(throttle: 1), date: date)
        }
        // The browser reaches 96.6 km/h on this slope in six seconds.
        #expect(abs(drive.car.speed * 3.6 - 96.6) < 0.2)
        #expect(drive.car.transmission.gear == 3)
        let start = drive.car.trip
        var slick = drive
        slick.select(.weather(.rain), date: date)
        for _ in 0 ..< 300 {
            if drive.car
                .speed > 0
            {
                drive.advance(1 / 60, input: DriverInput(brake: 1), date: date)
            }
            if slick.car
                .speed > 0
            {
                slick.advance(1 / 60, input: DriverInput(brake: 1), date: date)
            }
        }
        #expect(drive.car.speed == 0)
        #expect(abs(drive.car.trip - start - 27.39) < 0.2)
        #expect(slick.car.trip > drive.car.trip + 6)
        drive.advance(0.1, input: DriverInput(brake: 1), date: date)
        #expect(drive.car.speed == 0)
        for _ in 0 ..< 6 {
            drive.advance(0.1, input: DriverInput(brake: 1), date: date)
        }
        #expect(drive.car.transmission.gear == -1)
        #expect(drive.car.trip > drive.car.travel)
    }

    @Test func aSubwayCarHasItsOwnHandlingAndACabAtEachEnd() throws {
        let map = try sceneFiles().drivingMap()
        let date = Date(timeIntervalSince1970: 0)
        var train = Drive(map: map, date: date)
        train.select(.time(.dusk), date: date)
        train.select(.weather(.wet), date: date)
        train.camera.cycle()
        let settings = train.conditions
        var coupe = train
        train.selectVehicle(.r68)
        #expect(train.conditions == settings)
        #expect(train.camera.mode == .hood)
        let front = train.viewpoint(aspect: 1.6, backwards: false, dt: 0)
        let rear = train.viewpoint(aspect: 1.6, backwards: true, dt: 0)
        let length = train.car.spec.length
        #expect(abs(length - 18.288) < 0.001)
        #expect(simd_distance(front.eye, rear.eye) > 0.9 * length)
        #expect(simd_dot(front.target - front.eye, rear.target - rear.eye) < -0.9)

        let pullAway = DriverInput(turn: 0.25, throttle: 1)
        for _ in 0 ..< 60 {
            train.advance(1 / 60, input: pullAway, date: date)
            coupe.advance(1 / 60, input: pullAway, date: date)
        }
        #expect(train.car.speed > 0)
        #expect(train.car.speed < coupe.car.speed)
        #expect(train.car.yawRate > 0)
        #expect(train.car.yawRate < coupe.car.yawRate)
        let trip = train.car.trip
        train.selectVehicle(.opel)
        #expect(train.car.trip == trip)
        #expect(train.car.travel == 0)
        #expect(train.car.speed == 0)
        #expect(train.car.steer == 0)
        #expect(train.conditions == settings)
    }

    @Test func localSkyAndManualHeadlampOverride() throws {
        let map = try sceneFiles().drivingMap()
        let noon = try Date("2026-06-21T17:05:00Z", strategy: .iso8601)
        let night = noon.addingTimeInterval(43200)
        var drive = Drive(map: map, date: noon)
        #expect(abs(drive.daylight.sun.altitude - 68.3) < 0.5)
        #expect(!drive.daylight.headlights)
        drive.toggleLights(date: noon)
        for _ in 0 ..< 6 {
            drive.advance(1 / 30, input: DriverInput(), date: noon)
        }
        #expect(abs(drive.suspension.opening - 0.5) < 0.01)
        drive.toggleLights(date: night)
        drive.advance(0.1, input: DriverInput(), date: night)
        #expect(!drive.daylight.headlights)
        drive.advance(0.1, input: DriverInput(), date: noon)
        drive.advance(0.1, input: DriverInput(), date: night)
        #expect(drive.daylight.headlights)
    }

    @Test func sunsetAndSignalsKeepActiveTimeWhileMotionIsBounded() throws {
        let map = try sceneFiles().drivingMap()
        let date = Date(timeIntervalSince1970: 0)
        var drive = Drive(map: map, date: date)
        drive.select(.time(.sunset), date: date)
        drive.advance(15.9, input: DriverInput(), date: date)
        #expect(drive.signal.fourth == .green)
        drive.advance(3.2, input: DriverInput(throttle: 1), date: date)
        #expect(drive.signal.fourth == .red)
        #expect(drive.car.trip > 0 && drive.car.trip < 0.1)
        drive.advance(161, input: DriverInput(), date: date)
        #expect(drive.daylight.night == 1)
        drive.select(.time(.sunset), date: date)
        #expect(drive.daylight.sun.altitude == 12)
    }

    @Test func ploughedRoadRemainsWhenTheShowerStops() {
        var conditions = Conditions()
        conditions.select(weather: .snow)
        #expect(conditions.season == .winter)
        let storm = conditions.grip
        conditions.select(weather: .clear)
        #expect(conditions.season == .winter)
        #expect(conditions.grip > storm && conditions.grip < 1)
        conditions.select(weather: .snow)
        conditions.select(season: .spring)
        #expect(conditions.weather == .clear)
        #expect(conditions.grip == 1)
    }
}
