import Accelerate
import CoreGraphics
import Foundation
import ImageIO
import Metal

enum LoadingStage: Equatable {
    case survey
    case textures(loaded: Int, total: Int)
    case landscape
    case vehicle
    case lighting
    case firstFrame

    var fraction: Double {
        switch self {
            case .survey: 0.02
            case let .textures(loaded, total): 0.12 + 0.53 * Double(loaded) / Double(max(total, 1))
            case .landscape: 0.68
            case .vehicle: 0.78
            case .lighting: 0.87
            case .firstFrame: 0.96
        }
    }
}

typealias LoadingProgress = @MainActor @Sendable (LoadingStage) throws -> Void

/// WebP is decoded by ImageIO. Packed light maps and normals are sampled
/// as data, while albedo maps use hardware sRGB conversion.
struct SceneTextures {
    private let textures: [String: any MTLTexture]
    let white: any MTLTexture
    let neutral: any MTLTexture

    init(files: SceneFiles, device: any MTLDevice, progress: LoadingProgress) async throws {
        var images: [String: any MTLTexture] = [:]
        let catalog = files.catalog
        for (index, source) in catalog.textures.enumerated() {
            try Task.checkCancellation()
            try await progress(.textures(loaded: index, total: catalog.textures.count))
            images[source.name] = try autoreleasepool {
                let url = files.folder.appending(path: source.name + ".webp")
                return try Self.load(device, url: url, image: source)
            }
        }
        try await progress(.textures(loaded: catalog.textures.count, total: catalog.textures.count))
        for decal in catalog.decals {
            try Task.checkCancellation()
            let pixels = try files.terrain.read(
                decal.data,
                byteCount: decal.width * decal.height * 4,
            )
            images[decal.name] = try Self.upload(
                device,
                name: decal.name,
                bytes: pixels,
                width: decal.width,
                height: decal.height,
                format: .rgba8Unorm_srgb,
                mipmaps: true,
            )
        }
        white = try Self.upload(
            device,
            name: "White",
            bytes: Data([255, 255, 255, 255]),
            width: 1,
            height: 1,
            format: .rgba8Unorm,
            mipmaps: false,
        )
        neutral = try Self.upload(
            device,
            name: "Normal",
            bytes: Data([128, 128, 255, 255]),
            width: 1,
            height: 1,
            format: .rgba8Unorm,
            mipmaps: false,
        )
        textures = images
    }

    /// Queue this work with the first visible frame. Preparing files while the
    /// app is suspended must not itself submit work to the GPU.
    func generateMipmaps(in command: any MTLCommandBuffer) throws {
        guard let blit = command.makeBlitCommandEncoder() else { throw SceneError.frameEncoding }
        for texture in textures.values where texture.mipmapLevelCount > 1 {
            blit.generateMipmaps(for: texture)
        }
        blit.endEncoding()
    }

    func named(_ name: String) throws -> any MTLTexture {
        guard let texture = textures[name] else { throw SceneError.missingSurface(name) }
        return texture
    }

    private static func load(
        _ device: any MTLDevice,
        url: URL,
        image: SceneCatalog.Texture,
    ) throws -> any MTLTexture {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
        else {
            throw SceneError.invalidImage(image.name)
        }
        let width = cg.width
        let height = cg.height
        var pixels = Data(count: width * height * 4)
        try pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 4 * width,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
            ) else { throw SceneError.invalidImage(image.name) }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
            // In the yard atlas alpha stores pavement brightness, independent
            // of the vegetation channels. Undo Quartz premultiplication for it
            // and for the coloured edges of foliage cutouts.
            if cg.alphaInfo != .none, cg.alphaInfo != .noneSkipLast,
               cg.alphaInfo != .noneSkipFirst
            {
                var data = vImage_Buffer(
                    data: buffer.baseAddress,
                    height: vImagePixelCount(height),
                    width: vImagePixelCount(width),
                    rowBytes: width * 4,
                )
                var result = data
                guard vImageUnpremultiplyData_RGBA8888(
                    &data,
                    &result,
                    vImage_Flags(kvImageNoFlags),
                ) == kvImageNoError else {
                    throw SceneError.invalidImage(image.name)
                }
            }
        }
        return try upload(
            device,
            name: image.name,
            bytes: pixels,
            width: width,
            height: height,
            format: image.srgb ? .rgba8Unorm_srgb : .rgba8Unorm,
            mipmaps: image.name != "radiance",
        )
    }

    static func upload(
        _ device: any MTLDevice,
        name: String,
        bytes: Data,
        width: Int,
        height: Int,
        format: MTLPixelFormat,
        mipmaps: Bool,
    ) throws -> any MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: format,
            width: width,
            height: height,
            mipmapped: mipmaps,
        )
        descriptor.usage = .shaderRead
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor)
        else { throw SceneError.allocation(name) }
        texture.label = name
        let region = MTLRegionMake2D(0, 0, width, height)
        try bytes.withUnsafeBytes { buffer in
            guard let base = buffer.baseAddress else { throw SceneError.invalidImage(name) }
            texture.replace(
                region: region,
                mipmapLevel: 0,
                withBytes: base,
                bytesPerRow: bytes.count / height,
            )
        }
        return texture
    }
}

extension Archive {
    func buffer(_ slice: Slice, device: any MTLDevice) throws -> any MTLBuffer {
        guard slice.size > 0, slice.size <= 64 * 1024 * 1024,
              let buffer = device.makeBuffer(length: slice.size, options: .storageModeShared)
        else {
            throw SceneError.allocation(name)
        }
        try read(
            slice,
            into: UnsafeMutableRawBufferPointer(start: buffer.contents(), count: slice.size),
        )
        return buffer
    }
}

extension MTLDevice {
    func buffer<Element: BitwiseCopyable>(_ elements: [Element]) throws -> any MTLBuffer {
        try elements.withUnsafeBytes { bytes in
            guard let address = bytes.baseAddress, !bytes.isEmpty,
                  let buffer = makeBuffer(
                      bytes: address,
                      length: bytes.count,
                      options: .storageModeShared,
                  )
            else {
                throw SceneError.allocation(String(describing: Element.self))
            }
            return buffer
        }
    }
}
