import simd

/// Offline description of the same scene used by the browser. Mesh
/// buffers, raster data and winter scenery have separate address spaces.
struct SceneCatalog: Decodable {
    struct Car: Decodable {
        struct Pivot: Decodable {
            let name: Joint
            let origin, axis: SIMD3<Float>
        }

        let mesh, shadow: Geometry
        let joints: [Pivot]
    }

    struct Light: Decodable {
        let position, spill: SIMD3<Float>
        let porch: Bool
    }

    struct Texture: Decodable {
        let name: String
        let srgb: Bool
    }

    struct Decal: Decodable {
        let name: String
        let width, height: Int
        let data: Slice
    }

    struct Maps: Decodable {
        let span: Int
        let height, region, fields, lanes, records, rows: Slice
        let columns, paintRow, side, resolution: Int
        let patches: [Slice]
    }

    struct Tile: Decodable {
        let x, z, radius: Float
        let mesh: Geometry
        let distant: Geometry?
    }

    struct SwitchLamp: Decodable {
        let line: Int
        let mesh: Geometry
    }

    struct Canopies: Decodable {
        struct Templates: Decodable {
            let trunks, limbs, leaves, needles, twigs: Geometry
        }

        struct Block: Decodable {
            struct Group: Decodable {
                enum Part: String, Decodable {
                    case trunks
                    case limbs
                    case leaves
                    case needles
                }

                let name: Part
                let data: Slice
            }

            let x, z: Float
            let groups: [Group]
        }

        let templates: Templates
        let blocks: [Block]
    }

    let canopies: Canopies
    let leaf: String
    let verges: Slice
    let version: Int
    let survey: Survey
    let vehicles: Fleet<Car>
    let maps: Maps
    let models: [Geometry]
    let trees: [Tree]
    let sites, shapes, heights: Slice
    let blocks, railBeds: [Tile]
    let switchLamps: [SwitchLamp]
    let stationary: Geometry
    let lights: [Light]
    let surfaces: [Finish]
    let banks: [Tile]
    let snow: [Finish]
    let decals: [Decal]
    let textures: [Texture]
}

enum Joint: String, Decodable {
    case body = "Body"
    case grip = "Grip"
    case trackBrake = "Track brake"
    case frontLeft = "Front left"
    case frontRight = "Front right"
    case rearLeft = "Rear left"
    case rearRight = "Rear right"
    case leftLamp = "Left headlight"
    case rightLamp = "Right headlight"
    case steering = "Steering wheel"
    case frontTruck = "Front truck"
    case rearTruck = "Rear truck"
    case frontLeading = "Front truck leading"
    case frontTrailing = "Front truck trailing"
    case rearLeading = "Rear truck leading"
    case rearTrailing = "Rear truck trailing"
    case frontInner = "Front inner bellows"
    case frontLink = "Front link"
    case frontOuter = "Front outer bellows"
    case frontCab = "Front cab"
    case rearInner = "Rear inner bellows"
    case rearLink = "Rear link"
    case rearOuter = "Rear outer bellows"
    case rearCab = "Rear cab"
}

extension Vehicle {
    private static let rigidJoints: Set<Joint> = [
        .body,
        .frontTruck,
        .rearTruck,
        .frontLeading,
        .frontTrailing,
        .rearLeading,
        .rearTrailing,
    ]

    var joints: Set<Joint> {
        switch family {
            case .opel:
                [
                    .body,
                    .frontLeft,
                    .frontRight,
                    .rearLeft,
                    .rearRight,
                    .leftLamp,
                    .rightLamp,
                    .steering,
                ]
            case .muni:
                [.body, .frontCab, .rearCab, .frontTruck, .rearTruck]
            case .gvb15g:
                [
                    .body,
                    .frontInner,
                    .frontLink,
                    .frontOuter,
                    .frontCab,
                    .rearInner,
                    .rearLink,
                    .rearOuter,
                    .rearCab,
                ]
            case .r68: Self.rigidJoints
            case .powell: Self.rigidJoints.union([.grip, .trackBrake])
        }
    }
}

struct Geometry: Decodable {
    struct DoorTravel: Decodable, Hashable {
        let clearance: Float
        let slide: Float
    }

    struct Draw: Decodable {
        let first, count, surface: Int
        let joint: Joint?
        let door: DoorTravel?
        let aspect: SignalLens?
    }

    let data: Slice
    let vertexCount: Int
    let draws: [Draw]

    /// Layout shared with Vertex in Scene.h and encode() in the exporter.
    var indexOffset: Int {
        vertexCount * 28
    }
}

enum SignalLens: String, Decodable {
    case fourthRed = "fourth.red"
    case fourthAmber = "fourth.amber"
    case fourthGreen = "fourth.green"
    case fourthWait = "fourth.wait"
    case rogerRed = "roger.red"
    case rogerAmber = "roger.amber"
    case rogerGreen = "roger.green"
    case rogerWait = "roger.wait"

    func visible(in phase: SignalPhase) -> Bool {
        switch self {
            case .fourthGreen: phase.fourth == .green
            case .fourthAmber: phase.fourth == .amber
            case .fourthRed: phase.fourth == .red
            case .fourthWait: phase.fourth != .green
            case .rogerGreen: phase.roger == .green
            case .rogerAmber: phase.roger == .amber
            case .rogerRed: phase.roger == .red
            case .rogerWait: phase.roger != .green
        }
    }
}

struct Finish: Decodable {
    enum Role: String, Decodable {
        case solid
        case illuminated
        case interior
        case lamplit
        case globe
        case tail
        case lens
        case detail
        case maple
        case spruce
        case walk
        case wood
        case chrome
        case polished
        case alloy
        case black
        case beam
        case paint
        case recess
        case twoTone
        case vinyl
        case seam
        case glass
        case cage
        case gauges
        case amber
        case red
        case white
        case filter
        case tread
        case tyre
        case siding
        case shingles
        case window
        case brick
        case garage
        case concrete
        case chainLink
        case shop
        case limestone
        case asphalt
        case patches
        case rock
        case clover
        case deck
        case water
        case trunk
        case snow
    }

    let role: Role
    let color: SIMD4<Float>
    let metal, roughness, cutout: Float
    let map, normal: String?
    let `repeat`: Bool
}
