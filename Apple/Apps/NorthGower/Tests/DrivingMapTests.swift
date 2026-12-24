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
        #expect(map.fits(survey.home))
        #expect(survey.starts.count >= 37)
        for start in survey.starts {
            #expect(map.fits(start.pose), "\(start.name) overlaps an obstacle")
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
                let invalid = chord.starts.first { !map.fits($0) || !map.isPaved($0.position) }
                #expect(invalid == nil, "Invalid map start on \(road.name)")
            }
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
            #expect(map.fits(pose))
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
