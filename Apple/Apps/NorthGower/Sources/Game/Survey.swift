import simd

/// Coordinates are metres east and south of the survey origin. Headings
/// increase clockwise from north. A Metal position inserts height between x and z.
struct Pose: Decodable, Hashable {
    var x: Float
    var z: Float
    var heading: Float

    var position: SIMD2<Float> {
        SIMD2(x, z)
    }

    func offset(right: Float, forward: Float) -> SIMD2<Float> {
        position + heading.offset(right: right, forward: forward)
    }
}

extension Float {
    func offset(right: Float, forward: Float) -> SIMD2<Float> {
        let sine = sin(self)
        let cosine = cos(self)
        return SIMD2(right * cosine + forward * sine, right * sine - forward * cosine)
    }

    func clamped(_ minimum: Float, _ maximum: Float) -> Float {
        min(maximum, max(minimum, self))
    }
}

extension SIMD2<Float> {
    func atHeight(_ elevation: Float) -> SIMD3<Float> {
        SIMD3(x, elevation, y)
    }
}

extension SIMD3<Float> {
    var ground: SIMD2<Float> {
        SIMD2(x, z)
    }
}

struct Survey: Decodable {
    struct Origin: Decodable {
        let latitude: Double
        let longitude: Double
    }

    struct Bounds: Decodable {
        let west, east, north, south: Float

        func contains(_ point: SIMD2<Float>) -> Bool {
            (west ... east).contains(point.x) && (north ... south).contains(point.y)
        }
    }

    struct Axle: Decodable {
        let track, radius, z, halfWidth: Float
    }

    enum Landmark: String, Decodable {
        case grocery = "P"
        case school = "S"
        case creek = "≈"
        case recreation = "R"
    }

    struct Start: Decodable, Hashable {
        let name: String
        let pose: Pose
        let pin: Landmark?
    }

    struct StreetLabel: Decodable {
        let name: String
        let center: SIMD2<Float>
        let angle: Double
    }

    struct Road: Decodable {
        struct Chord: Decodable {
            let a, b: SIMD2<Float>
            let starts: [Pose]
        }

        struct Circle: Decodable {
            let x, z, radius: Float
        }

        let name: String
        let width: Float
        let segments: [Chord]
        let barriers: [Barrier]
        let circle: Circle?
    }

    struct Strip: Decodable {
        let width: Float
        let path: [SIMD2<Float>]
    }

    struct Barrier: Decodable {
        let center: SIMD2<Float>
        let radius: Float
        let restart: Pose
    }

    struct Obstacle: Decodable {
        let center: SIMD2<Float>
        let width, depth, yaw: Float
        let radius: Float?
    }

    struct Walkway: Decodable {
        // East, south, rise above the ground at this corner.
        let corners: [SIMD3<Float>]
        let island: Bool
    }

    struct Lot: Decodable {
        let name: String
        let outline: [SIMD2<Float>]
        let islands: [[SIMD2<Float>]]
    }

    struct Waterway: Decodable {
        // East, south, water level.
        let name: String
        let banks: [[SIMD3<Float>]]
    }

    struct Field: Decodable {
        let code: Int
        let rings: [[SIMD2<Float>]]
    }

    let front, rear: Axle
    let wheelbase: Float
    let home: Pose
    let origin: Origin
    let bounds: Bounds
    let signalCycle: [SignalPhase]
    let crossing: SIMD2<Float>
    let starts: [Start]
    let labels: [StreetLabel]
    let drivingClearance: Float
    let roads: [Road]
    let strips, merges: [Strip]
    let buildings, yard: [Obstacle]
    let poles: [SIMD2<Float>]
    let bridges: [Bridge]
    let paving: [[SIMD2<Float>]]
    let walkways: [Walkway]
    let lots: [Lot]
    let waterways: [Waterway]
    let fields: [Field]
}

struct SignalPhase: Decodable, Equatable {
    enum Aspect: String, Decodable {
        case green
        case amber
        case red
    }

    let until: Float
    let fourth, roger: Aspect
}

extension Survey {
    func signal(at seconds: Float) -> SignalPhase {
        // The bundle loader verifies a nonempty cycle with a positive duration.
        let time = seconds.truncatingRemainder(dividingBy: signalCycle[signalCycle.count - 1].until)
        return signalCycle.first { time < $0.until } ?? signalCycle[0]
    }
}

struct Tree: Decodable {
    let center: SIMD3<Float>
    let radius, height: Float
    let axes: SIMD4<Float>
    let tint: SIMD3<Float>
    let seed: Int
    let grove: Int?
}
