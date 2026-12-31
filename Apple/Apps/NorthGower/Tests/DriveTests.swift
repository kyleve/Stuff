import Foundation
@testable import NorthGower
import simd
import Testing

struct DriveTests {
    @Test(arguments: [Vehicle.r68, .gvb15g, .boeing, .breda, .siemens])
    func stoppedRailCarsHoldBothDirectionsUntilTheDoorsLatch(_ vehicle: Vehicle) throws {
        let date = Date(timeIntervalSince1970: 1_782_060_060)
        var drive = try Drive(map: sceneFiles().drivingMap(), date: date)
        drive.toggleDoors()
        #expect(drive.car.doors == .closed)
        #expect(drive.car.doorAction == nil)
        drive.selectVehicle(vehicle)
        let stop = drive.car.pose
        drive.toggleDoors()
        #expect(drive.car.doorAction == .close)
        for _ in 0 ..< 16 {
            drive.advance(0.1, input: DriverInput(turn: 1, throttle: 1), date: date)
        }
        #expect(drive.car.doors == .open)
        drive.toggleDoors()
        for _ in 0 ..< 14 {
            drive.advance(0.1, input: DriverInput(brake: 1), date: date)
        }
        #expect(drive.car.doors.moving)
        #expect(drive.car.pose == stop)
        #expect(drive.car.trip == 0)
        drive.advance(0.1, input: DriverInput(throttle: 1), date: date)
        #expect(drive.car.speed > 0)
        #expect(drive.car.doorAction == .locked)
        drive.toggleDoors()
        #expect(drive.car.doors == .closed)
        for _ in 0 ..< 6 {
            drive.advance(0.1, input: DriverInput(brake: 1), date: date)
        }
        #expect(drive.car.speed < 0)
        drive.toggleDoors()
        #expect(drive.car.doors == .closed)
    }

    @Test func reversingADoorKeepsTheLeafOnItsPath() {
        var doors = PassengerDoors.closed
        doors.perform(.open)
        doors.advance(seconds: 0.15)
        #expect(doors.motion.clearance > 0)
        #expect(doors.motion.slide == 0)
        doors.advance(seconds: 0.64)
        let travel = doors.motion.slide
        #expect(doors.motion.clearance == 1)
        #expect(travel > 0 && travel < 1)
        doors.perform(.close)
        #expect(doors.motion.slide == travel)
        doors.advance(seconds: 0.18)
        #expect(doors.motion.slide < travel)
        doors.perform(.open)
        doors.advance(seconds: PassengerDoors.duration)
        #expect(doors == .open)
    }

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
        train.toggleTracks()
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

