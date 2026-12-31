import Foundation
@testable import NorthGower
import simd
import Testing

struct RailJourneyTests {
    private let date = Date(timeIntervalSince1970: 1_782_060_060)

    @Test func eachRailVehicleTakesBothRussvernBranches() throws {
        let map = try sceneFiles().drivingMap()
        let start = try #require(map.survey.starts.first { $0.name == "Russvern Drive" })
        for vehicle in Vehicle.allCases where vehicle != .opel {
            var left = Drive(map: map, date: date)
            left.selectVehicle(vehicle)
            left.reset(to: start.pose)
            var right = left
            right.selectTrack(.right)
            #expect(left.car.journey?.nextSwitch.selected?.street == "Russvern Drive")
            #expect(right.car.journey?.nextSwitch.selected?.street == "Michelangelo Court")
            #expect(left.car.journey?.litCurve != right.car.journey?.litCurve)
            func takeBranch(_ drive: inout Drive) {
                for _ in 0 ..< 240 {
                    if drive.car.trip >= 79 {
                        break
                    }
                    drive.advance(0.1, input: DriverInput(throttle: 1), date: date)
                }
                #expect(drive.car.trip > 78, "\(vehicle)")
                #expect(drive.car.impact == 0)
            }
            takeBranch(&left)
            takeBranch(&right)
            #expect(map.location(at: left.car.pose.position) == "Russvern Drive")
            #expect(map.location(at: right.car.pose.position) == "Michelangelo Court")
            #expect(simd_distance(left.car.pose.position, right.car.pose.position) > 50)
        }
    }

    @Test func bothTrucksSitTangentToTheMichelangeloCurve() throws {
        let survey = try sceneFiles().catalog.survey
        let start = try #require(survey.starts.first { $0.name == "Russvern Drive" })
        for vehicle in Vehicle.allCases where vehicle != .opel {
            let spec = survey.vehicles[vehicle]
            var run = RailJourney(near: start.pose, length: spec.length, lines: survey.rails)
            run.select(.right)
            let junction = run.nextSwitch
            let exit = try #require(junction.selected)
            let curve = survey.rails[exit.line]
            _ = run.roll(junction.metres + spec.length / 2 + Float(curve.length / 2))
            let gear = RunningGear(on: run, spec: spec)
            // Sample the selected curve independently of the distances used to fit the car.
            for axle in [gear.rig.front.axle(spec.front), gear.rig.rear.axle(spec.rear)] {
                let truck = gear.pose.placing(axle)
                var nearest = curve.pose(at: 0)
                for s in stride(from: 0.01, through: curve.length, by: 0.01) {
                    let point = curve.pose(at: s)
                    if simd_distance(truck.position, point.position) < simd_distance(
                        truck.position,
                        nearest.position,
                    ) {
                        nearest = point
                    }
                }
                let heading = nearest.heading + (exit.reverse ? .pi : 0)
                #expect(simd_distance(nearest.position, truck.position) < 0.01, "\(vehicle)")
                #expect(abs((truck.heading - heading).wrappedAngle) < 0.01, "\(vehicle)")
            }
        }
    }

    @Test func reversingThroughFourthLineCyclesAllThreeExits() throws {
        let map = try sceneFiles().drivingMap()
        let start = Pose(x: -824.49, z: 188.8, heading: 2.434)
        var run = RailJourney(
            near: start,
            length: map.survey.vehicles.r68.length,
            lines: map.survey.rails,
        )
        _ = run.roll(-1)
        for street in ["Fourth Line Road", "Edward Kidd Crescent", "Shellstar Drive"] {
            let junction = run.nextSwitch
            #expect(junction.selected?.street == street)
            var beyond = run
            _ = beyond.roll(-junction.metres - 45)
            #expect(map.location(at: beyond.pose(at: 0).position) == street)
            run.select(.cycle)
        }
    }

    @Test func settingTheNextSwitchUnderWayCannotRewriteTheCurveBehindTheCab() throws {
        let survey = try sceneFiles().catalog.survey
        let start = try #require(survey.starts.first { $0.name == "Russvern Drive" })
        let spec = survey.vehicles.gvb15g
        var run = RailJourney(near: start.pose, length: spec.length, lines: survey.rails)
        run.select(.right)
        let first = run.nextSwitch.approach
        var samples = [RunningGear(on: run, spec: spec)]
        for metre in 1 ... 110 {
            _ = run.roll(1)
            if metre == 31 {
                #expect(run.nextSwitch.approach != first)
                run.select(.left)
            }
            samples.append(RunningGear(on: run, spec: spec))
        }
        #expect(samples.contains { !$0.rig.isStraight })
        for expected in samples.dropLast().reversed() {
            _ = run.roll(-1)
            let current = RunningGear(on: run, spec: spec)
            #expect(simd_distance(current.pose.position, expected.pose.position) < 0.001)
            #expect(abs(current.rig.front.cab.heading - expected.rig.front.cab.heading) < 0.001)
            #expect(abs(current.rig.rear.cab.heading - expected.rig.rear.cab.heading) < 0.001)
        }
    }

