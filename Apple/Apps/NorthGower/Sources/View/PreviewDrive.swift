#if DEBUG
    import Foundation
    import SwiftUI

    /// A small flat junction for previews. No device or archive access.
    @MainActor
    enum PreviewDrive {
        static let survey: Survey = {
            let car = Pose(x: 2, z: 110, heading: 0.26)
            let start = Survey.Start(
                name: "Stevens Creek",
                pose: Pose(x: 160, z: 2, heading: 1.58),
                pin: .creek,
            )
            let north = Survey.Road.Chord(a: [0, 420], b: [0, -420], starts: [car])
            let east = Survey.Road.Chord(a: [-420, 0], b: [420, 0], starts: [start.pose])
            let axle = Survey.Axle(track: 1.32, radius: 0.29, z: 1.2, halfWidth: 0.1)
            return Survey(
                front: Survey.Axle(track: 1.32, radius: 0.29, z: -1.2, halfWidth: 0.1),
                rear: axle,
                wheelbase: 2.4,
                home: car,
                origin: Survey.Origin(
                    latitude: 45.1375,
                    longitude: -75.711,
                ),
                bounds: Survey.Bounds(west: -420, east: 420, north: -420, south: 420),
                signalCycle: [SignalPhase(until: 20, fourth: .green, roger: .red)],
                crossing: .zero,
                starts: [start, Survey.Start(name: "Michelangelo Court", pose: car, pin: nil)],
                labels: [],
                drivingClearance: 1,
                roads: [
                    Survey.Road(
                        name: "Michelangelo Court",
                        width: 8,
                        segments: [north],
                        barriers: [],
                        circle: nil,
                    ),
                    Survey.Road(
                        name: "Roger Stevens Drive",
                        width: 9,
                        segments: [east],
                        barriers: [],
                        circle: nil,
                    ),
                ],
                strips: [],
                merges: [],
                buildings: [],
                yard: [],
                poles: [],
                bridges: [],
                paving: [],
                walkways: [],
                lots: [],
                waterways: [],
                fields: [],
            )
        }()

        static func session() -> DriveSession {
            let ground = Elevation(span: 2, heights: Array(repeating: 0, count: 9), bridges: [])
            let map = DrivingMap(survey: survey, elevation: ground, trees: [])
            let game = DriveSession(
                map: map,
                date: Date(timeIntervalSince1970: 1_782_060_060),
                folder: Bundle.main.bundleURL,
            )
            game.firstFrame()
            return game
        }

        static var atlas: StreetAtlas {
            do { return try StreetAtlas(survey: survey) }
            catch { preconditionFailure("Invalid preview map. \(error)") }
        }
    }
#endif
