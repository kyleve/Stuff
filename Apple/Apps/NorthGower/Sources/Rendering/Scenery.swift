import Metal
import simd

struct InstancedMesh {
    let mesh: Mesh
    let instances: any MTLBuffer
    let count: Int
    let bounds: GroveBounds?
}

struct BuildingBlock {
    let center: SIMD2<Float>
    let mesh: Mesh
    let distant: Bool
}

/// Keep the distant silhouettes, then promote only the blocks inside
/// each layer's own drawing distance. An active command buffer retains
/// its old meshes until the GPU has finished with them.
private struct Tiles {
    let file: Archive
    let source: [SceneCatalog.Tile]
    let surfaceCount: Int
    private var resident: [Int: Mesh] = [:]
    private(set) var visible: [BuildingBlock] = []

    init(file: Archive, source: [SceneCatalog.Tile], surfaceCount: Int) {
        self.file = file
        self.source = source
        self.surfaceCount = surfaceCount
    }

    mutating func update(device: any MTLDevice, around point: SIMD2<Float>, enabled: Bool) throws {
        var loaded: [Int: Mesh] = [:]
        visible.removeAll(keepingCapacity: true)
        if enabled {
            for block in source {
                let center = SIMD2(block.x, block.z)
                let d = simd_distance(point, center)
                guard d < 1120 else { continue }
                let distant = d >= block.radius
                guard let geometry = distant ? block.distant : block.mesh else { continue }
                let key = geometry.data.offset
                let mesh = try resident[key] ?? Mesh(
                    geometry,
                    file: file,
                    surfaceCount: surfaceCount,
                    device: device,
                )
                loaded[key] = mesh
                visible.append(BuildingBlock(center: center, mesh: mesh, distant: distant))
            }
        }
        resident = loaded
    }
}

private struct Forest {
    private typealias Part = SceneCatalog.Canopies.Block.Group.Part

    private let file: Archive
    private let source: SceneCatalog.Canopies
    private let trees: [Tree]
    private let models, bareModels: [Mesh]
    private let templates: [Part: Mesh]
    private let twigs: Mesh
    private var active: [Int: InstancedMesh] = [:]
    private(set) var visible: [InstancedMesh] = []

    init(files: SceneFiles, device: any MTLDevice) throws {
        func mesh(_ geometry: Geometry) throws -> Mesh {
            try Mesh(
                geometry,
                file: files.village,
                surfaceCount: files.catalog.surfaces.count,
                device: device,
            )
        }
        file = files.groves
        source = files.catalog.canopies
        trees = files.catalog.trees
        models = try files.catalog.models.map(mesh)
        // Winter strips the broadleaf cards from distant trees, including
        // their shadows. Yard shrubs using this texture still take snow.
        bareModels = models.map { model in
            var bare = model
            bare.draws.removeAll { files.catalog.surfaces[$0.surface].role == .maple }
            return bare
        }
        templates = try [
            .trunks: mesh(source.templates.trunks),
            .limbs: mesh(source.templates.limbs),
            .leaves: mesh(source.templates.leaves),
            .needles: mesh(source.templates.needles),
        ]
        twigs = try mesh(source.templates.twigs)
    }

    mutating func update(device: any MTLDevice, around point: SIMD2<Float>, winter: Bool) throws {
        var instances: [Int: InstancedMesh] = [:]
        var covered: Set<Int> = []
        visible.removeAll(keepingCapacity: true)
        for (index, block) in source.blocks.enumerated() {
            guard simd_distance(point, SIMD2(block.x, block.z)) < 168 else { continue }
            covered.insert(index)
            for group in block.groups {
                let key = group.data.offset
                guard let model = templates[group.name] else { throw SceneError.invalidCatalog }
                let mesh = winter && group.name == .leaves ? twigs : model
                if let batch = active[key], batch.mesh.buffer === mesh.buffer {
                    instances[key] = batch
                    visible.append(batch)
                    continue
                }
                let buffer = try active[key]?.instances ?? file.buffer(group.data, device: device)
                let stride = MemoryLayout<NGInstance>.stride
                guard buffer.length.isMultiple(of: stride) else {
                    throw SceneError.invalidGeometry(file.name, offset: key)
                }
                let batch = InstancedMesh(
                    mesh: mesh,
                    instances: buffer,
                    count: buffer.length / stride,
                    bounds: GroveBounds(template: mesh, instances: buffer),
                )
                instances[key] = batch
                visible.append(batch)
            }
        }
        active = instances
        var batches = Array(repeating: [NGInstance](), count: models.count)
        for tree in trees {
            let distance = simd_distance(tree.center.ground, point)
            if distance >= 335 {
                continue
            }
            if let grove = tree.grove, covered.contains(grove) {
                continue
            }
            let index = tree.seed + (distance < 93 ? 0 : models.count / 2)
            let transform = simd_float4x4(columns: (
                SIMD4(tree.axes.x, 0, tree.axes.y, 0),
                SIMD4(0, tree.height, 0, 0),
                SIMD4(tree.axes.z, 0, tree.axes.w, 0),
                SIMD4(tree.center, 1),
            ))
            batches[index].append(NGInstance(transform: transform, tint: SIMD4(tree.tint, 1)))
        }
        for (index, batch) in batches.enumerated() where !batch.isEmpty {
            let buffer = try device.buffer(batch)
            visible.append(InstancedMesh(
                mesh: winter ? bareModels[index] : models[index],
                instances: buffer,
                count: batch.count,
                bounds: nil,
            ))
        }
    }
}