    @Test func everyGarageAndMapStartClearsTheScenery() throws {
        let map = try sceneFiles().drivingMap()
        var drive = Drive(map: map, date: date)
        for vehicle in Vehicle.allCases where vehicle != .opel {
            drive.selectVehicle(vehicle)
            for start in map.survey.starts {
                drive.reset(to: start.pose)
                let car = drive.car
                #expect(car.journey != nil)
                #expect(
                    map.fits(car.pose, vehicle: vehicle, rig: car.rig),
                    "\(vehicle) at \(start.name)",
                )
                #expect(car.trip == 0)
            }
        }
    }

    @Test func changingTheNextLapAtCraighurstKeepsTheCurrentCurveUnderTheCab() throws {
        let survey = try sceneFiles().catalog.survey
        let pin = try #require(survey.starts.first { $0.name == "Craighurst Drive" })
        let spec = survey.vehicles.gvb15g
        var run = RailJourney(near: pin.pose, length: spec.length, lines: survey.rails)
        run.select(.left)
        _ = run.roll(46)
        let lap = run.nextSwitch
        #expect(lap.metres > 500)
        let light = try #require(run.litCurve)
        let gear = RunningGear(on: run, spec: spec)
        run.select(.cycle)
        #expect(run.litCurve == light)
        #expect(RunningGear(on: run, spec: spec).rig == gear.rig)
        #expect(run.nextSwitch.index != lap.index)
        var backing = run
        _ = backing.roll(-20)
        _ = backing.roll(12)
        #expect(backing.litCurve != light)
        _ = run.roll(lap.metres - 5)
        #expect(abs(run.nextSwitch.metres - 5) < 0.01)
        #expect(run.litCurve != light)
    }

    @Test func fourthLineLightsTheTurnBeforeTheShortApproachToRogerStevens() throws {
        let survey = try sceneFiles().catalog.survey
        let start = Pose(x: -480, z: 580, heading: 2.43)
        var run = RailJourney(
            near: start,
            length: survey.vehicles.gvb15g.length,
            lines: survey.rails,
        )
        _ = run.roll(80)
        #expect(run.nextSwitch.metres > 5 && run.nextSwitch.metres < 8)
        let straight = try #require(run.litCurve)
        run.select(.left)
        let turn = try #require(run.litCurve)
        #expect(turn != straight)
        #expect(turn == run.nextSwitch.selected?.line)
        #expect(run.nextSwitch.selected?.street == "Roger Stevens Drive")
        _ = run.roll(10)
        run.select(.right)
        #expect(run.litCurve == turn)
    }

    @Test func aMapTapOnTheRussvernBendCannotBoardADistantStreet() throws {
        let map = try sceneFiles().drivingMap()
        let tap = Pose(x: -278.37, z: -67.89, heading: 1.6743)
        var drive = Drive(map: map, date: date)
        drive.selectVehicle(.gvb15g)
        drive.reset(to: tap)
        let spot = drive.car.pose.position
        #expect(map.location(at: spot) == "Russvern Drive")
        #expect(simd_distance(spot, tap.position) < 8)
    }

    @Test func boardingOnStillwoodStaysBesideTheMapPinThroughTheBend() throws {
        let map = try sceneFiles().drivingMap()
        let start = try #require(map.survey.starts.first { $0.name == "Stillwood Drive" })
        var drive = Drive(map: map, date: date)
        drive.selectVehicle(.gvb15g)
        drive.reset(to: start.pose)
        #expect(simd_distance(drive.car.pose.position, start.pose.position) < 2.5)
    }

    @Test func holdingThePedalAtTheEndOfCarolinCourtCannotRunPastTheBuffers() throws {
        let map = try sceneFiles().drivingMap()
        let terminal = try #require(map.survey.rails.first { $0.street == "Carolin Court" })
        var drive = Drive(map: map, date: date)
        drive.selectVehicle(.r68)
        drive.reset(to: terminal.pose(at: terminal.length))
        for _ in 0 ..< 30 {
            drive.advance(0.1, input: DriverInput(throttle: 1), date: date)
        }
        let trip = drive.car.trip
        #expect(trip > 0 && trip < 1)
        #expect(drive.car.speed == 0 && drive.car.brakes)
        #expect(drive.car.journey?.nextSwitch.metres == 0)
        drive.advance(0.15, input: DriverInput(throttle: 1), date: date)
        #expect(trip == drive.car.trip)
        for _ in 0 ..< 20 {
            drive.advance(0.1, input: DriverInput(brake: 1), date: date)
        }
        #expect(drive.car.journey?.backing == true)
        #expect(drive.car.speed < 0 && drive.car.trip > trip + 1)
    }
}
