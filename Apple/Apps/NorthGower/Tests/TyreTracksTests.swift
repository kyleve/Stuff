import Foundation
@testable import NorthGower
import simd
import Testing

struct TyreTracksTests {
    @Test func treadFollowsAllFourEdgesAboveRaisedBridgeApproaches() throws {
        let map = try sceneFiles().drivingMap()
        let bridge = try #require(map.survey.bridges.first { abs($0.x + 131) < 3 })
        let start = Pose(x: bridge.x, z: bridge.z, heading: bridge.heading)
        var tracks = TyreTracks()
        for distance in [Float(14), Float(19)] {
            let point = start.offset(right: 1.9, forward: distance)
            let car = Car(
                .opel,
                parked: Pose(x: point.x, z: point.y, heading: start.heading),
                map: map,
            )
            tracks.follow(car, map: map)
        }
        #expect(tracks.sections.count >= 18)
        var aboveApproach = false
        for section in tracks.sections {
            for index in 0 ..< 4 {
                let edge = section[index]
                let p = SIMD2(edge.x, edge.z)
                let height = map.height(at: p)
                #expect(edge.y > height && edge.y < height + 0.02)
                let rise = height - map.elevation.earth(p)
                if rise > 0.15, rise < 0.5 {
                    aboveApproach = true
                }
            }
        }
        #expect(aboveApproach)
    }
}
