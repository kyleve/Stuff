import Foundation
@testable import NorthGower
import simd
import Testing

func sceneFiles() throws -> SceneFiles {
    let folder = try #require(Bundle.main.resourceURL)
    return try SceneFiles(folder: folder)
}

struct DrivingMapTests {
    @Test func startsAndBothLanesClearScenery() throws {
        let map = try sceneFiles().drivingMap()
        let survey = map.survey
        #expect(map.location(at: survey.home.position) == "Michelangelo Court")
        #expect(map.fits(survey.home, vehicle: .opel, rig: .straight))
        #expect(survey.starts.count >= 37)
        for start in survey.starts {
            #expect(
                map.fits(start.pose, vehicle: .opel, rig: .straight),
                "\(start.name) overlaps an obstacle",
            )
            #expect(map.isPaved(start.pose.position), "\(start.name) starts off the pavement")
        }

        // Probe at 1.5 m intervals on both sides of the centreline.
        // Exclude only the intentional barriers at the survey boundary.
        for road in survey.roads {
            for chord in road.segments {
                let edge = chord.b - chord.a
                let length = simd_length(edge)
                let right = SIMD2(-edge.y, edge.x) / length * road.width / 4
                for d in stride(from: Float.zero, to: length, by: 1.5) {
                    let point = chord.a + edge * (d / length)
                    if map.barriers
                        .contains(where: { simd_distance($0.center, point) < 3 })
                    {
                        continue
                    }
                    if map.blocked(point - right) || map.blocked(point + right) {
                        Issue.record("Blocked lane on \(road.name) near \(point)")
                        return
                    }
                }
                let invalid = chord.starts
                    .first {
                        !map.fits($0, vehicle: .opel, rig: .straight) || !map.isPaved($0.position)
                    }
                #expect(invalid == nil, "Invalid map start on \(road.name)")
            }
        }
    }

    @Test func bothEndsOfTheTrainClearSceneryAtEveryDestination() throws {
        let map = try sceneFiles().drivingMap()
        for vehicle in Vehicle.allCases where vehicle != .opel {
            #expect(map.fits(map.survey.home, vehicle: vehicle, rig: .straight))
            for start in map.survey.starts {
                let pose = map.parkingPose(near: start.pose, for: vehicle)
                #expect(
                    map.fits(pose, vehicle: vehicle, rig: .straight),
                    "\(start.name) overlaps the \(vehicle)",
                )
                #expect(
                    simd_distance(pose.position, start.pose.position) < 20,
                    "\(start.name) is too far away",
                )
            }
        }
        // On a boundary street the GT clears the fence while the R68's
        // end cab still reaches it. Move the train a few metres up the lane.
        let blocked = try #require(map.survey.roads.lazy.flatMap(\.segments)
            .flatMap(\.starts).first { !map.fits($0, vehicle: .r68, rig: .straight) })
        #expect(map.fits(blocked, vehicle: .opel, rig: .straight))
        let parked = map.parkingPose(near: blocked, for: .r68)
        #expect(map.fits(parked, vehicle: .r68, rig: .straight))
        #expect(simd_distance(parked.position, blocked.position) <= 19)
    }

    @Test func obstaclesBlockTheCarAcrossSpatialCells() throws {
        let files = try sceneFiles()
        let map = try files.drivingMap()
        let survey = map.survey
        let posts = survey.poles + files.catalog.trees.map(\.center.ground)
        for x: Float in [-1, 1] {
            for z: Float in [-1, 1] {
                // Corners routinely fall in a different 32 m square than
                // the centre. Probe just inside the car's clearance.
                let offset = SIMD2(x, z) * 0.5
                for post in posts where !map.blocked(post + offset) {
                    Issue.record("Missing tree or pole near \(post)")
                    return
                }
                for site in survey.buildings + survey.yard {
                    let corner: SIMD2<Float> = if let radius = site.radius {
                        simd_normalize(SIMD2(x, z)) * (radius + 0.7)
                    } else {
                        (-site.yaw).offset(
                            right: x * (site.width / 2 + 0.7),
                            forward: z * (site.depth / 2 + 0.7),
                        )
                    }
                    if !map.blocked(site.center + corner) {
                        Issue.record("Unprotected corner at \(site.center + corner)")
                        return
                    }
                }
            }
        }
        #expect(!map.blocked([-215, -278]), "The farmyard beside the barn should be open.")
    }

    @Test func drivingIntoEachClosureStopsTheCarBeforeTheBarrier() throws {
        let map = try sceneFiles().drivingMap()
        #expect(!map.barriers.isEmpty)
        for wall in map.barriers {
            var pose = wall.restart
            pose.heading += .pi
            var car = Car(.opel, parked: pose, map: map)
            // Observe the impact itself. Holding the throttle for several
            // more steps lets the car creep forward into the remaining gap.
            for _ in 0 ..< 360 {
                car.advance(input: DriverInput(throttle: 1), seconds: 1 / 120, map: map, grip: 1)
                if car.impact > 0 {
                    break
                }
            }
            #expect(car.impact > 0)
            #expect(car.speed == 0)
            #expect(car.trip > 4.5 && car.trip < 4.7)
            #expect(map.fits(car.pose, vehicle: .opel, rig: .straight))
        }
    }

    @Test func junctionPicksBelongToTheSelectedApproach() throws {
        let map = try sceneFiles().drivingMap()
        let fourth = try #require(map.roadStart(near: [-405.93036, 665.64833], within: 30)).pose
        let russvern = try #require(map.roadStart(near: [-14.5, -193.5], within: 30)).pose
        #expect(abs(fourth.heading - 2.4316) < 0.001)
        #expect(abs(russvern.heading - 1.8) < 0.001)
        #expect(map.isPaved([-258.27166, -378.71797]))
        #expect(map.isPaved([-263.11, -600.01]))
        for wall in map.barriers {
            let pose = try #require(map.roadStart(near: wall.center, within: 30)).pose
            #expect(map.fits(pose, vehicle: .opel, rig: .straight))
            #expect(simd_dot(
                pose.position - wall.center,
                pose.heading.offset(right: 0, forward: 1),
            ) > 5)
        }
    }

    @Test func turnaroundDependsOnTheProjectedTapBeforeLaneSampling() throws {
        let map = try sceneFiles().drivingMap()
        // The nearest two-metre sample faces the barricade at both bends.
        // The actual tap projects just inside the ten-metre turnaround.
        let fourth = try #require(map.roadStart(near: [474.23547, 1652.48094], within: 5))
        let prince = try #require(map.roadStart(near: [25.73736, -1600.66108], within: 5))
        #expect(fourth.name == "Fourth Line Road")
        #expect(abs(fourth.pose.heading + 0.6937) < 0.001)
        #expect(prince.name == "Prince of Wales Drive")
        #expect(abs(prince.pose.heading + 2.8329) < 0.001)
        let shoulder = try #require(map.roadStart(near: [477.25, 1649.91], within: 5))
        #expect(shoulder.pose == fourth.pose)
        let through = try #require(map.roadStart(near: [473.9, 1652.0], within: 5))
        #expect(abs(through.pose.heading - 2.4399) < 0.001)
    }

    @Test func decksCarryTheCarAboveTheWaterAndRailsBlockTheSides() throws {
        let map = try sceneFiles().drivingMap()
        #expect(map.survey.bridges.count >= 7)
        for bridge in map.survey.bridges {
            let p = SIMD2(bridge.x, bridge.z)
            #expect(map.water(at: p) != nil)
            #expect(!map.blocked(p))
            #expect(map.height(at: p) > map.elevation.earth(p) + 1)
            #expect(map.blocked(p + bridge.heading.offset(right: bridge.right - 0.19, forward: 0)))
        }

        let creek = try #require(map.survey.starts.first { $0.pin == .creek })
        #expect(map.location(at: creek.pose.position) == "Stevens Creek")
        let shore = try #require(map.survey.waterways.first { $0.name == "Stevens Creek" }?.banks
            .first)
        let bank = try #require(shore.first { abs($0.x) < 1100 && abs($0.y) < 1100 })
        let openWater = (-10 ... 10).map { SIMD2(bank.x + Float($0), bank.y) }.first {
            map.water(at: $0) != nil && map.elevation.crossing(at: $0) == nil
        }
        let point = try #require(openWater)
        #expect(map.blocked(point))
    }

    @Test func damagedSliceCannotProducePartialTerrain() throws {
        let files = try sceneFiles()
        let slice = Slice(offset: files.terrain.data.count - 2, length: 4, size: 48)
        #expect(throws: SceneError.self) {
            try files.terrain.read(slice, byteCount: 48)
        }
    }
}
