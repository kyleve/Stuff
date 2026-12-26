import Metal
import simd

/// Keep the original crop runs and surveyed verge sites. The GPU lays
/// the individual leaf cards along each run, avoiding a village-sized
/// buffer of nearly identical stalks.
struct Vegetation {
    private struct Row {
        let x, z, dx, dz, length, corn: Float
    }

    struct Patch {
        let instances: any MTLBuffer
        let count: Int
        let vertices: Int
        let texture: any MTLTexture
    }

    private let regions: [SIMD2<Int32>: [NGPlant]]
    private let trees: [Tree]
    private let textures: [any MTLTexture]
    private(set) var visible: [Patch] = []

    init(files: SceneFiles, textures: SceneTextures) throws {
        let catalog = files.catalog
        self.textures = try ["maize", "soy", "clover", "reeds", "reeds", catalog.leaf]
            .map(textures.named)
        trees = catalog.trees.filter { $0.seed < 5 }
        var sites: [SIMD2<Int32>: [NGPlant]] = [:]
        func add(_ point: SIMD2<Float>, direction: SIMD2<Float>, length: Float, kind: Int) {
            let key = SIMD2<Int32>(floor(point / 64))
            let position = SIMD4(point.x, point.y, direction.x, direction.y)
            let plant = NGPlant(root: position, attributes: SIMD4(length, Float(kind), 0, 0))
            sites[key, default: []].append(plant)
        }
        let crops = catalog.maps.rows
        let rows = try files.terrain.read(crops, byteCount: crops.size)
        rows.withUnsafeBytes { bytes in
            for row in bytes.bindMemory(to: Row.self) {
                add(
                    SIMD2(row.x, row.z),
                    direction: SIMD2(row.dx, row.dz),
                    length: row.length,
                    kind: row.corn > 0 ? 0 : 1,
                )
            }
        }
        let roots = try files.terrain.read(catalog.verges, byteCount: catalog.verges.size)
        try roots.withUnsafeBytes { bytes in
            for p in bytes.bindMemory(to: SIMD4<Float>.self) {
                guard p.w >= 0, p.w <= 2 else { throw SceneError.invalidCatalog }
                add(
                    SIMD2(p.x, p.y),
                    direction: p.z.offset(right: 0, forward: 1),
                    length: 0,
                    kind: 2 + Int(p.w),
                )
            }
        }
        regions = sites
    }

    mutating func update(device: any MTLDevice, around point: SIMD2<Float>, season: Season) throws {
        visible.removeAll(keepingCapacity: true)
        let range: Float
        let fallenLeaves: Int
        switch season {
            case .spring:
                range = 154
                fallenLeaves = 0
            case .summer:
                range = 240
                fallenLeaves = 22
            case .autumn:
                range = 154
                fallenLeaves = 148
            case .winter: return
        }
        let center = SIMD2<Int32>(floor(point / 64))
        var sets = Array(repeating: [NGPlant](), count: textures.count)
        for x in center.x - 4 ... center.x + 4 {
            for z in center.y - 4 ... center.y + 4 {
                guard let region = regions[SIMD2(x, z)] else { continue }
                for plant in region {
                    let kind = Int(plant.attributes.y)
                    let distance = simd_distance(point, SIMD2(plant.root.x, plant.root.y))
                    if distance <= (kind < 2 ? range : 125) {
                        sets[kind].append(plant)
                    }
                }
            }
        }
        if fallenLeaves > 0 {
            for tree in trees where simd_distance(tree.center.ground, point) < 86 {
                sets[5].append(NGPlant(
                    root: SIMD4(tree.center.x, tree.center.z, 0, 0),
                    attributes: SIMD4(tree.radius, 5, 0, 0),
                ))
            }
        }

        // Each 84 m run needs at most 21 corn or 27 soy sections.
        let sections = [21, 27, 9, 12, 4, fallenLeaves]
        for (kind, plants) in sets.enumerated() where !plants.isEmpty {
            let buffer = try device.buffer(plants)
            visible.append(Patch(
                instances: buffer,
                count: plants.count,
                vertices: 6 * sections[kind],
                texture: textures[kind],
            ))
        }
    }
}
