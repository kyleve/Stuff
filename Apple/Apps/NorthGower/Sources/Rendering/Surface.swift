import Metal

struct Surface {
    let diffuse, normal: any MTLTexture
    let material: NGMaterial

    init(finish: Finish, textures: SceneTextures) throws {
        diffuse = try finish.map.map(textures.named) ?? textures.white
        normal = try finish.normal.map(textures.named) ?? textures.neutral
        material = NGMaterial(
            color: finish.color,
            finish: SIMD4(finish.roughness, finish.metal, finish.cutout, finish.repeat ? 1 : 0),
            kind: finish.role.shader,
            hasNormal: finish.normal == nil ? 0 : 1,
            isCar: 0,
        )
    }
}

extension Finish.Role {
    var shader: UInt32 {
        switch self {
            case .alloy, .chrome, .polished: NG_METAL
            case .paint, .twoTone: NG_PAINT
            case .glass: NG_GLASS
            case .beam: NG_BEAM
            case .red: NG_BRAKE
            case .tail: NG_TAIL
            case .illuminated: NG_ILLUMINATED
            case .interior: NG_INTERIOR
            case .lamplit: NG_LAMPLIT
            case .globe: NG_GLOBE
            case .gauges: NG_DIAL
            case .maple: NG_MAPLE
            case .spruce: NG_SPRUCE
            case .trunk: NG_TRUNK
            case .window, .shop: NG_WINDOW
            case .lens: NG_LENS
            case .walk: NG_SIGN
            case .deck: NG_DECK
            case .water: NG_WATER
            case .snow: NG_SNOW
            case .clover: NG_GRASS
            case .solid, .detail, .wood, .black, .recess, .vinyl, .seam, .cage,
                 .amber, .white, .filter, .tread, .tyre, .siding, .shingles, .brick,
                 .garage, .concrete, .chainLink, .limestone, .asphalt, .patches, .rock: NG_SOLID
        }
    }
}

struct Mesh {
    let buffer: any MTLBuffer
    let indexOffset: Int
    var draws: [Geometry.Draw]

    init(_ geometry: Geometry, file: Archive, surfaceCount: Int, device: any MTLDevice) throws {
        // Validate ranges before the GPU follows them. One shared buffer
        // owns vertices followed by indices, which are relative to vertex 0.
        let bytes = geometry.data.size
        guard geometry.vertexCount > 0, geometry.vertexCount <= bytes / 28 else {
            throw SceneError.invalidGeometry(file.name, offset: geometry.data.offset)
        }
        let indices = (bytes - geometry.indexOffset) / 4
        guard geometry.draws.allSatisfy({ draw in
            draw.first >= 0 && draw.count >= 0 && draw.count.isMultiple(of: 3) &&
                draw.first <= indices - draw.count && (0 ..< surfaceCount).contains(draw.surface)
        }) else { throw SceneError.invalidGeometry(file.name, offset: geometry.data.offset) }

        buffer = try file.buffer(geometry.data, device: device)
        indexOffset = geometry.indexOffset
        draws = geometry.draws
    }
}
