import Metal

struct Pipelines {
    let mesh, glass, land, deck, sky, woods, plants, turf: any MTLRenderPipelineState
    let lamps, storm, tread: any MTLRenderPipelineState
    let shadow, cutout, display: any MTLRenderPipelineState
    let depth, readOnlyDepth, shadowDepth: any MTLDepthStencilState

    init(device: any MTLDevice, library: any MTLLibrary) throws {
        func shader(_ name: String) throws -> any MTLFunction {
            guard let function = library.makeFunction(name: name)
            else { throw SceneError.missingShader(name) }
            return function
        }

        func pipeline(
            _ vertex: String,
            _ fragment: String?,
            color: MTLPixelFormat = .rgba16Float,
            depth: MTLPixelFormat = .depth32Float,
            blend: Bool = false,
        ) throws -> any MTLRenderPipelineState {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.label = fragment ?? vertex
            descriptor.vertexFunction = try shader(vertex)
            descriptor.fragmentFunction = try fragment.map(shader)
            descriptor.depthAttachmentPixelFormat = depth
            if color == .rgba16Float {
                descriptor.rasterSampleCount = device.driveSampleCount
                descriptor.isAlphaToCoverageEnabled = device
                    .driveSampleCount > 1 &&
                    (fragment == "meshFragment" || fragment == "plantFragment") && !blend
            }
            let attachment = descriptor.colorAttachments[0]
            attachment?.pixelFormat = color
            if blend {
                attachment?.isBlendingEnabled = true
                attachment?.sourceRGBBlendFactor = fragment == "lampFragment" ? .one : .sourceAlpha
                attachment?
                    .destinationRGBBlendFactor = fragment == "lampFragment" ? .one :
                    .oneMinusSourceAlpha
                attachment?.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            do {
                return try device.makeRenderPipelineState(descriptor: descriptor)
            } catch {
                throw SceneError.graphics(error)
            }
        }

        mesh = try pipeline("meshVertex", "meshFragment")
        glass = try pipeline("meshVertex", "meshFragment", blend: true)
        land = try pipeline("groundVertex", "groundFragment")
        deck = try pipeline("meshVertex", "groundFragment")
        sky = try pipeline("screenVertex", "skyFragment")
        woods = try pipeline("woodlandVertex", "woodlandFragment")
        plants = try pipeline("plantVertex", "plantFragment")
        turf = try pipeline("turfVertex", "bladeFragment")
        lamps = try pipeline("lampVertex", "lampFragment", blend: true)
        storm = try pipeline("stormVertex", "stormFragment", blend: true)
        tread = try pipeline("treadVertex", "treadFragment", blend: true)
        shadow = try pipeline("shadowVertex", nil, color: .invalid)
        cutout = try pipeline("shadowVertex", "shadowCutout", color: .invalid)
        display = try pipeline(
            "screenVertex",
            "displayFragment",
            color: .bgra8Unorm_srgb,
            depth: .invalid,
        )
        func depthState(
            _ compare: MTLCompareFunction,
            write: Bool,
        ) throws -> any MTLDepthStencilState {
            let descriptor = MTLDepthStencilDescriptor()
            descriptor.depthCompareFunction = compare
            descriptor.isDepthWriteEnabled = write
            guard let state = device.makeDepthStencilState(descriptor: descriptor)
            else { throw SceneError.allocation("Depth test") }
            return state
        }
        depth = try depthState(.greaterEqual, write: true)
        readOnlyDepth = try depthState(.greaterEqual, write: false)
        shadowDepth = try depthState(.lessEqual, write: true)
    }
}
