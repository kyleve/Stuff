import Metal
import simd

/// Transform each template box just once on entry to a grove. A shadow
/// camera, a mirror and a driver have very different views of the same trees.
struct GroveBounds {
    let center: SIMD4<Float>
    let radius: SIMD4<Float>

    init(template: Mesh, instances: any MTLBuffer) {
        let vertices = template.buffer.contents()
        var extent = SIMD3<Float>.zero
        for offset in stride(from: 0, to: template.indexOffset, by: 28) {
            let vertex = vertices.loadUnaligned(fromByteOffset: offset, as: SIMD4<Float>.self)
            extent = simd_max(extent, abs(SIMD3(vertex.x, vertex.y, vertex.z)))
        }
        var low = SIMD4<Float>(repeating: .infinity)
        var high = -low
        for offset in stride(from: 0, to: instances.length, by: MemoryLayout<NGInstance>.stride) {
            let columns = instances.contents().load(fromByteOffset: offset, as: NGInstance.self)
                .transform.columns
            let half = abs(columns.0) * extent.x + abs(columns.1) * extent
                .y + abs(columns.2) * extent.z
            low = simd_min(low, columns.3 - half)
            high = simd_max(high, columns.3 + half)
        }
        center = (low + high) * 0.5
        radius = (high - low) * 0.5
    }

    func visible(in projection: simd_float4x4) -> Bool {
        let rows = projection.transpose.columns
        func outside(_ plane: SIMD4<Float>) -> Bool {
            simd_dot(plane, center) + simd_dot(abs(plane), radius) < 0
        }
        return !(outside(rows.3 + rows.0) || outside(rows.3 - rows.0) ||
            outside(rows.3 + rows.1) || outside(rows.3 - rows.1) ||
            outside(rows.2) || outside(rows.3 - rows.2))
    }
}