struct VehicleMesh {
    let detail, shadow: Mesh
    let joints: [SceneCatalog.Car.Pivot]
}

final class Scenery {
    private var village: Tiles
    private var railBeds: Tiles
    private var onRails = false
    private var ploughBanks: Tiles
    private var forest: Forest
    private var last: SIMD2<Float>?
    private var season: Season?
    private(set) var vegetation: Vegetation
    let textures: SceneTextures
    private(set) var landscape: Landscape
    let surfaces, snow: [Surface]
    let vehicles: Fleet<VehicleMesh>
    let stationary: Mesh
    let switchLamps: [Int: Mesh]
    let lights: [SceneCatalog.Light]
    let sites, shapes: any MTLBuffer
    let sky, radiance, woodland: any MTLTexture

    var blocks: [BuildingBlock] {
        village.visible
    }

    var rails: [BuildingBlock] {
        railBeds.visible
    }

    var banks: [BuildingBlock] {
        ploughBanks.visible
    }

    var trees: [InstancedMesh] {
        forest.visible
    }

    init(
        files: SceneFiles,
        map: DrivingMap,
        device: any MTLDevice,
        progress: LoadingProgress,
    ) async throws {
        let images = try await SceneTextures(files: files, device: device, progress: progress)
        textures = images
        sky = try images.named("sky")
        radiance = try images.named("radiance")
        woodland = try images.named("woodland")
        try await progress(.landscape)
        let catalog = files.catalog
        landscape = try Landscape(files: files, map: map, textures: images, device: device)
        surfaces = try catalog.surfaces.map { try Surface(finish: $0, textures: images) }
        snow = try catalog.snow.map { try Surface(finish: $0, textures: images) }
        sites = try files.terrain.buffer(catalog.sites, device: device)
        shapes = try files.terrain.buffer(catalog.shapes, device: device)
        vegetation = try Vegetation(files: files, textures: images)
        forest = try Forest(files: files, device: device)
        village = Tiles(file: files.village, source: catalog.blocks, surfaceCount: surfaces.count)
        railBeds = Tiles(
            file: files.village,
            source: catalog.railBeds,
            surfaceCount: surfaces.count,
        )
        ploughBanks = Tiles(file: files.winter, source: catalog.banks, surfaceCount: snow.count)

        try await progress(.vehicle)
        func mesh(_ geometry: Geometry) throws -> Mesh {
            try Mesh(
                geometry,
                file: files.village,
                surfaceCount: catalog.surfaces.count,
                device: device,
            )
        }
        vehicles = try catalog.vehicles.map { car in
            try VehicleMesh(detail: mesh(car.mesh), shadow: mesh(car.shadow), joints: car.joints)
        }
        switchLamps = try Dictionary(uniqueKeysWithValues: catalog.switchLamps.map {
            try ($0.line, mesh($0.mesh))
        })
        lights = catalog.lights
        stationary = try mesh(catalog.stationary)
        try update(
            device: device,
            around: map.survey.home.position,
            season: .summer,
            onRails: false,
        )
    }

    func update(
        device: any MTLDevice,
        around point: SIMD2<Float>,
        season: Season,
        onRails: Bool,
    ) throws {
        try landscape.update(device: device, at: point)
        if let last, self.season == season, self.onRails == onRails,
           simd_distance(last, point) < 10
        {
            return
        }
        let winter = season == .winter
        try vegetation.update(device: device, around: point, season: season)
        try village.update(device: device, around: point, enabled: true)
        try railBeds.update(device: device, around: point, enabled: onRails)
        try ploughBanks.update(device: device, around: point, enabled: winter)
        try forest.update(device: device, around: point, winter: winter)
        self.onRails = onRails
        self.season = season
        last = point
    }
}
