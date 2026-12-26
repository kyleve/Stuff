import Foundation
import Metal
import simd

/// The high-resolution mask covers the car and its eight neighbours.
/// Retain overlapping tiles on a crossing. Publish a new texture so an
/// earlier frame can still finish sampling its own set.
struct RoadMask {
    let origin: SIMD2<Int>
    let texture: any MTLTexture
    fileprivate let tiles: [Int: Data]

    static func origin(at position: SIMD2<Float>, maps: SceneCatalog.Maps) -> SIMD2<Int> {
        let half = maps.span / 2
        let row = maps.span / maps.side
        let x = max(0, min(row - 3, Int(position.x + Float(half)) / maps.side - 1))
        let z = max(0, min(row - 3, Int(position.y + Float(half)) / maps.side - 1))
        return SIMD2(x * maps.side - half, z * maps.side - half)
    }

    init(
        device: any MTLDevice,
        archive: Archive,
        maps: SceneCatalog.Maps,
        origin: SIMD2<Int>,
        retaining tiles: [Int: Data],
    ) throws {
        self.origin = origin
        let x = (origin.x + maps.span / 2) / maps.side
        let z = (origin.y + maps.span / 2) / maps.side
        let row = maps.span / maps.side
        let size = maps.resolution
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm,
            width: size,
            height: size,
            mipmapped: false,
        )
        desc.textureType = .type2DArray
        desc.arrayLength = 9
        desc.storageMode = .shared
        desc.usage = .shaderRead
        guard let mask = device.makeTexture(descriptor: desc)
        else { throw SceneError.allocation("Road details") }
        var updated: [Int: Data] = [:]
        for index in 0 ..< 9 {
            let key = (z + index / 3) * row + x + index % 3
            let tile = try tiles[key] ?? archive.read(maps.patches[key], byteCount: size * size * 4)
            try tile.withUnsafeBytes { bytes in
                guard let address = bytes.baseAddress
                else { throw SceneError.invalidImage("Road details") }
                mask.replace(
                    region: MTLRegionMake2D(0, 0, size, size),
                    mipmapLevel: 0,
                    slice: index,
                    withBytes: address,
                    bytesPerRow: size * 4,
                    bytesPerImage: size * size * 4,
                )
            }
            updated[key] = tile
        }
        self.tiles = updated
        texture = mask
    }
}

struct Landscape {
    private let archive: Archive
    private let layout: SceneCatalog.Maps
    private(set) var mask: RoadMask
    let paintRow: Float
    let heights, skyline, vertices, indices: any MTLBuffer
    let maps: [any MTLTexture]

    init(
        files: SceneFiles,
        map: DrivingMap,
        textures: SceneTextures,
        device: any MTLDevice,
    ) throws {
        let source = files.catalog.maps
        paintRow = Float(source.paintRow)
        archive = files.terrain
        layout = source
        mask = try RoadMask(
            device: device,
            archive: archive,
            maps: layout,
            origin: RoadMask.origin(at: map.survey.home.position, maps: layout),
            retaining: [:],
        )
        heights = try device.buffer(map.elevation.heights)
        guard files.catalog.heights.size == 576 * 576 else { throw SceneError.invalidCatalog }
        skyline = try files.terrain.buffer(files.catalog.heights, device: device)
        let grid = Self.lattice()
        vertices = try device.buffer(grid.vertices)
        indices = try device.buffer(grid.indices)

        func image(
            _ slice: Slice,
            name: String,
            width: Int,
            height: Int,
            format: MTLPixelFormat,
        ) throws -> any MTLTexture {
            let stride = format == .rgba32Float ? 16 : 4
            let data = try files.terrain.read(slice, byteCount: width * height * stride)
            return try SceneTextures.upload(
                device,
                name: name,
                bytes: data,
                width: width,
                height: height,
                format: format,
                mipmaps: false,
            )
        }
        // Bound consecutively starting at the region argument in Ground.h.
        maps = try [
            image(source.region, name: "Region", width: 2048, height: 2048, format: .rgba8Unorm),
            image(source.fields, name: "Fields", width: 2048, height: 2048, format: .rgba8Unorm),
            image(
                source.lanes,
                name: "Lanes",
                width: source.span / 2,
                height: source.span / 2,
                format: .rg16Uint,
            ),
            image(
                source.records,
                name: "Paint",
                width: source.columns,
                height: source.records.size / (16 * source.columns),
                format: .rgba32Float,
            ),
            textures.named("patches"),
            textures.named("relief"),
            textures.named("wear"),
            textures.named("gravel"),
            textures.named("lawn"),
            textures.named("lawnNormal"),
            textures.named("daylight"),
            textures.named("yards"),
        ]
    }

    mutating func update(device: any MTLDevice, at position: SIMD2<Float>) throws {
        let origin = RoadMask.origin(at: position, maps: layout)
        guard mask.origin != origin else { return }
        mask = try RoadMask(
            device: device,
            archive: archive,
            maps: layout,
            origin: origin,
            retaining: mask.tiles,
        )
    }

    /// A single continuous lattice follows the car. One metre near the
    /// wheels, progressively coarser out to the distant horizon. The same
    /// diagonal as Elevation.earth prevents gaps under a sloping tyre.
    private static func lattice() -> (vertices: [SIMD2<Int32>], indices: [UInt32]) {
        var east: [Int32] = [0]
        for (end, step) in [
            (48, 1),
            (96, 2),
            (160, 4),
            (288, 8),
            (480, 16),
            (672, 32),
            (1184, 64),
            (1952, 128),
        ] {
            let start = Int(east.last ?? 0)
            for x in stride(from: start + step, through: end, by: step) {
                east.append(Int32(x))
            }
        }
        let axis = east.dropFirst().reversed().map { -$0 } + east
        var points: [SIMD2<Int32>] = []
        var indices: [UInt32] = []
        let width = UInt32(axis.count)
        for (z, south) in axis.enumerated() {
            for (x, right) in axis.enumerated() {
                let index = UInt32(points.count)
                points.append(SIMD2(right, south))
                if x > 0, z > 0 {
                    indices += [
                        index - width - 1,
                        index - 1,
                        index - width,
                        index - 1,
                        index,
                        index - width,
                    ]
                }
            }
        }
        return (points, indices)
    }
}
