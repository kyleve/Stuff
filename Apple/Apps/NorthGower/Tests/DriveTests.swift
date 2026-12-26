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
        #expect(train.camera.mode == .driver)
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

    @Test func bothCabsFitOnAndrewStreetAndAfterTurningAroundAtHome() throws {
        let map = try sceneFiles().drivingMap()
        var train = Drive(map: map, date: Date(timeIntervalSince1970: 0))
        train.selectVehicle(.r68)
        let street = try #require(map.roadStart(near: [-447.56, 608.91], within: 24))
        let reverse = try #require(map.roadStart(near: [-409.22, 576.8147], within: 24))
        let lane = Pose(x: -452.16, z: 612.76, heading: 0.873825)
        let turn = Pose(x: -0.33081, z: 13.02241, heading: -1.128573)
        for pose in [street.pose, reverse.pose, lane, turn] {
            train.reset(to: pose)
            let spec = train.car.spec
            for aspect in [Float(390) / 844, Float(844) / 390] {
                for backwards in [false, true] {
                    let view = train.viewpoint(aspect: aspect, backwards: backwards, dt: 0)
                    let projection = view.projection(aspect: aspect) * train.car.chassis
                    for side in [-spec.width / 2, spec.width / 2] {
                        for end in [-spec.length / 2, spec.length / 2] {
                            for y in [0, spec.height] {
                                let p = projection * SIMD4(side, y, end, 1)
                                #expect(max(abs(p.x), abs(p.y)) < p.w)
                            }
                        }
                    }
                }
            }
        }
    }

    @Test func zoomKeepsTheNearestCabWindowsInPortrait() throws {
        let map = try sceneFiles().drivingMap()
        var train = Drive(map: map, date: Date(timeIntervalSince1970: 0))
        train.selectVehicle(.r68)
        let aspect = Float(390) / 844
        for start in map.survey.starts {
            train.reset(to: start.pose)
            train.camera.magnify(by: 2)
            for backwards in [false, true] {
                let view = train.viewpoint(aspect: aspect, backwards: backwards, dt: 0)
                let projection = view.projection(aspect: aspect) * train.car.chassis
                for x in [Float(-1.08), 1.08] {
                    let edge = projection * SIMD4(x, 2, backwards ? -8.8 : 8.8, 1)
                    #expect(abs(edge.x) < edge.w, "\(start.name)")
                }
            }
        }
    }

    @Test func theDriverCanInspectBothCabsFromPlatformHeight() throws {
        let map = try sceneFiles().drivingMap()
        var drive = Drive(map: map, date: Date(timeIntervalSince1970: 0))
        drive.selectVehicle(.r68)
        drive.camera.rotate(delta: [91, -83])
        drive.camera.release()
        drive.camera.magnify(by: 2)
        for backwards in [false, true] {
            let view = drive.viewpoint(aspect: 1.5, backwards: backwards, dt: 0)
            let height = view.eye.y - drive.car.plane.height
            #expect((1.5 ... 2).contains(height))
            let distance = simd_distance(SIMD2(view.eye.x, view.eye.z), drive.car.pose.position)
            #expect(distance < 14)
        }
    }

    @Test func theCameraRidesWithTheDeskInBothCabs() throws {
        let files = try sceneFiles()
        let date = Date(timeIntervalSince1970: 0)
        var train = try Drive(map: files.drivingMap(), date: date)
        train.selectVehicle(.r68)
        train.camera.cycle()
        for _ in 0 ..< 8 {
            train.advance(0.1, input: DriverInput(throttle: 1), date: date)
        }
        train.advance(0.15, input: DriverInput(handbrake: true), date: date)
        let joints = files.catalog.vehicles.r68.joints
        let body = try #require(train.transforms(joints: joints)[.body])
        #expect(abs(train.suspension.pitch) > 0.001)
        for backwards in [false, true] {
            let view = train.viewpoint(aspect: 1.6, backwards: backwards, dt: 0)
            let eye = body.inverse * SIMD4(view.eye, 1)
            #expect(abs(eye.y - train.car.spec.eye.y) < 0.001)
        }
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