    @Test func curbsideStopKeepsTheCabsInViewBesideWalls() throws {
        let map = try sceneFiles().drivingMap()
        let date = Date(timeIntervalSince1970: 0)
        var train = Drive(map: map, date: date)
        train.selectVehicle(.gvb15g)
        let church = try #require(map.roadStart(near: [-383.249, 908.714], within: 24))
        let turn = Pose(x: -0.33081, z: 13.02241, heading: -1.128573)
        for pose in [church.pose, turn] {
            for aspect in [Float(390) / 844, Float(844) / 390] {
                train.reset(to: pose)
                let spec = train.car.spec
                var view = train.viewpoint(aspect: aspect, backwards: false, dt: 0)
                train.toggleDoors()
                var largestStep: Float = 0
                for _ in 0 ..< 120 {
                    let previous = view.eye
                    train.advance(1 / 60, input: DriverInput(), date: date)
                    view = train.viewpoint(aspect: aspect, backwards: false, dt: 1 / 60)
                    largestStep = max(largestStep, simd_distance(previous, view.eye))
                }
                #expect(largestStep < 3)
                let camera = train.car.chassis.inverse * SIMD4(view.eye, 1)
                #expect(camera.x > 1)
                let projection = view.projection(aspect: aspect) * train.car.chassis
                for end in [-spec.length / 2, spec.length / 2] {
                    for y in [0, spec.height] {
                        let p = projection * SIMD4(spec.width / 2, y, end, 1)
                        #expect(max(abs(p.x), abs(p.y)) < p.w)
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

    @Test func bentTrucksKeepTheChassisOnGradeInBothDirections() throws {
        let survey = try sceneFiles().catalog.survey
        let spec = survey.vehicles.gvb15g
        var heights: [Int16] = []
        for z in -16 ... 16 {
            for x in -16 ... 16 {
                heights.append(Int16(10 * x - 6 * z))
            }
        }
        let ground = Elevation(span: 32, heights: heights, bridges: [])
        let map = DrivingMap(survey: survey, elevation: ground, trees: [])
        for metres: Float in [-18, -10, -5, 0, 5, 10, 18] {
            let rig = Articulation.straight.bending(
                spec: spec,
                distance: metres,
                yaw: metres * 0.1,
            ).rig
            #expect(rig.bending(spec: spec, distance: 0, yaw: 1).rig == rig)
            let plane = WheelPlane(pose: .identity, rig: rig, spec: spec, map: map)
            #expect(abs(plane.height - 90) < 0.001)
            #expect(abs(tan(plane.roll) - 0.10) < 0.001)
            #expect(abs(tan(plane.pitch) - 0.06) < 0.001)
        }
    }

    @Test(arguments: [Vehicle.gvb15g, .boeing, .breda, .siemens], [false, true])
    func trailingTramAxleFollowsTheLeadingAxleThroughTheCorner(
        vehicle: Vehicle,
        sBend: Bool,
    ) throws {
        let map = try sceneFiles().drivingMap()
        // Open ground east of Michelangelo keeps the whole turn clear of obstacles.
        let start = Pose(x: 170, z: 30, heading: 0)
        for reverse in [false, true] {
            var tram = Car(vehicle, parked: start, map: map)
            let spec = tram.spec
            func axle(rear: Bool) -> Pose {
                let truck = rear ? tram.rig.rear.axle(spec.rear) : tram.rig.front.axle(spec.front)
                return tram.pose.placing(truck)
            }
            func drive(to metres: Float) throws {
                for _ in 0 ..< 1500 {
                    if tram.trip >= metres {
                        break
                    }
                    let turn: Float = sBend && tram.trip >= 9 ? -1 : 1
                    let input = DriverInput(
                        turn: tram.trip < 18 ? turn : 0,
                        throttle: reverse ? 0 : 1,
                        brake: reverse ? 1 : 0,
                    )
                    tram.advance(input: input, seconds: 1 / 120, map: map, grip: 1)
                }
                try #require(tram.trip >= metres)
            }

            try drive(to: sBend ? 3.1 : 5)
            let entry = axle(rear: reverse)
            #expect(abs(entry.heading) > 0.15)
            #expect(abs(tram.pose.heading) < 0.001)
            #expect(abs(axle(rear: !reverse).position.x - start.x) < 0.01)
            try drive(to: tram.trip + spec.wheelbase)
            let tail = axle(rear: !reverse)
            #expect(simd_distance(tail.position, entry.position) < 0.14)
            let right = entry.heading.offset(right: 1, forward: 0)
            #expect(abs(simd_dot(tail.position - entry.position, right)) < 0.03)
            #expect(abs(tail.heading - entry.heading) < 0.01)
            try drive(to: 42)
            #expect(tram.rig.isStraight)
        }
    }

    @Test func reversingMidCornerRollsTheBendBackOutWithoutSwingingTheOtherCab() throws {
        let spec = try sceneFiles().catalog.survey.vehicles.gvb15g
        let entry = Articulation.straight.bending(spec: spec, distance: 5, yaw: 0.3)
        let backing = entry.rig.bending(spec: spec, distance: -2, yaw: 0)
        #expect(abs(backing.rig.front.cab.heading - 0.18) < 0.001)
        #expect(backing.rig.rear.cab == .identity)
        #expect(abs(backing.yaw) < 0.001)
        #expect(backing.rig.bending(spec: spec, distance: -3, yaw: 0).rig == .straight)
    }

    @Test(arguments: [Vehicle.boeing, .breda, .siemens])
    func muniBodiesMeetOverTheCentreTruckWhileTheOuterTrucksSteer(_ vehicle: Vehicle) throws {
        let files = try sceneFiles()
        let map = try files.drivingMap()
        let date = Date(timeIntervalSince1970: 0)
        var drive = Drive(map: map, date: date)
        drive.selectVehicle(vehicle)
        drive.toggleTracks()
        drive.reset(to: Pose(x: 170, z: 30, heading: 0))
        for _ in 0 ..< 120 {
            drive.advance(1 / 60, input: DriverInput(turn: 1, throttle: 1), date: date)
        }
        let rig = drive.car.rig
        #expect(rig.front.cab.heading > 0)
        #expect(rig.front.truck.heading > rig.front.cab.heading)
        #expect(rig.rear.cab == .identity)
        #expect(rig.rear.truck == .identity)
        let transforms = drive.transforms(joints: files.catalog.vehicles[vehicle].joints)
        let body = try #require(transforms[.body])
        for back in [false, true] {
            let cab = try #require(transforms[back ? .rearCab : .frontCab])
            let truck = try #require(transforms[back ? .rearTruck : .frontTruck])
            let axle = back ? drive.car.spec.rear : drive.car.spec.front
            let pivot = SIMD4<Float>(0, 0, axle.z, 1)
            #expect(simd_distance(body.columns.3, cab.columns.3) < 0.001)
            #expect(simd_distance(cab * pivot, truck * pivot) < 0.001)
        }
    }

    @Test func tramCabsShareTheirHingesAndStayInThePortraitView() throws {
        let files = try sceneFiles()
        let map = try files.drivingMap()
        let date = Date(timeIntervalSince1970: 0)
        var drive = Drive(map: map, date: date)
        drive.selectVehicle(.gvb15g)
        drive.toggleTracks()
        let start = try #require(map.survey.starts.first { $0.name == "Andrew Street" })
        drive.reset(to: start.pose)
        for _ in 0 ..< 120 {
            drive.advance(1 / 60, input: DriverInput(turn: 1, throttle: 1), date: date)
        }
        #expect(drive.car.rig.front.cab.heading > 0.2)
        #expect(drive.car.rig.rear.cab == .identity)
        let pins = try #require(drive.car.spec.hinges?.link)
        let sections = drive.transforms(joints: files.catalog.vehicles.gvb15g.joints)
        let aspect = Float(390) / 844
        let body = try #require(sections[.body])
        for back in [false, true] {
            let cab = try #require(sections[back ? .rearCab : .frontCab])
            let link = try #require(sections[back ? .rearLink : .frontLink])
            let inner = try #require(sections[back ? .rearInner : .frontInner])
            let outer = try #require(sections[back ? .rearOuter : .frontOuter])
            let sign: Float = back ? 1 : -1
            let a = SIMD4<Float>(0, 0, sign * pins.inner, 1)
            let b = SIMD4<Float>(0, 0, sign * pins.outer, 1)
            #expect(simd_distance(body * a, inner * a) < 0.001)
            #expect(simd_distance(link * a, inner * a) < 0.001)
            #expect(simd_distance(link * b, outer * b) < 0.001)
            #expect(simd_distance(cab * b, outer * b) < 0.001)
            let chase = drive.viewpoint(aspect: aspect, backwards: !back, dt: 0)
            let window = chase.projection(aspect: aspect) * cab
            for side in [Float(-0.8), 0.8] {
                let edge = window * SIMD4<Float>(side, 2.29, sign * 11.42, 1)
                #expect(max(abs(edge.x), abs(edge.y)) < edge.w)
            }
        }
        drive.camera.cycle()
        let eye = drive.car.spec.eye
        for back in [false, true] {
            let cab = try #require(sections[back ? .rearCab : .frontCab])
            let driver = drive.viewpoint(aspect: aspect, backwards: back, dt: 0)
            let local = cab.inverse * SIMD4(driver.eye, 1)
            #expect(abs(local.z - (back ? -eye.z : eye.z)) < 0.001)
            #expect(abs(local.y - eye.y) < 0.001)
        }
        drive.reset(to: start.pose)
        #expect(drive.car.rig == .straight)
        #expect(drive.car.vehicle == .gvb15g)
    }

    @Test func powellHasSeparatePlatformsAndPullsTheGripAtCableSpeed() throws {
        let files = try sceneFiles()
        let date = Date(timeIntervalSince1970: 1_782_060_060)
        var drive = try Drive(map: files.drivingMap(), date: date)
        drive.selectVehicle(.powell)
        let joints = files.catalog.vehicles.powell.joints
        drive.camera.cycle()
        let body = try #require(drive.transforms(joints: joints)[.body])
        for backwards in [false, true] {
            let view = drive.viewpoint(aspect: 0.46, backwards: backwards, dt: 0)
            let eye = body.inverse * SIMD4(view.eye, 1)
            let expected: ClosedRange<Float> = backwards ? 3.1 ... 4 : -2.5 ... -0.7
            #expect(expected.contains(eye.z))
        }

        // Measure the handgrips relative to the body to remove the road
        // grade and suspension. Positive Z is a pull towards the gripman.
        func pull(_ joint: Joint, on drive: Drive) throws -> Float {
            let pose = drive.transforms(joints: joints)
            let transform = try #require(pose[.body]).inverse * #require(pose[joint])
            return (transform * SIMD4<Float>(0, 1, 0, 0)).z
        }
        #expect(try abs(pull(.grip, on: drive)) < 0.001)
        for _ in 0 ..< 50 {
            drive.advance(0.1, input: DriverInput(throttle: 1), date: date)
        }
        #expect(abs(drive.car.speed / 0.44704 - 9.5) < 0.02)
        #expect(try pull(.grip, on: drive) > 0.4)
        #expect(try abs(pull(.trackBrake, on: drive)) < 0.001)
        drive.advance(0.1, input: DriverInput(brake: 1), date: date)
        #expect(try pull(.trackBrake, on: drive) > 0.35)
        #expect(try abs(pull(.grip, on: drive)) < 0.001)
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
