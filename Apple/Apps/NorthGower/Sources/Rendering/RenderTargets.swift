import Metal

extension MTLDevice {
    /// A memoryless resolve keeps four samples in tile memory without
    /// retaining full-size multisample images in the game's working set.
    var driveSampleCount: Int {
        supportsFamily(.apple4) && supportsTextureSampleCount(4) ? 4 : 1
    }

    func renderTexture(
        _ name: String,
        width: Int,
        height: Int,
        format: MTLPixelFormat,
        mipmaps: Bool = false,
        cube: Bool = false,
    ) throws -> any MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: format,
            width: width,
            height: height,
            mipmapped: mipmaps,
        )
        if cube {
            descriptor.textureType = .typeCube
        }
        descriptor.storageMode = .private
        descriptor.usage = [.shaderRead, .renderTarget]
        guard let texture = makeTexture(descriptor: descriptor)
        else { throw SceneError.allocation(name) }
        texture.label = name
        return texture
    }
}

struct RenderTarget {
    let color: any MTLTexture
    private let depth: any MTLTexture
    private let multisampleColor, resolvedDepth: (any MTLTexture)?
    private let preserveDepth: Bool

    var displayDepth: any MTLTexture {
        precondition(preserveDepth)
        return resolvedDepth ?? depth
    }

    init(
        device: any MTLDevice,
        name: String,
        width: Int,
        height: Int,
        preserveDepth: Bool,
        cube: Bool = false,
    ) throws {
        self.preserveDepth = preserveDepth
        color = try device.renderTexture(
            name,
            width: width,
            height: height,
            format: .rgba16Float,
            mipmaps: true,
            cube: cube,
        )

        func samples(_ format: MTLPixelFormat) throws -> any MTLTexture {
            let desc = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: format,
                width: width,
                height: height,
                mipmapped: false,
            )
            desc.textureType = .type2DMultisample
            desc.sampleCount = device.driveSampleCount
            desc.storageMode = .memoryless
            desc.usage = .renderTarget
            guard let result = device.makeTexture(descriptor: desc)
            else { throw SceneError.allocation(name) }
            return result
        }

        func depthTexture() throws -> any MTLTexture {
            try device.renderTexture(
                name + " depth",
                width: width,
                height: height,
                format: .depth32Float,
            )
        }

        // Only the final view samples depth for contact shadows. The mirrors
        // and the six sides of the cube can discard it with the tile.
        if device.driveSampleCount > 1 {
            multisampleColor = try samples(.rgba16Float)
            depth = try samples(.depth32Float)
            resolvedDepth = preserveDepth ? try depthTexture() : nil
        } else {
            multisampleColor = nil
            depth = try depthTexture()
            resolvedDepth = nil
        }
    }

    func descriptor(face: Int = 0) -> MTLRenderPassDescriptor {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = color
        pass.colorAttachments[0].slice = face
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture = depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = preserveDepth ? .store : .dontCare
        if let multisampleColor {
            pass.colorAttachments[0].texture = multisampleColor
            pass.colorAttachments[0].slice = 0
            pass.colorAttachments[0].resolveTexture = color
            pass.colorAttachments[0].resolveSlice = face
            pass.colorAttachments[0].storeAction = .multisampleResolve
        }
        if let resolvedDepth {
            pass.depthAttachment.resolveTexture = resolvedDepth
            pass.depthAttachment.storeAction = .multisampleResolve
        }
        return pass
    }
}

struct FrameTargets {
    let view, road, creek: RenderTarget

    init(device: any MTLDevice, width: Int, height: Int) throws {
        view = try RenderTarget(
            device: device,
            name: "Drive",
            width: width,
            height: height,
            preserveDepth: true,
        )
        road = try RenderTarget(
            device: device,
            name: "Wet road",
            width: max(1, width / 2),
            height: max(1, height / 2),
            preserveDepth: false,
        )
        creek = try RenderTarget(
            device: device,
            name: "Creek",
            width: max(1, width / 3),
            height: max(1, height / 3),
            preserveDepth: false,
        )
    }
}

final class LightTargets {
    let inner, outer: any MTLTexture
    private(set) var probe, nextProbe: RenderTarget
    func publishProbe() {
        swap(&probe, &nextProbe)
    }

    let emptyCube: any MTLTexture

    init(device: any MTLDevice) throws {
        inner = try device.renderTexture(
            "Near shadows",
            width: 1792,
            height: 1792,
            format: .depth32Float,
        )
        outer = try device.renderTexture(
            "Street shadows",
            width: 1536,
            height: 1536,
            format: .depth32Float,
        )
        probe = try RenderTarget(
            device: device,
            name: "Street reflection",
            width: 192,
            height: 192,
            preserveDepth: false,
            cube: true,
        )
        nextProbe = try RenderTarget(
            device: device,
            name: "New reflection",
            width: 192,
            height: 192,
            preserveDepth: false,
            cube: true,
        )
        emptyCube = try device.renderTexture(
            "Probe placeholder",
            width: 1,
            height: 1,
            format: .rgba16Float,
            cube: true,
        )
    }
}

extension MTLCommandBuffer {
    func generateMipmaps(_ texture: any MTLTexture) throws {
        guard let blit = makeBlitCommandEncoder() else { throw SceneError.frameEncoding }
        blit.generateMipmaps(for: texture)
        blit.endEncoding()
    }
}
