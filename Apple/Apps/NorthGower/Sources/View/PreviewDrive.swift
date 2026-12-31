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
            func model(
                length: Float,
                axle: Float,
                hinges: VehicleSpec.Hinges? = nil,
            ) -> VehicleSpec {
                VehicleSpec(
                    front: .init(track: 1.32, radius: 0.29, z: -axle, halfWidth: 0.1),
                    rear: .init(track: 1.32, radius: 0.29, z: axle, halfWidth: 0.1),
                    wheelbase: axle * 2,
                    length: length,
                    width: 1.8,
                    height: 1.4,
                    eye: .init(x: -0.25, y: 1.072, z: -0.37, rearZ: nil),
                    head: .init(x: 0.5, y: 0.6, z: -length / 2),
                    tail: .init(x: 0.5, y: 0.6, z: length / 2),
                    probes: [.init(right: 0, forward: 0)],
                    handling: .init(
                        thrust: 7,
                        reverse: 4,
                        brake: 12,
                        emergency: 14,
                        lift: 1,
                        maxSpeed: 54,
                        maxReverse: 9,
                        lock: 0.6,
                        steeringFalloff: 0.01,
                        steeringAxles: 1,
                        lateral: 15,
                    ),
                    hinges: hinges,
                )
            }
            let streetcar = model(
                length: 18,
                axle: 6.1,
                hinges: .init(link: nil, limit: 25 * .pi / 180),
            )
            return Survey(
                vehicles: Fleet(
                    opel: model(length: 4, axle: 1.2),
                    r68: model(length: 18, axle: 6.6),
                    gvb15g: model(
                        length: 24,
                        axle: 8.096,
                        hinges: .init(link: .init(inner: 1.8, outer: 6.2096), limit: 0.335),
                    ),
                    boeing: streetcar,
                    breda: streetcar,
                    siemens: streetcar,
                    powell: model(length: 8.382, axle: 2.343),
                ),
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
                rails: [
                    RailLine(
                        street: "Michelangelo Court",
                        start: [],
                        end: [],
                        points: [
                            .init(x: 0, z: 420, heading: 0, metres: 0),
                            .init(x: 0, z: -420, heading: 0, metres: 840),
                        ],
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
