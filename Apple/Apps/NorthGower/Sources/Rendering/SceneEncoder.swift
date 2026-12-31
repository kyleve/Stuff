import Metal
import simd

/// One immutable set of poses and light states for all passes of a
/// frame. A traffic signal cannot switch between its image and reflection.
struct SceneEncoder {
    let command: any MTLCommandBuffer
    let pipelines: Pipelines
    let scenery: Scenery
    let targets: FrameTargets
    let shadows: LightTargets
    let lighting: Lighting
    let vehicle: VehicleMesh
    let transforms: [Joint: simd_float4x4]
    let doors: PassengerDoors.Motion
    let signal: SignalPhase
    let tracks: [simd_float4x4]
    let litCurve: Int?
    let device: any MTLDevice

    enum Pass {
        case shadow
        case probe
        case mirror
        case view
        case glass
    }

    func depth(_ target: any MTLTexture, frame: NGFrame, matrix: simd_float4x4) throws {
        let descriptor = MTLRenderPassDescriptor()
        descriptor.depthAttachment.texture = target
        descriptor.depthAttachment.loadAction = .clear
        descriptor.depthAttachment.storeAction = .store
        guard let encoder = command.makeRenderCommandEncoder(descriptor: descriptor)
        else { throw SceneError.frameEncoding }
        encoder.label = target.label
        var uniforms = frame
        uniforms.projection = matrix
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<NGFrame>.stride, index: 2)
        encoder.setDepthStencilState(pipelines.shadowDepth)
        encoder.setDepthBias(0.000014, slopeScale: 1.15, clamp: 0.003)
        objects(encoder, frame: uniforms, pass: .shadow)
        encoder.endEncoding()
    }

    func color(_ target: RenderTarget, frame: NGFrame, pass: Pass, face: Int = 0) throws {
        guard let encoder = command
            .makeRenderCommandEncoder(descriptor: target.descriptor(face: face))
        else {
            throw SceneError.frameEncoding
        }
        defer { encoder.endEncoding() }
        encoder.label = target.color.label
        var uniforms = frame
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<NGFrame>.stride, index: 2)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<NGFrame>.stride, index: 0)
        var lamps = lighting.lamps
        if lamps.isEmpty {
            lamps.append(NGLamp())
        }
        lamps.withUnsafeBytes { bytes in
            if let address = bytes.baseAddress {
                encoder.setFragmentBytes(address, length: bytes.count, index: 2)
                encoder.setVertexBytes(address, length: bytes.count, index: 5)
            }
        }
        encoder.setFragmentTexture(scenery.radiance, index: 2)
        encoder.setFragmentTexture(shadows.inner, index: 3)
        encoder.setFragmentTexture(shadows.outer, index: 4)
        encoder.setFragmentTexture(scenery.sky, index: 5)
        // The reflection pass writes nextProbe. The completed cube stays
        // available for sampling until all six new faces are ready.
        encoder.setFragmentTexture(shadows.probe.color, index: 6)
        encoder.setFragmentTexture(
            pass == .view ? targets.road.color : scenery.textures.white,
            index: 7,
        )
        encoder.setFragmentTexture(
            pass == .view ? targets.creek.color : scenery.textures.white,
            index: 8,
        )
        encoder.setFragmentTextures(scenery.landscape.maps, range: 9 ..< 21)
        encoder.setFragmentTexture(scenery.landscape.mask.texture, index: 21)
        encoder.setDepthStencilState(pipelines.depth)
        if pass != .mirror || frame.pass.x < frame.focus.y - 0.5 {
            ground(encoder)
        }
        objects(encoder, frame: frame, pass: pass)
        if pass == .view || pass == .mirror {
            for patch in scenery.vegetation.visible {
                encoder.setRenderPipelineState(pipelines.plants)
                encoder.setFragmentTexture(patch.texture, index: 0)
                encoder.setVertexBuffer(patch.instances, offset: 0, index: 0)
                encoder.setVertexBuffer(scenery.landscape.heights, offset: 0, index: 3)
                encoder.drawPrimitives(
                    type: .triangle,
                    vertexStart: 0,
                    vertexCount: patch.vertices,
                    instanceCount: patch.count,
                )
            }
        }
        if pass == .view, frame.season.z == 0 {
            encoder.setRenderPipelineState(pipelines.turf)
            encoder.setVertexTexture(scenery.landscape.mask.texture, index: 0)
            encoder.setVertexBuffer(scenery.landscape.heights, offset: 0, index: 3)
            encoder.drawPrimitives(
                type: .triangle,
                vertexStart: 0,
                vertexCount: 3 * 50,
                instanceCount: 40 * 40,
            )
        }
        if pass != .probe {
            encoder.setRenderPipelineState(pipelines.woods)
            encoder.setFragmentTexture(scenery.woodland, index: 0)
            encoder.setVertexBuffer(scenery.sites, offset: 0, index: 0)
            encoder.setVertexBuffer(scenery.shapes, offset: 0, index: 1)
            encoder.drawPrimitives(
                type: .triangle,
                vertexStart: 0,
                vertexCount: 6,
                instanceCount: scenery.sites.length / 16,
            )
        }
        encoder.setDepthStencilState(pipelines.readOnlyDepth)
        encoder.setRenderPipelineState(pipelines.sky)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        if pass == .view, !tracks.isEmpty {
            let buffer = try device.buffer(tracks)
            encoder.setVertexBuffer(buffer, offset: 0, index: 0)
            encoder.setRenderPipelineState(pipelines.tread)
            encoder.drawPrimitives(
                type: .triangle,
                vertexStart: 0,
                vertexCount: 12,
                instanceCount: tracks.count / 2,
            )
        }
        if pass != .probe {
            draw(vehicle.detail, encoder, pass: .glass)
            encoder.setRenderPipelineState(pipelines.lamps)
            encoder.drawPrimitives(
                type: .triangle,
                vertexStart: 0,
                vertexCount: 6,
                instanceCount: lighting.lamps.count + 4,
            )
        }
        if pass == .view, frame.weather.x > 0 || frame.weather.w > 0 {
            let drops = frame.weather.z > 0 ? 11500 : frame.weather.w > 0 ? 7200 : 0
            encoder.setRenderPipelineState(pipelines.storm)
            encoder.drawPrimitives(
                type: .triangle,
                vertexStart: 0,
                vertexCount: 6,
                instanceCount: Int(NG_SPRAY_COUNT) + drops,
            )
        }
    }

    private func ground(_ encoder: any MTLRenderCommandEncoder) {
        let land = scenery.landscape
        var material = NGMaterial()
        encoder.setFragmentBytes(&material, length: MemoryLayout<NGMaterial>.stride, index: 1)
        encoder.setRenderPipelineState(pipelines.land)
        encoder.setVertexBuffer(land.vertices, offset: 0, index: 0)
        encoder.setVertexBuffer(land.heights, offset: 0, index: 3)
        encoder.setVertexBuffer(land.skyline, offset: 0, index: 4)
        encoder.drawIndexedPrimitives(
            type: .triangle,
            indexCount: land.indices.length / 4,
            indexType: .uint32,
            indexBuffer: land.indices,
            indexBufferOffset: 0,
        )
    }

    private func objects(_ encoder: any MTLRenderCommandEncoder, frame: NGFrame, pass: Pass) {
        if pass != .probe {
            draw(pass == .shadow ? vehicle.shadow : vehicle.detail, encoder, pass: pass)
        }
        let position = SIMD2(frame.focus.x, frame.focus.z)
        let range: Float = switch pass {
            case .shadow: 158
            case .probe: 205
            case .mirror: 330
            case .view, .glass: 1200
        }

        var identity = NGInstance(transform: matrix_identity_float4x4, tint: SIMD4(repeating: 1))
        encoder.setVertexBytes(&identity, length: MemoryLayout<NGInstance>.stride, index: 1)
        draw(scenery.stationary, encoder, pass: pass)
        for block in scenery.blocks {
            if simd_distance_squared(block.center, position) > range * range {
                continue
            }
            if pass == .shadow, block.distant {
                continue
            }
            draw(block.mesh, encoder, pass: pass)
        }
        if pass == .view {
            for block in scenery.rails {
                draw(block.mesh, encoder, pass: pass)
            }
            if let litCurve, let markers = scenery.switchLamps[litCurve] {
                draw(markers, encoder, pass: pass)
            }
        }
        for bank in scenery.banks {
            draw(bank.mesh, encoder, pass: pass, snow: true)
        }
        for batch in scenery.trees {
            if let bounds = batch.bounds, !bounds.visible(in: frame.projection) {
                continue
            }
            encoder.setVertexBuffer(batch.instances, offset: 0, index: 1)
            draw(batch.mesh, encoder, pass: pass, instances: batch.count)
        }
    }

    private func draw(
        _ mesh: Mesh,
        _ encoder: any MTLRenderCommandEncoder,
        pass: Pass,
        instances: Int = 1,
        snow: Bool = false,
    ) {
        encoder.setVertexBuffer(mesh.buffer, offset: 0, index: 0)
        for draw in mesh.draws {
            if let aspect = draw.aspect, !aspect.visible(in: signal) {
                continue
            }
            let surface = snow ? scenery.snow[draw.surface] : scenery.surfaces[draw.surface]
            var material = surface.material
            let kind = material.kind
            if (kind == NG_GLASS) != (pass == .glass) {
                continue
            }
            if kind == NG_WATER, pass != .view {
                continue
            }
            if let joint = draw.joint, var pose = transforms[joint] {
                // Displace the closed mesh in its own car section before
                // that section turns. Glass and shadows use the same pose.
                if let travel = draw.door {
                    pose = pose * .translation([
                        doors.clearance * travel.clearance,
                        0,
                        doors.slide * travel.slide,
                    ])
                }
                var instance = NGInstance(transform: pose, tint: SIMD4(repeating: 1))
                encoder.setVertexBytes(&instance, length: MemoryLayout<NGInstance>.stride, index: 1)
                material.isCar = 1
            }

            if pass == .shadow {
                if kind == NG_SIGN || kind == NG_LENS {
                    continue
                }
                if material.finish.z > 0 {
                    encoder.setRenderPipelineState(pipelines.cutout)
                    encoder.setFragmentTexture(surface.diffuse, index: 0)
                    encoder.setFragmentBytes(
                        &material,
                        length: MemoryLayout<NGMaterial>.stride,
                        index: 1,
                    )
                } else {
                    encoder.setRenderPipelineState(pipelines.shadow)
                }
            } else {
                if kind == NG_DECK {
                    encoder.setRenderPipelineState(pipelines.deck)
                } else {
                    encoder
                        .setRenderPipelineState(pass == .glass ? pipelines.glass : pipelines.mesh)
                }
                encoder.setFragmentTexture(surface.diffuse, index: 0)
                encoder.setFragmentTexture(surface.normal, index: 1)
                encoder.setFragmentBytes(
                    &material,
                    length: MemoryLayout<NGMaterial>.stride,
                    index: 1,
                )
            }
            encoder.drawIndexedPrimitives(
                type: .triangle,
                indexCount: draw.count,
                indexType: .uint32,
                indexBuffer: mesh.buffer,
                indexBufferOffset: mesh.indexOffset + draw.first * 4,
                instanceCount: instances,
            )
        }
    }

    func display(_ drawable: any MTLTexture, frame: NGFrame) throws {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = command.makeRenderCommandEncoder(descriptor: pass)
        else { throw SceneError.frameEncoding }
        encoder.label = "Display"
        var uniforms = frame
        encoder.setRenderPipelineState(pipelines.display)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<NGFrame>.stride, index: 0)
        encoder.setFragmentTexture(targets.view.color, index: 0)
        encoder.setFragmentTexture(targets.view.displayDepth, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
    }
}
